/* - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -*/
/* Testbench for the User_Peripheral UART.                                    */
/*                                                          AMM/JDG Feb. 2025 */
/*                                                          UART tests May 2026 */
/* - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -*/

`timescale 1ns/1ps

`define USER_IO_SPACE 16'h0002
`define RUN_TIME      900000

module User_Testbench;

localparam int CLOCK_PERIOD = 25;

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

logic        clk;
logic        reset;
logic        read;
logic        write;
logic        cs;
logic [31:0] address;
logic  [1:0] size;
logic  [1:0] mode;
logic [31:0] data_in;
logic [31:0] data_out;
logic        stall;
logic  [2:0] abort;
logic  [3:0] irq;

logic [31:0] port_in;
logic [31:0] port_out;
logic [31:0] port_direction;
logic  [7:0] LED;
logic  [7:0] LCD_data_o;
logic  [7:0] LCD_data_i;
logic        LCD_RW_o;
logic        LCD_RS_o;
logic        LCD_E_o;
logic        LCD_BL_o;
logic  [3:0] switches;

logic        proc_read;
logic [31:0] proc_data;
int          failures;

assign cs = (address[31:16] == `USER_IO_SPACE) && (read || write);

/* Clock */

initial clk = 1'b1;
always #(CLOCK_PERIOD / 2) clk <= !clk;

/* Safety timeout */

initial begin
  repeat (`RUN_TIME) @(posedge clk);
  $error("Timed out after %0d cycles", `RUN_TIME);
  $stop;
end

/* Initial values */

initial begin
  reset      = 1'b0;
  read       = 1'b0;
  write      = 1'b0;
  size       = 2'h2;
  mode       = 2'b11;
  address    = 32'h0000_0000;
  data_in    = 32'h0000_0000;
  port_in    = 32'h0000_0000;
  LCD_data_i = 8'h00;
  switches   = 4'h0;
  failures   = 0;

  port_in[BOARD_RX_PIN] = 1'b1;
end

always_ff @(posedge clk) begin
  if (reset) proc_read <= 1'b0;
  else       proc_read <= cs && read;
end

assign proc_data = proc_read ? data_out : 32'hxxxx_xxxx;

/* Main test sequence */

