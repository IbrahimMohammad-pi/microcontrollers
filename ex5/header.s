ORG 0x0000_0000

USER_CODE_BASE      EQU 0x0004_0000
MACHINE_STACK_SIZE  EQU 100
USER_STACK_SIZE     EQU 100
MSTATUS_MPP_MASK    EQU 0x0000_1800     ;# MSTATUS bits 12:11 select previous privilege

ECALL_PRINT_CHAR        EQU 0
ECALL_READ_CLOCK_TERM   EQU 1
ECALL_CLEAR_DISPLAY     EQU 2
ECALL_READ_BUTTON       EQU 3

BUTTON_PAUSE        EQU 0x01
BUTTON_RESET        EQU 0x02
BUTTON_PLAY         EQU 0x04

STOPWATCH_START     EQU 0
PAUSE_RUNNING       EQU 0
PAUSE_PAUSED        EQU 1

DISPLAY_DIGITS      EQU 8
HEX_TOP_SHIFT       EQU 28
NIBBLE_SHIFT        EQU 4
NIBBLE_MASK         EQU 0xF
HEX_DIGIT_LIMIT     EQU 10

Port_area           EQU 0x0001_0000
LED_port            EQU 0x0
Buttons             EQU 0x1

LCD_BASE            EQU 0x0001_0100     ;# base address
LCD_CLEAR           EQU 0b00_0000_0001
LCD_DATA_PORT       EQU 0               ;# offset 0: data/status register
LCD_CTRL_PORT       EQU 1               ;# offset 1: control register

LCD_BUSY_MASK       EQU 0x80            ;# status bit7 = busy flag
LCD_PULSE_DELAY     EQU 10              ;# delay loop count (pulse stretch)

;# Control bytes (Backlight ALWAYS ON)
;# bits: [BL][E][RS][RW]
CTRL_READ_E1        EQU 0x0D            ;# 1101 = BL=1, E=1, RS=0, RW=1
CTRL_READ_E0        EQU 0x09            ;# 1001 = BL=1, E=0, RS=0, RW=1
CTRL_WRITE_DATA_E0  EQU 0x0A            ;# 1010 = BL=1, E=0, RS=1, RW=0
CTRL_WRITE_DATA_E1  EQU 0x0E            ;# 1110 = BL=1, E=1, RS=1, RW=0

CTRL_WRITE_CMD_E0   EQU 0x08            ;# 1001 = BL=1 E=0 RS=0 RW=0
CTRL_WRITE_CMD_E1   EQU 0x0C            ;# 1101 = BL=1 E=1 RS=0 RW=0



CLOCK_BASE      EQU 0x0001_0200
CLOCK_MODULUS   EQU 0x04
CLOCK_STATUS    EQU 0x0C
CLOCK_CLEAR     EQU 0x10
CLOCK_SET       EQU 0x14
MODULUS_LIMIT   EQU 1_000_000

CLOCK_SETUP     EQU 0b10011             ;# clear_term=1, Interrupt_En=0, One_Shot=0, Modulus=0, RW=1
CLOCK_TERM      EQU 0x80_00_00_00       ;# bit mask for 31st bit
