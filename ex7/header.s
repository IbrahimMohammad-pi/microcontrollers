;#=====================================================
;# header.s
;#
;# Purpose:
;#   Central constants for the Ex7 program.
;#
;# Exported labels:
;#   none
;#
;# Inputs/outputs:
;#   none
;#
;# Clobbers/preserved registers:
;#   none
;#
;# Hardware timing notes:
;#   LCD_PULSE_DELAY stretches LCD enable pulses.
;#   KEY_SCAN_SETTLE_CYCLES documents the mandatory delay after PIO_CLEAR
;#   before the next row PIO_SET.
;#=====================================================

ORG 0x0000_0000

;# ----------------------------------------------------
;# ECALL service numbers
;# ----------------------------------------------------

ECALL_PRINT_CHAR         EQU 0
ECALL_READ_CLOCK_TERM    EQU 1
ECALL_CLEAR_DISPLAY      EQU 2
ECALL_READ_BUTTONS       EQU 3
ECALL_READ_KEY           EQU 4
ECALL_SERVICE_COUNT      EQU 5


;# ----------------------------------------------------
;# Simple I/O port
;# ----------------------------------------------------

Port_area                EQU 0x0001_0000
LED_port                 EQU 0x0
Buttons                  EQU 0x1


;# ----------------------------------------------------
;# LCD
;# ----------------------------------------------------

LCD_BASE                 EQU 0x0001_0100
LCD_CLEAR                EQU 0b00_0000_0001
LCD_DATA_PORT            EQU 0
LCD_CTRL_PORT            EQU 1
LCD_BUSY_MASK            EQU 0x80
LCD_PULSE_DELAY          EQU 10

;# Control bytes keep the LCD backlight on: [BL][E][RS][RW].
CTRL_READ_E0             EQU 0x09
CTRL_READ_E1             EQU 0x0D
CTRL_WRITE_CMD_E0        EQU 0x08
CTRL_WRITE_CMD_E1        EQU 0x0C
CTRL_WRITE_DATA_E0       EQU 0x0A
CTRL_WRITE_DATA_E1       EQU 0x0E


;# ----------------------------------------------------
;# Clock/timer
;# ----------------------------------------------------

CLOCK_BASE               EQU 0x0001_0200
CLOCK_MODULUS            EQU 0x04
CLOCK_STATUS             EQU 0x0C
CLOCK_CLEAR              EQU 0x10
CLOCK_SET                EQU 0x14

MODULUS_LIMIT            EQU 1_000
CLOCK_SETUP              EQU 0b11011
CLOCK_TERM               EQU 0x80_00_00_00
CLOCK_TERM_CLEAR         EQU 0x00_00_00_10
TIMER_IRQ_MASK           EQU 0x10
TIMER_TICK_MS            EQU 5


;# ----------------------------------------------------
;# Interrupt controller and trap CSR values
;# ----------------------------------------------------

INTERRUPT_CONTROLLER_BASE EQU 0x0001_0400
INTERRUPT_ENABLES        EQU 0x04
INTERRUPT_REQUESTS       EQU 0x08
INTERRUPT_MODE           EQU 0x0C

MCAUSE_CODE_MASK         EQU 0x7FF
MCAUSE_U_ECALL           EQU 8
MCAUSE_MACHINE_EXTERNAL  EQU 11
MSTATUS_MPP_MASK         EQU 0x1800
MSTATUS_MPIE             EQU 0x80
MIE_MEIE                 EQU 0x800


;# ----------------------------------------------------
;# Keyboard PIO
;# ----------------------------------------------------

PIO                      EQU 0x0001_0300
PIO_DATA                 EQU 0
PIO_DIRECTION            EQU 0x04
PIO_CLEAR                EQU 0x08
PIO_SET                  EQU 0x0C

KEYPAD_ROW_DIRECTION     EQU 0xFFFFF0FF
KEYPAD_ROW_MASK          EQU 0x00000F00
KEYPAD_FIRST_ROW         EQU 0x00000800
KEYPAD_ROW_COUNT         EQU 4
KEYPAD_COLUMN_SHIFT      EQU 12
KEYPAD_COLUMN_MASK       EQU 0xF
KEY_SCAN_SETTLE_CYCLES   EQU 8


;# ----------------------------------------------------
;# Debounce, queue, and stack sizes
;# ----------------------------------------------------

DEBOUNCE_MAX             EQU 4
QUEUE_SIZE               EQU 16
QUEUE_MASK               EQU 15

USER_STACK_BYTES         EQU 100
MACHINE_STACK_BYTES      EQU 500