initial begin
  logic [31:0] read_value;
  logic [7:0]  captured_tx;

  reset_peripheral();

  peripheral_read_32bit(UART_STATUS, read_value, 1'b1);

  tb_expect(read_value == (STATUS_TX_PIN | STATUS_RX_PIN | STATUS_TX_READY),
            "STATUS reset value is tx_pin|rx_pin|tx_ready");

  tb_expect((read_value & STATUS_TX_READY) != 0,
            "TX is ready after reset");

  tb_expect((read_value & STATUS_RX_READY) == 0,
            "RX is empty after reset");

  tb_expect(port_direction[BOARD_TX_PIN] == 1'b0,
            "port 24 is configured as TX output");

  tb_expect(port_direction[BOARD_RX_PIN] == 1'b1,
            "port 23 remains RX input");

  tb_expect(port_out[BOARD_TX_PIN] == 1'b1,
            "TX output idles high");

  tb_expect(irq == 4'b0000,
            "IRQs are low after reset");

  $display("\n--- Software send-poll test: STATUS[0] gates TXDATA writes ---");

  peripheral_read_32bit(UART_STATUS, read_value, 1'b1);

  tb_expect((read_value & STATUS_TX_READY) == STATUS_TX_READY,
            "net_send_wait_ready would exit on reset STATUS");

  peripheral_write_32bit(UART_TXDATA, 32'h0000_004E);

  peripheral_read_32bit(UART_TXDATA, read_value, 1'b1);

  tb_expect(read_value[7:0] == 8'h4E,
            "TXDATA readback records last accepted byte");

  wait_for_status(STATUS_TX_BUSY, STATUS_TX_BUSY, 10,
                  "TX core accepts first byte");

  wait_for_tx_idle("TX wire is idle after first send");

  $display("\n--- Internal loopback test: TX byte should return through RX ---");

  wait_for_tx_idle("TX wire idle before enabling loopback");

  peripheral_write_32bit(UART_CTRL, CTRL_LOOPBACK);

  peripheral_read_32bit(UART_STATUS, read_value, 1'b1);

  tb_expect((read_value & STATUS_LOOPBACK) != 0,
            "loopback control bit is visible in STATUS");

  uart_send_byte(8'h55);

  wait_for_tx_idle("TX wire idle after loopback send");

  wait_for_status(STATUS_RX_READY, STATUS_RX_READY, 1200,
                  "loopback RX ready");

  peripheral_read_32bit(UART_RXDATA, read_value, 1'b1);

  tb_expect(read_value[7:0] == 8'h55,
            "loopback received byte is 0x55");

  peripheral_read_32bit(UART_STATUS, read_value, 1'b1);

  tb_expect((read_value & STATUS_RX_READY) == 0,
            "reading RXDATA clears rx_ready");

  $display("\n--- External TX waveform test: port_out[24] serialises byte ---");

  wait_for_tx_idle("TX wire idle before disabling loopback");

  peripheral_write_32bit(UART_CTRL, 32'h0000_0000);

  wait_for_tx_idle("TX wire idle before waveform capture");

  fork
    capture_uart_tx_byte(captured_tx);
    begin
      repeat (20) @(posedge clk);
      uart_send_byte(8'hA5);
    end
  join

  tb_expect(captured_tx == 8'hA5,
            "captured TX waveform byte is 0xA5");

  wait_for_tx_idle("TX wire idle after waveform capture");

  $display("\n--- RX noise rejection test: glitches and bad stop bits are ignored ---");

  drive_rx_low_glitch((UART_BIT_CYCLES * 3) / 4);
  expect_rx_empty("sub-bit low pulse does not create RXDATA");

  drive_uart_rx_bad_stop(8'hF0);
  expect_rx_empty("bad stop bit frame does not create RXDATA");

  $display("\n--- External RX injection test: drive port_in[23] like Arduino TX ---");

  drive_uart_rx_byte(8'h3C);

  wait_for_status(STATUS_RX_READY, STATUS_RX_READY, 1200,
                  "external RX ready");

  peripheral_read_32bit(UART_RXDATA, read_value, 1'b1);

  tb_expect(read_value[7:0] == 8'h3C,
            "external RX byte is 0x3C");

  $display("\n--- IRQ test: RX-ready IRQ follows RXDATA valid/ack ---");

  peripheral_write_32bit(UART_CTRL, CTRL_RUNTIME_IRQS);

  drive_uart_rx_byte(8'h66);

  wait_for_status(STATUS_RX_READY, STATUS_RX_READY, 1200,
                  "IRQ test RX ready");

  tb_expect(irq[0] == 1'b1,
            "RX-ready interrupt is asserted on irq_o[0]");

  peripheral_read_32bit(UART_RXDATA, read_value, 1'b1);

  tb_expect(read_value[7:0] == 8'h66,
            "IRQ test RX byte is 0x66");

  repeat (2) @(posedge clk);

  tb_expect(irq[0] == 1'b0,
            "reading RXDATA clears RX-ready interrupt");

  $display("\n--- Sticky error test: write TXDATA while TX is not ready ---");

  wait_for_tx_idle("TX wire idle before busy-write test");

  peripheral_write_32bit(UART_TXDATA, 32'h0000_0012);
  peripheral_write_32bit(UART_TXDATA, 32'h0000_0034);
  peripheral_write_32bit(UART_TXDATA, 32'h0000_0056);

  peripheral_read_32bit(UART_STATUS, read_value, 1'b1);

  tb_expect((read_value & STATUS_TX_WRITE_BUSY) != 0,
            "busy TX write sets tx_write_busy");

  tb_expect(irq[2] == 1'b1,
            "error interrupt is asserted on irq_o[2]");

  peripheral_write_32bit(UART_CTRL, CTRL_CLEAR_KEEP_IRQS);

  peripheral_read_32bit(UART_STATUS, read_value, 1'b1);

  tb_expect((read_value & STATUS_TX_WRITE_BUSY) == 0,
            "CONTROL bit 16 clears tx_write_busy");

  repeat (2) @(posedge clk);

  tb_expect(irq[2] == 1'b0,
            "clearing sticky errors clears error interrupt");

  $display("\n--- Testbench complete: %0d failure(s) ---", failures);

  if (failures == 0) begin
    $display("PASS: User_Peripheral UART basic tests passed");
  end
  else begin
    $error("FAIL: User_Peripheral UART tests saw %0d failure(s)", failures);
  end

  repeat (10) @(posedge clk);
  $stop;
end

/* Device Under Test */

User_Peripheral DUT (
  .clk            (clk),
  .reset          (reset),
  .cs_i           (cs),
  .read_i         (read),
  .write_i        (write),
  .address_i      (address),
  .size_i         (size),
  .mode_i         (mode),
  .stall_o        (stall),
  .abort_o        (abort),
  .data_in        (data_in),
  .data_out       (data_out),
  .port_in        (port_in),
  .port_out       (port_out),
  .port_direction (port_direction),
  .LED_o          (LED),
  .LCD_data_o     (LCD_data_o),
  .LCD_data_i     (LCD_data_i),
  .LCD_RW_o       (LCD_RW_o),
  .LCD_RS_o       (LCD_RS_o),
  .LCD_E_o        (LCD_E_o),
  .LCD_BL_o       (LCD_BL_o),
  .switch_i       (switches),
  .irq_o          (irq)
);

/* Assertion-style helper */

task automatic tb_expect(input logic condition,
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

/* Write one 32-bit word to the memory-mapped peripheral */

task automatic peripheral_write_32bit(input logic [31:0] write_address,
                                      input logic [31:0] write_data);
begin
  $display("%t Writing %h to peripheral address %h",
           $time, write_data, write_address);

  @(negedge clk);

  write   <= 1'b1;
  read    <= 1'b0;
  address <= write_address;
  data_in <= write_data;

  @(negedge clk);

  write   <= 1'b0;
  address <= 32'h0000_0000;
  data_in <= 32'h0000_0000;
end
endtask

/* Read one 32-bit word from the memory-mapped peripheral */

task automatic peripheral_read_32bit(input  logic [31:0] peripheral_read_address,
                                     output logic [31:0] read_data,
                                     input  logic        verbose);
begin
  @(negedge clk);

  write   <= 1'b0;
  read    <= 1'b1;
  address <= peripheral_read_address;
  data_in <= 32'h0000_0000;

  @(posedge clk);
  #1;

  read_data = data_out;

  if (verbose) begin
    $display("%t Read %h from peripheral address %h",
             $time, read_data, peripheral_read_address);
  end

  @(negedge clk);

  write   <= 1'b0;
  read    <= 1'b0;
  address <= 32'h0000_0000;
  data_in <= 32'h0000_0000;
end
endtask

/* Reset the DUT */

task automatic reset_peripheral();
begin
  @(posedge clk) reset <= 1'b1;
  repeat (4) @(posedge clk);
  @(posedge clk) reset <= 1'b0;
  repeat (4) @(posedge clk);
end
endtask

/* Poll STATUS until selected bits match expected value */

task automatic wait_for_status(input logic [31:0] mask,
                               input logic [31:0] expected,
                               input int          max_polls,
                               input string       description);
  logic [31:0] status_value;
  bit          matched;
begin
  matched = 1'b0;

  for (int poll = 0; poll < max_polls; poll++) begin
    peripheral_read_32bit(UART_STATUS, status_value, 1'b0);

    if ((status_value & mask) == expected) begin
      matched = 1'b1;
      $display("%t STATUS matched for %s: %h",
               $time, description, status_value);
      break;
    end

    repeat (100) @(posedge clk);
  end

  if (!matched) begin
    peripheral_read_32bit(UART_STATUS, status_value, 1'b1);
    $display("%t STATUS did not match for %s. Last status = %h, mask = %h, expected = %h",
             $time, description, status_value, mask, expected);
  end

  tb_expect(matched, description);
end
endtask

/* Wait until the physical UART transmitter is no longer busy */

task automatic wait_for_tx_idle(input string description);
begin
  wait_for_status(STATUS_TX_BUSY, 32'h0000_0000, 1200, description);
end
endtask

/* Confirm no receive byte is pending */

task automatic expect_rx_empty(input string description);
  logic [31:0] status_value;
begin
  repeat (50) @(posedge clk);
  peripheral_read_32bit(UART_STATUS, status_value, 1'b1);

  tb_expect((status_value & STATUS_RX_READY) == 0, description);
end
endtask

/* Send one byte through the memory-mapped UART */

task automatic uart_send_byte(input logic [7:0] byte_value);
  logic [31:0] status_value;
begin
  wait_for_status(STATUS_TX_READY, STATUS_TX_READY, 1200,
                  "TX holding register ready before send");

  peripheral_write_32bit(UART_TXDATA, {24'h000000, byte_value});

  peripheral_read_32bit(UART_STATUS, status_value, 1'b1);

  tb_expect((status_value & STATUS_TX_BUSY) != 0,
            "TX reports busy after TXDATA write");
end
endtask

/* Observe port_out[24] and decode one transmitted UART byte */

task automatic capture_uart_tx_byte(output logic [7:0] captured_byte);
  logic stop_bit;
begin
  captured_byte = 8'h00;

  wait (port_out[BOARD_TX_PIN] == 1'b1);

  @(negedge port_out[BOARD_TX_PIN]);

  $display("%t TX start bit observed on port_out[%0d]",
           $time, BOARD_TX_PIN);

  repeat (UART_BIT_CYCLES + (UART_BIT_CYCLES / 2)) @(posedge clk);

  for (int bit_index = 0; bit_index < 8; bit_index++) begin
    captured_byte[bit_index] = port_out[BOARD_TX_PIN];

    $display("%t TX data bit %0d = %b",
             $time, bit_index, port_out[BOARD_TX_PIN]);

    repeat (UART_BIT_CYCLES) @(posedge clk);
  end

  stop_bit = port_out[BOARD_TX_PIN];

  tb_expect(stop_bit == 1'b1,
            "TX stop bit is high");

  $display("%t Captured TX byte %h", $time, captured_byte);
end
endtask

/* Drive the RX pin for a number of clock cycles */

task automatic drive_rx_level(input logic level,
                              input int   cycles);
begin
  port_in[BOARD_RX_PIN] <= level;
  repeat (cycles) @(posedge clk);
end
endtask

/* Drive an 8N1 UART frame into the DUT as if from external UART TX */

task automatic drive_uart_rx_byte(input logic [7:0] byte_value);
begin
  $display("%t Driving RX byte %h into port_in[%0d]",
           $time, byte_value, BOARD_RX_PIN);

  drive_rx_level(1'b1, UART_BIT_CYCLES);
  drive_rx_level(1'b0, UART_BIT_CYCLES);

  for (int bit_index = 0; bit_index < 8; bit_index++) begin
    drive_rx_level(byte_value[bit_index], UART_BIT_CYCLES);
  end

  drive_rx_level(1'b1, UART_BIT_CYCLES);
  drive_rx_level(1'b1, UART_BIT_CYCLES);
end
endtask

/* Drive a false start pulse that is too short to be a UART frame */

task automatic drive_rx_low_glitch(input int low_cycles);
begin
  $display("%t Driving short RX low pulse for %0d cycles",
           $time, low_cycles);

  drive_rx_level(1'b1, UART_BIT_CYCLES);
  drive_rx_level(1'b0, low_cycles);
  drive_rx_level(1'b1, UART_BIT_CYCLES * 2);
end
endtask

/* Drive a UART-looking frame with an invalid low stop bit */

task automatic drive_uart_rx_bad_stop(input logic [7:0] byte_value);
begin
  $display("%t Driving RX byte %h with bad stop bit into port_in[%0d]",
           $time, byte_value, BOARD_RX_PIN);

  drive_rx_level(1'b1, UART_BIT_CYCLES);
  drive_rx_level(1'b0, UART_BIT_CYCLES);

  for (int bit_index = 0; bit_index < 8; bit_index++) begin
    drive_rx_level(byte_value[bit_index], UART_BIT_CYCLES);
  end

  drive_rx_level(1'b0, UART_BIT_CYCLES);
  drive_rx_level(1'b1, UART_BIT_CYCLES * 2);
end
endtask

endmodule
