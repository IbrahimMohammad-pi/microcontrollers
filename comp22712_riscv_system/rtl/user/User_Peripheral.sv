/* - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -*/
/* User peripheral: memory-mapped UART for the expansion connector.            */
/*
   Register map, base address 0x0002_0000:

     +0x00 TXDATA   W: queue data_in[7:0] for transmit
                    R: last byte accepted for transmit
     +0x04 RXDATA   R: received byte; reading acknowledges/clears rx_ready
     +0x08 STATUS   R: status bits described below
     +0x0C CONTROL  W/R:
                      bit 0  loopback enable
                      bit 8  RX interrupt enable
                      bit 9  TX-ready interrupt enable
                      bit 10 error interrupt enable
                      bit 16 clear sticky error flags when written as 1

   STATUS:
     bit 0  tx_ready        Holding register can accept another byte
     bit 1  tx_busy         UART transmitter or holding register is busy
     bit 2  rx_ready        RXDATA contains an unread byte
     bit 3  rx_overrun      Sticky: byte arrived while previous byte unread
     bit 4  tx_write_busy   Sticky: software wrote TXDATA while not ready
     bit 5  loopback        Current loopback control bit
     bit 8  rx_pin          Current sampled connector RX pin
     bit 9  tx_pin          Current connector TX output

   Connector routing:
     port bit 24 = UART TX output from FPGA to Arduino RX
     port bit 23 = UART RX input from Arduino TX through level shifter/divider

   Interrupt routing:
     irq_o[0] = RXDATA has an unread byte
     irq_o[1] = TXDATA can accept a byte
     irq_o[2] = sticky UART error flag is set
     irq_o[3] = unused

   Software must still route these physical pins away from the PIO by writing
   bits 23 and 24 in the system controller Pin Function register at 0x0001_0708.
*/
/* UART TX/RX logic below is adapted from SystemVerilog-UART-master
   (MIT License, copyright 2019 Yuya Kudo). The original used SystemVerilog
   interfaces; these local helper modules keep the same valid/ready handshake
   but use plain ports so this file remains easy to integrate with the lab flow.
   The RX path also validates the start and stop bits so short noise pulses and
   malformed frames do not become random received bytes. */
/* - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -*/

module User_Peripheral (
  input  logic        clk,             /* System clock     */
  input  logic        reset,           /* System reset     */
  input  logic        cs_i,            /* Device select    */
  input  logic        read_i,          /* Bus read select  */
  input  logic  [1:0] size_i,          /* Transfer size    */
  input  logic        write_i,         /* Bus write select */
  input  logic  [1:0] mode_i,          /* Privilege mode   */
  input  logic [31:0] address_i,       /* Processor address*/
  output logic        stall_o,         /* Bus wait output  */
  output logic  [2:0] abort_o,         /* Bus error        */
  input  logic [31:0] data_in,         /* Store data bus   */
  output logic [31:0] data_out,        /* Load data bus    */

  input  logic [31:0] port_in,         /* Connections      */
                                        /*   towards pin_fn */
  output logic [31:0] port_out,
  output logic [31:0] port_direction,  /* 1nput or 0utput  */
  output logic  [7:0] LED_o,           /* Connections      */
                                        /* towards PCB LEDs */

  output logic  [7:0] LCD_data_o,      /* Outputs to LCD   */
  input  logic  [7:0] LCD_data_i,      /* Inputs from LCD  */
  output logic        LCD_RW_o,        /* Read Not write   */
  output logic        LCD_RS_o,        /* LCD Reg select   */
  output logic        LCD_E_o,         /* LCD Enable       */
  output logic        LCD_BL_o,        /* LCD Backlight,   */
                                        /* Active high      */

  input  logic  [3:0] switch_i,        /* PCB switch states*/
  output logic  [3:0] irq_o            /*Interrupt requests*/
);

localparam int UART_DATA_WIDTH = 8;
localparam int UART_BAUD_RATE  = 9600;
localparam int UART_CLK_FREQ   = 40_000_000;
localparam int BOARD_TX_PIN    = 24;          /* FPGA TX -> Arduino RX */
localparam int BOARD_RX_PIN    = 23;          /* Arduino TX -> FPGA RX */

localparam logic [31:0] BOARD_TX_MASK = 32'h0000_0001 << BOARD_TX_PIN;

localparam int CONTROL_LOOPBACK_BIT = 0;
localparam int CONTROL_IRQ_RX_BIT   = 8;
localparam int CONTROL_IRQ_TX_BIT   = 9;
localparam int CONTROL_IRQ_ERR_BIT  = 10;
localparam int COMMAND_CLEAR_ERRORS = 16;

