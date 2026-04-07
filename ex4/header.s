ORG 0x0000_0000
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