# User Peripheral UART

This file documents the memory-mapped UART implemented in `User_Peripheral.sv`.
It is intended for communication between the lab FPGA system and an Arduino Uno.

## Hardware Summary

The user peripheral sits in the protected user-I/O expansion region:

```text
UART_BASE = 0x0002_0000
```

The UART format is:

```text
9600 baud
8 data bits
No parity
1 stop bit
Idle line high
Start bit low
Data sent least-significant bit first
```

Connector routing used by this design:

```text
port_out[24] = FPGA UART TX output -> Arduino RX
port_in[23]  = FPGA UART RX input  <- Arduino TX through resistor divider
```

The Arduino Uno is a 5 V board. The FPGA I/O is 3.3 V, so connect Arduino TX to
FPGA RX through a voltage divider or level shifter. FPGA TX at 3.3 V can normally
be read by the Arduino as a logic high.

Always connect grounds:

```text
FPGA GND <-> Arduino GND
```

## Pin Function Register

The physical connector pins normally belong to the PIO. Software must route the
chosen pins to `User_Peripheral.sv` by writing the system controller Pin Function
register:

```text
PIN_FUNCTION = 0x0001_0708
```

Set bits 23 and 24:

```text
(1 << 23) | (1 << 24) = 0x0180_0000
```

Example:

```asm
PIN_FUNCTION EQU 0x00010708

        li      t0, PIN_FUNCTION
        li      t1, 0x01800000
        sw      t1, 0[t0]
```

Access to `0x0001_xxxx` and `0x0002_xxxx` is privileged in the lab system. Run
this from privileged code or through the lab OS mechanism you are using for I/O.

## Register Map

All registers are word-aligned and accessed as 32-bit words.

```text
Base: 0x0002_0000

Offset  Name     Access  Description
0x00    TXDATA   W/R     Write data[7:0] to transmit. Read last accepted TX byte.
0x04    RXDATA   R       Read received byte in data[7:0]. Reading clears rx_ready.
0x08    STATUS   R       UART status flags.
0x0C    CONTROL  W/R     Mode bits, interrupt enables, and write-only commands.
```

## STATUS Register

`STATUS = UART_BASE + 0x08`

```text
bit 0  tx_ready       1 means TXDATA can accept a byte
bit 1  tx_busy        1 means transmitter or holding register is busy
bit 2  rx_ready       1 means RXDATA contains an unread byte
bit 3  rx_overrun     sticky: a byte arrived while rx_ready was still set
bit 4  tx_write_busy  sticky: software wrote TXDATA while tx_ready was 0
bit 5  loopback       current loopback mode
bit 8  rx_pin         sampled external RX pin, port_in[23]
bit 9  tx_pin         current TX output, port_out[24]
```

Software should poll `tx_ready` before writing `TXDATA`. If it writes while
`tx_ready` is 0, the byte is not queued and `tx_write_busy` is set.

Software should read `RXDATA` when `rx_ready` is 1. The read acknowledges the
byte and allows the receiver to accept another byte.

## CONTROL Register

`CONTROL = UART_BASE + 0x0C`

Stored bits:

```text
bit 0   loopback enable
bit 8   RX interrupt enable
bit 9   TX-ready interrupt enable
bit 10  error interrupt enable
```

Write-only command bit:

```text
bit 16  clear sticky error flags when written as 1
```

Bit 16 is not stored in the `control` register. It is used directly from the
write data bus to clear:

```text
rx_overrun
tx_write_busy
```

Useful values:

```text
0x0000       external UART mode, interrupts disabled
0x0001       internal loopback mode
0x0100       enable RX interrupt
0x0200       enable TX-ready interrupt
0x0400       enable error interrupt
0x0700       enable all UART interrupts
0x00010000   clear sticky error flags and disable stored control bits
```

To clear errors while preserving control settings, OR the command bit into the
settings you want to keep. For example, loopback plus clear errors:

```text
0x00010001
```

## Sending A Byte

```asm
UART_BASE   EQU 0x00020000
UART_TXDATA EQU 0x00
UART_STATUS EQU 0x08

        li      s0, UART_BASE

wait_tx:
        lw      t0, UART_STATUS[s0]
        andi    t0, t0, 0x01        ; STATUS[0] = tx_ready
        beqz    t0, wait_tx

        li      t1, 'A'
        sw      t1, UART_TXDATA[s0]
```

## Receiving A Byte

```asm
UART_BASE   EQU 0x00020000
UART_RXDATA EQU 0x04
UART_STATUS EQU 0x08

        li      s0, UART_BASE

wait_rx:
        lw      t0, UART_STATUS[s0]
        andi    t0, t0, 0x04        ; STATUS[2] = rx_ready
        beqz    t0, wait_rx

        lw      t1, UART_RXDATA[s0] ; received byte is in t1[7:0]
```

## Internal Loopback Test

Loopback connects the receiver input to the internal transmitter output:

```systemverilog
rx_pin = control[0] ? tx_pin : port_in[23];
```

This lets you test the UART without any Arduino wiring.

```asm
UART_BASE   EQU 0x00020000
UART_TXDATA EQU 0x00
UART_RXDATA EQU 0x04
UART_STATUS EQU 0x08
UART_CTRL   EQU 0x0C

        li      s0, UART_BASE

        li      t0, 0x0001
        sw      t0, UART_CTRL[s0]      ; enable loopback

wait_tx_loop:
        lw      t0, UART_STATUS[s0]
        andi    t0, t0, 0x01
        beqz    t0, wait_tx_loop

        li      t1, 'A'
        sw      t1, UART_TXDATA[s0]

wait_rx_loop:
        lw      t0, UART_STATUS[s0]
        andi    t0, t0, 0x04
        beqz    t0, wait_rx_loop

        lw      t2, UART_RXDATA[s0]    ; should read 0x41
```

