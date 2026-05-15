/* - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -*/
/* Testbench for the User_Peripheral UART.                                    */
/*                                                          AMM/JDG Feb. 2025 */
/*                                                          UART tests May 2026 */
/* - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -*/

`timescale 1ns/1ps

`define USER_IO_SPACE 16'h0002            /* 'Page' where this unit is mapped */

`define RUN_TIME      700000              /* Number of cycles to simulate     */

/* - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -*/

module User_Testbench();

localparam int CLOCK_PERIOD = 25;          /* 40 MHz system clock period, ns  */

localparam logic [31:0] UART_BASE   = 32'h0002_0000;
localparam logic [31:0] UART_TXDATA = UART_BASE + 32'h0000_0000;
localparam logic [31:0] UART_RXDATA = UART_BASE + 32'h0000_0004;
localparam logic [31:0] UART_STATUS = UART_BASE + 32'h0000_0008;
localparam logic [31:0] UART_CTRL   = UART_BASE + 32'h0000_000C;

localparam int UART_CLK_FREQ   = 40_000_000;
localparam int UART_BAUD_RATE  = 9600;
localparam int UART_BIT_CYCLES = (UART_CLK_FREQ / UART_BAUD_RATE) + 1;

localparam int BOARD_RX_PIN = 23;
localparam int BOARD_TX_PIN = 24;

localparam logic [31:0] STATUS_TX_READY      = 32'h0000_0001;
localparam logic [31:0] STATUS_TX_BUSY       = 32'h0000_0002;
localparam logic [31:0] STATUS_RX_READY      = 32'h0000_0004;
localparam logic [31:0] STATUS_RX_OVERRUN    = 32'h0000_0008;
localparam logic [31:0] STATUS_TX_WRITE_BUSY = 32'h0000_0010;
localparam logic [31:0] STATUS_LOOPBACK      = 32'h0000_0020;
localparam logic [31:0] STATUS_RX_PIN        = 32'h0000_0100;
localparam logic [31:0] STATUS_TX_PIN        = 32'h0000_0200;

localparam logic [31:0] CTRL_LOOPBACK        = 32'h0000_0001;
localparam logic [31:0] CTRL_IRQ_RX          = 32'h0000_0100;
localparam logic [31:0] CTRL_IRQ_ERR         = 32'h0000_0400;
localparam logic [31:0] CTRL_RUNTIME_IRQS    = CTRL_IRQ_RX | CTRL_IRQ_ERR;
localparam logic [31:0] CTRL_CLEAR_ERRORS    = 32'h0001_0000;
localparam logic [31:0] CTRL_CLEAR_KEEP_IRQS = CTRL_CLEAR_ERRORS | CTRL_RUNTIME_IRQS;

logic        clk;                             /* System clock                 */
logic        reset;                           /* System reset                 */
logic        read;                            /* Read cycle enable            */
logic        write;                           /* Write cycle enable           */
logic        cs;                              /* Unit select                  */
logic [31:0] address;                         /* Processor address            */
logic  [1:0] size;                            /* Transfer size                */
logic  [1:0] mode;                            /* Privilege mode               */
logic [31:0] data_in;                         /* Data write bus               */
logic [31:0] data_out;                        /* Data read bus                */
logic        stall;                           /* Wait states (unused here)    */
logic  [2:0] abort;                           /* Bus error   (unused here)    */
logic  [3:0] irq;                             /* Interrupt requests           */

logic [31:0] port_in;                         /* Data from 'pins'             */
logic [31:0] port_out;                        /* Data to 'pins'               */
logic [31:0] port_direction;                  /* 'Pin' direction: 0 = 0utput  */
logic  [7:0] LED;                             /* Potential LED output         */
logic  [7:0] LCD_data_o;                      /* LCD outputs tied off by DUT  */
logic  [7:0] LCD_data_i;                      /* LCD inputs tied off here     */
logic        LCD_RW_o;
logic        LCD_RS_o;
logic        LCD_E_o;
logic        LCD_BL_o;
logic  [3:0] switches;                        /* Switch input state           */

logic        proc_read;                       /* Read data expected back      */
logic [31:0] proc_data;                 /* Read data - display purposes only */
int          failures;

assign cs = (address[31:16] == `USER_IO_SPACE) && (read || write);

/* - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -*/

initial clk = 1'b1;                                   /* Setup a clock signal */
always #(CLOCK_PERIOD/2) clk <= !clk;