localparam logic [1:0] REG_TXDATA  = 2'h0;
localparam logic [1:0] REG_RXDATA  = 2'h1;
localparam logic [1:0] REG_STATUS  = 2'h2;
localparam logic [1:0] REG_CONTROL = 2'h3;

logic  [1:0] addr;                 /* Read data is returned in the next cycle. */
logic  [7:0] tx_hold;
logic        tx_pending;
logic  [7:0] last_tx;
logic [15:0] control;
logic        rx_overrun;
logic        tx_write_busy;

logic        tx_core_ready;
logic        tx_core_valid;
logic        tx_ready;
logic        tx_busy;
logic        tx_pin;

logic  [7:0] rx_data;
logic        rx_valid;
logic        rx_read;
logic        rx_done;
logic        rx_pin;
logic [31:0] status;

logic        write_txdata;
logic        write_control;
logic        clear_errors;

assign stall_o = cs_i && 1'b0;     /* The peripheral always responds at once. */
assign abort_o = {3{cs_i}} && 3'h0;

assign write_txdata  = cs_i && write_i && (address_i[3:2] == REG_TXDATA);
assign write_control = cs_i && write_i && (address_i[3:2] == REG_CONTROL);
assign clear_errors  = write_control && data_in[COMMAND_CLEAR_ERRORS];

assign tx_ready      = !tx_pending;
assign tx_busy       = tx_pending || !tx_core_ready;
assign tx_core_valid = tx_pending && tx_core_ready;

assign rx_read       = cs_i && read_i && (address_i[3:2] == REG_RXDATA);
assign rx_pin        = control[CONTROL_LOOPBACK_BIT] ? tx_pin : port_in[BOARD_RX_PIN];

assign status = {22'h000000,
                 tx_pin,
                 port_in[BOARD_RX_PIN],
                 2'b00,
                 control[CONTROL_LOOPBACK_BIT],
                 tx_write_busy,
                 rx_overrun,
                 rx_valid,
                 tx_busy,
                 tx_ready};

always_ff @(posedge clk) begin
  if (reset) begin
    addr <= REG_STATUS;
  end
  else if (cs_i && read_i) begin
    addr <= address_i[3:2];
  end
end

always_ff @(posedge clk) begin
  if (reset) begin
    tx_hold       <= 8'h00;
    tx_pending    <= 1'b0;
    last_tx       <= 8'h00;
    control       <= 16'h0000;
    rx_overrun    <= 1'b0;
    tx_write_busy <= 1'b0;
  end
  else begin
    if (write_control) begin
      control <= data_in[15:0];
    end

    if (clear_errors) begin
      rx_overrun    <= 1'b0;
      tx_write_busy <= 1'b0;
    end

    if (rx_done && rx_valid) begin
      rx_overrun <= 1'b1;
    end

    if (tx_core_valid) begin
      tx_pending <= 1'b0;
    end

    if (write_txdata) begin
      if (tx_ready) begin
        tx_hold    <= data_in[7:0];
        last_tx    <= data_in[7:0];
        tx_pending <= 1'b1;
      end
      else begin
        tx_write_busy <= 1'b1;
      end
    end
  end
end

