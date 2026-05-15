# Exercise 9 Project Goal

The goal of this project is to build a working hardware/software communication link between the lab FPGA system and an Arduino Uno using a custom memory-mapped UART peripheral.

The FPGA board contains a RISC-V processor implemented inside the Spartan-7 FPGA. The project extends that system by adding user-designed SystemVerilog hardware in `User_Peripheral.sv`. The RISC-V software should be able to access this hardware through the user peripheral address range at `0x0002_0000`, while the hardware drives and samples external connector pins connected to the Arduino.

## What The Project Demonstrates

This project is intended to show hardware/software co-design:

- SystemVerilog is used to create real UART transmit and receive hardware inside the FPGA.
- RISC-V assembly code controls the UART through memory-mapped registers.
- The FPGA communicates with an external Arduino over physical wires.
- The design handles the voltage difference between the 3.3 V FPGA pins and the 5 V Arduino pins.
- Simulation is used to verify the peripheral before relying on breadboard wiring.

## Hardware Objective

The custom FPGA peripheral should expose a UART interface on the expansion connector:

```text
FPGA port_out[24] -> Arduino RX
Arduino TX        -> voltage divider -> FPGA port_in[23]
FPGA GND          -> Arduino GND
```

The UART should use:

```text
9600 baud
8 data bits
No parity
1 stop bit
```

The Arduino TX signal must be level-shifted down before reaching the FPGA, because the Arduino Uno uses 5 V logic and the FPGA uses 3.3 V logic.

## Software Objective

The RISC-V program should interact with the UART by reading and writing memory-mapped registers:

```text
0x0002_0000 + 0x00  TXDATA
0x0002_0000 + 0x04  RXDATA
0x0002_0000 + 0x08  STATUS
0x0002_0000 + 0x0C  CONTROL
```

Software should poll `STATUS` to check whether the UART can accept a transmit byte or has received a byte. It should then write `TXDATA` to send data or read `RXDATA` to receive data.

The program must also configure the system pin-function register so the chosen connector pins are routed to the user peripheral rather than the default PIO:

```text
0x0001_0708 <- 0x0180_0000
```

This selects user-peripheral control for pins 23 and 24.

## Testing Objective

The design should be tested in stages:

1. Simulate the UART peripheral using `User_Testbench.sv`.
2. Use internal loopback mode to check that transmitted bytes can be received without external wiring.
3. Check the simulated TX waveform on `port_out[24]`.
4. Simulate an Arduino-style RX waveform into `port_in[23]`.
5. Connect the Arduino and verify real serial communication on hardware.

The project is successful when the FPGA can reliably send bytes to the Arduino, and ideally also receive bytes back from the Arduino, using the custom UART peripheral controlled by RISC-V software.

## Final Outcome

By the end of the project, the system should show that a processor running software can control custom FPGA hardware, and that the custom hardware can communicate with an external microcontroller through a real electrical interface.

This is the central point of the project: the UART is not just a software routine. It is a hardware peripheral built into the FPGA, connected to the processor through registers and to the outside world through physical pins.
