;#-----------------------------------------------------
;# File: header.s
;#
;# Purpose:
;#   Shared constants and memory map for Exercise 5.
;#   Included once through init.s before all other source modules.
;#
;# Notes:
;#   Keep hardware addresses, ECALL service numbers, and user-visible
;#   program constants here. Keep purely local algorithm constants in
;#   the file that owns the algorithm.
;#-----------------------------------------------------

ORG 0x0000_0000


;#-----------------------------------------------------
;# Memory layout
;#-----------------------------------------------------
USER_CODE_BASE      EQU 0x0004_0000
MACHINE_STACK_SIZE  EQU 100
USER_STACK_SIZE     EQU 100


;#-----------------------------------------------------
;# Machine-mode trap setup
;#-----------------------------------------------------
MCAUSE_USER_ECALL   EQU 8
MSTATUS_MPP_MASK    EQU 0x0000_1800     ;# MSTATUS bits 12:11 select previous privilege


;#-----------------------------------------------------
;# ECALL service numbers
;#-----------------------------------------------------
ECALL_PRINT_CHAR        EQU 0
ECALL_READ_CLOCK_TERM   EQU 1
ECALL_CLEAR_DISPLAY     EQU 2
ECALL_READ_BUTTON       EQU 3


;#-----------------------------------------------------
;# Stopwatch user program constants
;#-----------------------------------------------------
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


;#-----------------------------------------------------
;# GPIO peripheral
;#-----------------------------------------------------
PORT_BASE           EQU 0x0001_0000
PORT_LED_OFFSET     EQU 0x0
PORT_BUTTON_OFFSET  EQU 0x1


;#-----------------------------------------------------
;# LCD peripheral
;#-----------------------------------------------------
LCD_BASE            EQU 0x0001_0100
LCD_CLEAR           EQU 0b00_0000_0001
LCD_DATA_PORT       EQU 0               ;# offset 0: data/status register
LCD_CTRL_PORT       EQU 1               ;# offset 1: control register

LCD_BUSY_MASK       EQU 0x80            ;# status bit7 = busy flag
LCD_PULSE_DELAY     EQU 10              ;# delay loop count for enable pulse stretch

;# Control bytes: [BL][E][RS][RW], with backlight always on.
CTRL_READ_E1        EQU 0x0D
CTRL_READ_E0        EQU 0x09
CTRL_WRITE_DATA_E0  EQU 0x0A
CTRL_WRITE_DATA_E1  EQU 0x0E
CTRL_WRITE_CMD_E0   EQU 0x08
CTRL_WRITE_CMD_E1   EQU 0x0C


;#-----------------------------------------------------
;# Clock peripheral
;#-----------------------------------------------------
CLOCK_BASE          EQU 0x0001_0200
CLOCK_MODULUS       EQU 0x04
CLOCK_STATUS        EQU 0x0C
CLOCK_CLEAR         EQU 0x10
CLOCK_SET           EQU 0x14

MODULUS_LIMIT       EQU 1_000_000
CLOCK_SETUP         EQU 0b10011         ;# clear_term=1, interrupt_en=0, one_shot=0, modulus=0, rw=1
CLOCK_TERM_MASK     EQU 0x80_00_00_00   ;# terminal-count sticky bit in status register
CLOCK_CLEAR_TERM    EQU 0x00_00_00_10   ;# write bit4 to clear terminal-count sticky bit
CLOCK_NO_TICK       EQU 0
CLOCK_TICK          EQU 1