always_comb begin
  case (addr)
    REG_TXDATA:  data_out = {24'h000000, last_tx};
    REG_RXDATA:  data_out = {24'h000000, rx_data};
    REG_STATUS:  data_out = status;
    REG_CONTROL: data_out = {16'h0000, control};
    default:     data_out = 32'h0000_0000;
  endcase
end

user_uart_tx #(
  .DATA_WIDTH(UART_DATA_WIDTH),
  .BAUD_RATE (UART_BAUD_RATE),
  .CLK_FREQ  (UART_CLK_FREQ)
) uart_tx_inst (
  .tx_sig   (tx_pin),
  .tx_data  (tx_hold),
  .tx_valid (tx_core_valid),
  .tx_ready (tx_core_ready),
  .clk      (clk),
  .rstn     (!reset)
);

user_uart_rx #(
  .DATA_WIDTH(UART_DATA_WIDTH),
  .BAUD_RATE (UART_BAUD_RATE),
  .CLK_FREQ  (UART_CLK_FREQ)
) uart_rx_inst (
  .rx_sig   (rx_pin),
  .rx_data  (rx_data),
  .rx_valid (rx_valid),
  .rx_ready (rx_read),
  .rx_done  (rx_done),
  .clk      (clk),
  .rstn     (!reset)
);

assign port_out       = tx_pin ? BOARD_TX_MASK : 32'h0000_0000;
assign port_direction = ~BOARD_TX_MASK;      /* TX output, all others input. */

assign LED_o = {3'b000, tx_write_busy, rx_overrun, rx_valid, tx_busy, tx_ready};
assign irq_o[0] = control[CONTROL_IRQ_RX_BIT]  && rx_valid;
assign irq_o[1] = control[CONTROL_IRQ_TX_BIT]  && tx_ready;
assign irq_o[2] = control[CONTROL_IRQ_ERR_BIT] && (rx_overrun || tx_write_busy);
assign irq_o[3] = 1'b0;

assign LCD_data_o = 8'h00;
assign LCD_RW_o   = 1'b1;
assign LCD_RS_o   = 1'b0;
assign LCD_E_o    = 1'b0;
assign LCD_BL_o   = 1'b1;

endmodule  // User_Peripheral


module user_uart_tx #(
  parameter int DATA_WIDTH = 8,
  parameter int BAUD_RATE  = 9600,
  parameter int CLK_FREQ   = 40_000_000,

  localparam int LB_DATA_WIDTH    = $clog2(DATA_WIDTH),
  localparam int PULSE_WIDTH      = CLK_FREQ / BAUD_RATE,
  localparam int LB_PULSE_WIDTH   = $clog2(PULSE_WIDTH),
  localparam int HALF_PULSE_WIDTH = PULSE_WIDTH / 2
) (
  output logic                  tx_sig,
  input  logic [DATA_WIDTH-1:0] tx_data,
  input  logic                  tx_valid,
  output logic                  tx_ready,
  input  logic                  clk,
  input  logic                  rstn
);

typedef enum logic [1:0] {
  STT_DATA,
  STT_STOP,
  STT_WAIT
} statetype;

statetype state;

logic [DATA_WIDTH-1:0]    data_r;
logic                     sig_r;
logic                     ready_r;
logic [LB_DATA_WIDTH-1:0] data_cnt;
logic [LB_PULSE_WIDTH:0]  clk_cnt;

always_ff @(posedge clk) begin
  if (!rstn) begin
    state    <= STT_WAIT;
    sig_r    <= 1'b1;
    data_r   <= '0;
    ready_r  <= 1'b1;
    data_cnt <= '0;
    clk_cnt  <= '0;
  end
  else begin
    case (state)
      STT_DATA: begin
        if (0 < clk_cnt) begin
          clk_cnt <= clk_cnt - 1'b1;
        end
        else begin
          sig_r   <= data_r[data_cnt];
          clk_cnt <= PULSE_WIDTH;

          if (data_cnt == DATA_WIDTH - 1) begin
            state <= STT_STOP;
          end
          else begin
            data_cnt <= data_cnt + 1'b1;
          end
        end
      end

      STT_STOP: begin
        if (0 < clk_cnt) begin
          clk_cnt <= clk_cnt - 1'b1;
        end
        else begin
          state   <= STT_WAIT;
          sig_r   <= 1'b1;
          clk_cnt <= PULSE_WIDTH + HALF_PULSE_WIDTH;
        end
      end

      STT_WAIT: begin
        if (0 < clk_cnt) begin
          clk_cnt <= clk_cnt - 1'b1;
        end
        else if (!ready_r) begin
          ready_r <= 1'b1;
        end
        else if (tx_valid) begin
          state    <= STT_DATA;
          sig_r    <= 1'b0;
          data_r   <= tx_data;
          ready_r  <= 1'b0;
          data_cnt <= '0;
          clk_cnt  <= PULSE_WIDTH;
        end
      end

      default: begin
        state <= STT_WAIT;
      end
    endcase
  end
end

assign tx_sig   = sig_r;
assign tx_ready = ready_r;

endmodule


module user_uart_rx #(
  parameter int DATA_WIDTH = 8,
  parameter int BAUD_RATE  = 9600,
  parameter int CLK_FREQ   = 40_000_000,

  localparam int LB_DATA_WIDTH    = $clog2(DATA_WIDTH),
  localparam int PULSE_WIDTH      = CLK_FREQ / BAUD_RATE,
  localparam int LB_PULSE_WIDTH   = $clog2(PULSE_WIDTH),
  localparam int HALF_PULSE_WIDTH = PULSE_WIDTH / 2,
  localparam int START_CONFIRM_CYCLES = PULSE_WIDTH - (PULSE_WIDTH / 8),
  localparam int FIRST_DATA_CYCLES =
    PULSE_WIDTH + HALF_PULSE_WIDTH - START_CONFIRM_CYCLES
) (
  input  logic                  rx_sig,
  output logic [DATA_WIDTH-1:0] rx_data,
  output logic                  rx_valid,
  input  logic                  rx_ready,
  output logic                  rx_done,
  input  logic                  clk,
  input  logic                  rstn
);