initial                                               /* Safety stop          */
begin
  repeat (`RUN_TIME) @(posedge clk);
  $error("Timed out after %0d cycles", `RUN_TIME);
  $stop;
end

initial
begin
  reset      = 1'b0;       /* Some signals need to be defined (control mostly) */
  read       = 1'b0;                             /* Start with bus idle       */
  write      = 1'b0;
  size       = 2'h2;                             /* All word sized transfers  */
  mode       = 2'b11;                            /* In 'Machine' mode         */
  address    = 32'h0000_0000;
  data_in    = 32'h0000_0000;
  port_in    = 32'h0000_0000;
  LCD_data_i = 8'h00;
  switches   = 4'h0;                             /* Tie off switch inputs     */
  failures   = 0;

  port_in[BOARD_RX_PIN] = 1'b1;                  /* UART line idles high      */
end

always_ff @(posedge clk)                         /* Purely for display        */
begin
  if (reset) proc_read <= 1'b0;
  else       proc_read <= cs && read;
end

assign proc_data = proc_read ? data_out : 32'hxxxx_xxxx;

/* - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -*/
/*                     Processor stimulus (equivalent)                        */

initial
begin
  logic [31:0] read_value;
  logic [7:0]  captured_tx;

  reset_peripheral();

  peripheral_read_32bit(UART_STATUS, read_value);
  expect(read_value == (STATUS_TX_PIN | STATUS_RX_PIN | STATUS_TX_READY),
         "STATUS reset value is tx_pin|rx_pin|tx_ready");
  expect((read_value & STATUS_TX_READY) != 0, "TX is ready after reset");
  expect((read_value & STATUS_RX_READY) == 0, "RX is empty after reset");
  expect(port_direction[BOARD_TX_PIN] == 1'b0, "port 24 is configured as TX output");
  expect(port_direction[BOARD_RX_PIN] == 1'b1, "port 23 remains RX input");
  expect(port_out[BOARD_TX_PIN] == 1'b1, "TX output idles high");
  expect(irq == 4'b0000, "IRQs are low after reset");

  $display("\n--- Software send-poll test: STATUS[0] gates TXDATA writes ---");
  peripheral_read_32bit(UART_STATUS, read_value);
  expect((read_value & STATUS_TX_READY) == STATUS_TX_READY,
         "net_send_wait_ready would exit on reset STATUS");
  peripheral_write_32bit(UART_TXDATA, 32'h0000_004E);
  peripheral_read_32bit(UART_TXDATA, read_value);
  expect(read_value[7:0] == 8'h4E, "TXDATA readback records last accepted byte");
  wait_for_status(STATUS_TX_BUSY, STATUS_TX_BUSY, 5, "TX core accepts first byte");
  wait_for_status(STATUS_TX_READY, STATUS_TX_READY, 1200, "TX ready returns after send");

  $display("\n--- Internal loopback test: TX byte should return through RX ---");
  peripheral_write_32bit(UART_CTRL, CTRL_LOOPBACK);
  peripheral_read_32bit(UART_STATUS, read_value);
  expect((read_value & STATUS_LOOPBACK) != 0, "loopback control bit is visible in STATUS");

  uart_send_byte(8'h55);
  wait_for_status(STATUS_RX_READY, STATUS_RX_READY, 1200, "loopback RX ready");
  peripheral_read_32bit(UART_RXDATA, read_value);
  expect(read_value[7:0] == 8'h55, "loopback received byte is 0x55");
  peripheral_read_32bit(UART_STATUS, read_value);
  expect((read_value & STATUS_RX_READY) == 0, "reading RXDATA clears rx_ready");

  $display("\n--- External TX waveform test: port_out[24] serialises byte ---");
  peripheral_write_32bit(UART_CTRL, 32'h0000_0000);
  wait_for_status(STATUS_TX_READY, STATUS_TX_READY, 1200, "TX ready before waveform capture");
  fork
    capture_uart_tx_byte(captured_tx);
    uart_send_byte(8'hA5);
  join
  expect(captured_tx == 8'hA5, "captured TX waveform byte is 0xA5");

  $display("\n--- External RX injection test: drive port_in[23] like Arduino TX ---");
  drive_uart_rx_byte(8'h3C);
  wait_for_status(STATUS_RX_READY, STATUS_RX_READY, 1200, "external RX ready");
  peripheral_read_32bit(UART_RXDATA, read_value);
  expect(read_value[7:0] == 8'h3C, "external RX byte is 0x3C");

  $display("\n--- IRQ test: RX-ready IRQ follows RXDATA valid/ack ---");
  peripheral_write_32bit(UART_CTRL, CTRL_RUNTIME_IRQS);
  drive_uart_rx_byte(8'h66);
  wait_for_status(STATUS_RX_READY, STATUS_RX_READY, 1200, "IRQ test RX ready");
  expect(irq[0] == 1'b1, "RX-ready interrupt is asserted on irq_o[0]");
  peripheral_read_32bit(UART_RXDATA, read_value);
  expect(read_value[7:0] == 8'h66, "IRQ test RX byte is 0x66");
  repeat (2) @(posedge clk);
  expect(irq[0] == 1'b0, "reading RXDATA clears RX-ready interrupt");

  $display("\n--- Sticky error test: write TXDATA while TX is not ready ---");
  wait_for_status(STATUS_TX_READY, STATUS_TX_READY, 1200, "TX ready before busy-write test");
  peripheral_write_32bit(UART_TXDATA, 32'h0000_0012);
  peripheral_write_32bit(UART_TXDATA, 32'h0000_0034);
  peripheral_write_32bit(UART_TXDATA, 32'h0000_0056);
  peripheral_read_32bit(UART_STATUS, read_value);
  expect((read_value & STATUS_TX_WRITE_BUSY) != 0, "busy TX write sets tx_write_busy");
  expect(irq[2] == 1'b1, "error interrupt is asserted on irq_o[2]");

  peripheral_write_32bit(UART_CTRL, CTRL_CLEAR_KEEP_IRQS);
  peripheral_read_32bit(UART_STATUS, read_value);
  expect((read_value & STATUS_TX_WRITE_BUSY) == 0, "CONTROL bit 16 clears tx_write_busy");
  repeat (2) @(posedge clk);
  expect(irq[2] == 1'b0, "clearing sticky errors clears error interrupt");

  $display("\n--- Testbench complete: %0d failure(s) ---", failures);
  if (failures == 0) $display("PASS: User_Peripheral UART basic tests passed");
  else               $error("FAIL: User_Peripheral UART tests saw %0d failure(s)", failures);

  repeat (10) @(posedge clk);
  $stop;
end

/*                     Instantiate Device Under Test                          */

User_Peripheral DUT (.clk            (clk),                  /* System clock */
                     .reset          (reset),                /* System reset */
                     .cs_i           (cs),                  /* Device select */
                     .read_i         (read),              /* Bus read select */
                     .write_i        (write),            /* Bus write select */
                     .address_i      (address),         /* Processor address */
                     .size_i         (size),                /* Transfer size */
                     .mode_i         (mode),     /* Processor privilege mode */
                     .stall_o        (stall),             /* Bus wait output */
                     .abort_o        (abort),                   /* Bus error */
                     .data_in        (data_in),            /* Store data bus */
                     .data_out       (data_out),            /* Load data bus */
                     .port_in        (port_in),     /* Connections to pin_fn */
                     .port_out       (port_out),
                     .port_direction (port_direction), /* 1nput or 0utput    */
                     .LED_o          (LED),
                     .LCD_data_o     (LCD_data_o),
                     .LCD_data_i     (LCD_data_i),
                     .LCD_RW_o       (LCD_RW_o),
                     .LCD_RS_o       (LCD_RS_o),
                     .LCD_E_o        (LCD_E_o),
                     .LCD_BL_o       (LCD_BL_o),
                     .switch_i       (switches),
                     .irq_o          (irq));          /* Interrupt requests  */


/*----------------------------------------------------------------------------*/

task automatic expect(input logic condition,
                      input string message);
begin
  if (condition) begin
    $display("%t PASS: %s", $time, message);
  end
  else begin
    failures++;
    $error("%t FAIL: %s", $time, message);
  end
end
endtask

/*  Performs a 32 bit write to the peripheral.  Would require modification    */
/*  and extension to support half word and byte writes.                       */

task automatic peripheral_write_32bit(input logic [31:0] write_address,
                                      input logic [31:0] write_data);
begin
  $display("%t Writing %h to peripheral address %h", $time, write_data,
                                                            write_address);
  @(negedge clk);
  write   <= 1'b1;                          /* Set to write                  */
  read    <= 1'b0;                          /* Ensure not read               */
  address <= write_address;                 /* Validate address              */
  data_in <= write_data;                    /* Output data                   */

  @(negedge clk);
  write   <= 1'b0;                          /* Remove enable                 */
  address <= 32'h0000_0000;                 /* Return bus to idle state      */
  data_in <= 32'h0000_0000;
end
endtask

/* - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -*/
/*  Performs a 32 bit read from the peripheral.  Would require modification   */
/*  and extension to support half word and byte writes.                       */

task automatic peripheral_read_32bit(input  logic [31:0] peripheral_read_address,
                                     output logic [31:0] read_data);
begin
  @(negedge clk);
  write   <= 1'b0;
  read    <= 1'b1;
  address <= peripheral_read_address;
  data_in <= 32'h0000_0000;

  @(posedge clk);
  #1;
  read_data = data_out;
  $display("%t Read %h from peripheral address %h", $time, read_data,
                                                     peripheral_read_address);

  @(negedge clk);
  write   <= 1'b0;
  read    <= 1'b0;
  address <= 32'h0000_0000;
  data_in <= 32'h0000_0000;
end
endtask

/* - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -*/

task automatic reset_peripheral();
begin
  @(posedge clk) reset <= 1'b1;
  repeat (4) @(posedge clk);
  @(posedge clk) reset <= 1'b0;
  repeat (4) @(posedge clk);
end
endtask

/*----------------------------------------------------------------------------*/

task automatic wait_for_status(input logic [31:0] mask,
                               input logic [31:0] expected,
                               input int          max_polls,
                               input string       description);
  logic [31:0] status_value;
  bit          matched;
begin
  matched = 1'b0;

  for (int poll = 0; poll < max_polls; poll++) begin
    peripheral_read_32bit(UART_STATUS, status_value);
    if ((status_value & mask) == expected) begin
      matched = 1'b1;
      $display("%t STATUS matched for %s: %h", $time, description, status_value);
      break;
    end

    repeat (100) @(posedge clk);
  end

  expect(matched, description);
end
endtask

/*----------------------------------------------------------------------------*/

task automatic uart_send_byte(input logic [7:0] byte_value);
  logic [31:0] status_value;
begin
  wait_for_status(STATUS_TX_READY, STATUS_TX_READY, 1200, "TX ready before send");
  peripheral_write_32bit(UART_TXDATA, {24'h000000, byte_value});
  peripheral_read_32bit(UART_STATUS, status_value);
  expect((status_value & STATUS_TX_BUSY) != 0, "TX reports busy after TXDATA write");
end
endtask

/*----------------------------------------------------------------------------*/

task automatic capture_uart_tx_byte(output logic [7:0] captured_byte);
  logic stop_bit;
begin
  captured_byte = 8'h00;

  @(negedge port_out[BOARD_TX_PIN]);
  $display("%t TX start bit observed on port_out[%0d]", $time, BOARD_TX_PIN);

  repeat (UART_BIT_CYCLES + (UART_BIT_CYCLES / 2)) @(posedge clk);

  for (int bit_index = 0; bit_index < 8; bit_index++) begin
    captured_byte[bit_index] = port_out[BOARD_TX_PIN];
    $display("%t TX data bit %0d = %b", $time, bit_index,
                                             port_out[BOARD_TX_PIN]);
    repeat (UART_BIT_CYCLES) @(posedge clk);
  end

  stop_bit = port_out[BOARD_TX_PIN];
  expect(stop_bit == 1'b1, "TX stop bit is high");
  $display("%t Captured TX byte %h", $time, captured_byte);
end
endtask

/*----------------------------------------------------------------------------*/

task automatic drive_rx_level(input logic level,
                              input int   cycles);
begin
  port_in[BOARD_RX_PIN] <= level;
  repeat (cycles) @(posedge clk);
end
endtask

/* Drive an 8N1 UART frame into the DUT as if it came from the Arduino.       */

task automatic drive_uart_rx_byte(input logic [7:0] byte_value);
begin
  $display("%t Driving RX byte %h into port_in[%0d]", $time, byte_value,
                                                      BOARD_RX_PIN);
  drive_rx_level(1'b1, UART_BIT_CYCLES);
  drive_rx_level(1'b0, UART_BIT_CYCLES);       /* Start bit                  */

  for (int bit_index = 0; bit_index < 8; bit_index++) begin
    drive_rx_level(byte_value[bit_index], UART_BIT_CYCLES);
  end

  drive_rx_level(1'b1, UART_BIT_CYCLES);       /* Stop bit                   */
  drive_rx_level(1'b1, UART_BIT_CYCLES);
end
endtask

/*----------------------------------------------------------------------------*/

endmodule	// User_Testbench

/*============================================================================*/