## Internal Design Notes

`User_Peripheral.sv` wraps two helper modules:

```text
user_uart_tx
user_uart_rx
```

The transmitter and receiver are separate internally, but they are exposed to
software as one memory-mapped UART peripheral.

The transmit side uses a one-byte holding register:

```text
TXDATA write -> tx_hold -> user_uart_tx -> tx_pin -> port_out[24]
```

`tx_pending` means the holding byte has not yet been accepted by the TX core.
`tx_core_ready` comes from the TX core. `tx_ready` is high when software may
write another byte.

The receive side holds one unread byte:

```text
port_in[23] -> rx_pin -> user_uart_rx -> rx_data/RXDATA
```

`rx_valid` is exposed as `STATUS[2]`. Reading `RXDATA` asserts `rx_ready` for
one bus access, which lets the RX core clear `rx_valid`.

The receiver has a small majority filter on the incoming signal. It does not
currently expose a framing-error status bit. The sticky receive-side error is
`rx_overrun`, which means a new byte completed while the previous byte was still
unread.

## Arduino Wiring

For Arduino `SoftwareSerial` using D10 as RX and D11 as TX:

```text
FPGA port_out[24] / TX  -> Arduino D10 / RX
Arduino D11 / TX        -> voltage divider -> FPGA port_in[23] / RX
FPGA GND                -> Arduino GND
```

Voltage divider example:

```text
Arduino D11/TX ----[10k]----+---- FPGA RX / port_in[23]
                            |
                          [20k]
                            |
GND ------------------------+---- Arduino GND + FPGA GND
```

This divides Arduino 5 V down to about 3.33 V:

```text
5V * 20k / (10k + 20k) = 3.33V
```

## Questa Simulation

`User_Testbench.sv` is set up to test the UART before you synthesize or connect
the Arduino. In Questa, compile the user RTL and simulate `User_Testbench`.

The testbench checks:

```text
1. Reset state and pin directions
2. Internal loopback using CONTROL[0]
3. TX serial waveform on port_out[24]
4. RX serial input driven into port_in[23]
5. Sticky tx_write_busy error and CONTROL bit 16 clear command
```

The console should end with:

```text
PASS: User_Peripheral UART basic tests passed
```

If you see a `FAIL:` line, start with the first failure printed. Later failures
can be side effects of the first one.

Useful waveform signals to add:

```text
/User_Testbench/clk
/User_Testbench/reset
/User_Testbench/read
/User_Testbench/write
/User_Testbench/address
/User_Testbench/data_in
/User_Testbench/data_out
/User_Testbench/port_in
/User_Testbench/port_out
/User_Testbench/port_direction
/User_Testbench/irq
/User_Testbench/DUT/control
/User_Testbench/DUT/status
/User_Testbench/DUT/tx_pin
/User_Testbench/DUT/rx_pin
/User_Testbench/DUT/tx_hold
/User_Testbench/DUT/tx_pending
/User_Testbench/DUT/tx_core_ready
/User_Testbench/DUT/tx_core_valid
/User_Testbench/DUT/rx_data
/User_Testbench/DUT/rx_valid
/User_Testbench/DUT/rx_read
/User_Testbench/DUT/rx_overrun
/User_Testbench/DUT/tx_write_busy
```

For the TX helper module, add:

```text
/User_Testbench/DUT/uart_tx_inst/state
/User_Testbench/DUT/uart_tx_inst/clk_cnt
/User_Testbench/DUT/uart_tx_inst/data_cnt
/User_Testbench/DUT/uart_tx_inst/data_r
/User_Testbench/DUT/uart_tx_inst/sig_r
/User_Testbench/DUT/uart_tx_inst/ready_r
```

For the RX helper module, add:

```text
/User_Testbench/DUT/uart_rx_inst/state
/User_Testbench/DUT/uart_rx_inst/clk_cnt
/User_Testbench/DUT/uart_rx_inst/data_cnt
/User_Testbench/DUT/uart_rx_inst/data_tmp_r
/User_Testbench/DUT/uart_rx_inst/data_r
/User_Testbench/DUT/uart_rx_inst/valid_r
/User_Testbench/DUT/uart_rx_inst/sig_r
```

What to look for:

```text
Reset:
  port_direction[24] should be 0.
  port_direction[23] should be 1.
  port_out[24] should idle high.
  STATUS[0] should be 1.

Loopback:
  CONTROL[0] should become 1.
  rx_pin should follow tx_pin internally.
  After TX sends 0x55, rx_valid should rise.
  Reading RXDATA should clear rx_valid.

TX waveform:
  port_out[24] should idle high.
  It should go low for one start bit.
  Then it should output 8 data bits, least-significant bit first.
  Then it should return high for the stop bit.

RX injection:
  port_in[23] should be driven low for a start bit by the testbench.
  rx_pin should follow port_in[23] when loopback is disabled.
  rx_valid should rise after the stop bit.
  RXDATA[7:0] should match the injected byte.

Sticky error:
  Writing TXDATA while STATUS[0] is 0 should set STATUS[4].
  Writing CONTROL with bit 16 set should clear STATUS[4].
```

Yes, you should analyse waveforms. The console tells you whether the tests
passed, but the waveform tells you why. The most important signals are
`port_out[24]`, `port_in[23]`, `tx_pin`, `rx_pin`, `status`, and the two FSM
`state` signals inside `uart_tx_inst` and `uart_rx_inst`.