function automatic logic majority5(input logic [4:0] val);
  case (val)
    5'b00000: majority5 = 1'b0;
    5'b00001: majority5 = 1'b0;
    5'b00010: majority5 = 1'b0;
    5'b00100: majority5 = 1'b0;
    5'b01000: majority5 = 1'b0;
    5'b10000: majority5 = 1'b0;
    5'b00011: majority5 = 1'b0;
    5'b00101: majority5 = 1'b0;
    5'b01001: majority5 = 1'b0;
    5'b10001: majority5 = 1'b0;
    5'b00110: majority5 = 1'b0;
    5'b01010: majority5 = 1'b0;
    5'b10010: majority5 = 1'b0;
    5'b01100: majority5 = 1'b0;
    5'b10100: majority5 = 1'b0;
    5'b11000: majority5 = 1'b0;
    default:  majority5 = 1'b1;
  endcase
endfunction

logic [1:0] sampling_cnt;
logic       rx_meta;
logic       rx_sync;
logic [4:0] sig_q;
logic       sig_r;

always_ff @(posedge clk) begin
  if (!rstn) begin
    sampling_cnt <= '0;
    rx_meta      <= 1'b1;
    rx_sync      <= 1'b1;
    sig_q        <= 5'b11111;
    sig_r        <= 1'b1;
  end
  else begin
    rx_meta <= rx_sig;
    rx_sync <= rx_meta;

    if (sampling_cnt == 0) begin
      sig_q <= {rx_sync, sig_q[4:1]};
    end

    sig_r        <= majority5(sig_q);
    sampling_cnt <= sampling_cnt + 1'b1;
  end
end

typedef enum logic [1:0] {
  STT_START,
  STT_DATA,
  STT_STOP,
  STT_WAIT
} statetype;

statetype state;

logic [DATA_WIDTH-1:0]   data_tmp_r;
logic [LB_DATA_WIDTH:0]  data_cnt;
logic [LB_PULSE_WIDTH:0] clk_cnt;
logic                    idle_seen;

always_ff @(posedge clk) begin
  if (!rstn) begin
    state      <= STT_WAIT;
    data_tmp_r <= '0;
    data_cnt   <= '0;
    clk_cnt    <= '0;
    idle_seen  <= 1'b0;
  end
  else begin
    case (state)
      STT_DATA: begin
        if (0 < clk_cnt) begin
          clk_cnt <= clk_cnt - 1'b1;
        end
        else begin
          data_tmp_r <= {sig_r, data_tmp_r[DATA_WIDTH-1:1]};
          clk_cnt    <= PULSE_WIDTH;

          if (data_cnt == DATA_WIDTH - 1) begin
            state <= STT_STOP;
          end
          else begin
            data_cnt <= data_cnt + 1'b1;
          end
        end
      end

      STT_START: begin
        if (0 < clk_cnt) begin
          clk_cnt <= clk_cnt - 1'b1;
        end
        else if (sig_r == 1'b0) begin
          /* Confirm most of the start bit before trusting the frame. */
          state    <= STT_DATA;
          clk_cnt  <= FIRST_DATA_CYCLES;
          data_cnt <= '0;
        end
        else begin
          state     <= STT_WAIT;
          idle_seen <= 1'b1;
        end
      end

      STT_STOP: begin
        if (0 < clk_cnt) begin
          clk_cnt <= clk_cnt - 1'b1;
        end
        else begin
          /* A low stop bit means the frame was malformed; drop the byte. */
          state     <= STT_WAIT;
          idle_seen <= 1'b0;
        end
      end

      STT_WAIT: begin
        if (sig_r == 1'b1) begin
          idle_seen <= 1'b1;
        end
        else if (idle_seen) begin
          idle_seen <= 1'b0;
          clk_cnt   <= START_CONFIRM_CYCLES;
          state     <= STT_START;
        end
      end

      default: begin
        state     <= STT_WAIT;
        idle_seen <= 1'b0;
      end
    endcase
  end
end

assign rx_done = (state == STT_STOP) && (clk_cnt == 0) && sig_r;

logic [DATA_WIDTH-1:0] data_r;
logic                  valid_r;

always_ff @(posedge clk) begin
  if (!rstn) begin
    data_r  <= '0;
    valid_r <= 1'b0;
  end
  else if (rx_done && !valid_r) begin
    valid_r <= 1'b1;
    data_r  <= data_tmp_r;
  end
  else if (valid_r && rx_ready) begin
    valid_r <= 1'b0;
  end
end

assign rx_data  = data_r;
assign rx_valid = valid_r;

endmodule

/*============================================================================*/
