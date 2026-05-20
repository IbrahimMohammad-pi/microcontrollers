;#=====================================================
;# header.s
;#
;# Purpose:
;#   Central constants for the Ex9 program.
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
ECALL_CLEAR_DISPLAY      EQU 1
ECALL_READ_KEY           EQU 2
ECALL_NET_SEND_BYTE      EQU 3
ECALL_NET_RECV_BYTE      EQU 4
ECALL_NET_STATUS         EQU 5
ECALL_NET_CLEAR_ERRORS   EQU 6
ECALL_GET_TICKS          EQU 7
ECALL_SERVICE_COUNT      EQU 8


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
CLOCK_COUNT              EQU 0x00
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
INTERRUPT_INPUTS         EQU 0x00
INTERRUPT_ENABLES        EQU 0x04
INTERRUPT_REQUESTS       EQU 0x08
INTERRUPT_MODE           EQU 0x0C
INTERRUPT_EDGE_CLEAR     EQU 0x10
INTERRUPT_EDGE_SET       EQU 0x14
INTERRUPT_OUTPUT         EQU 0x1C

MCAUSE_CODE_MASK         EQU 0x7FF
MCAUSE_U_ECALL           EQU 8
MCAUSE_MACHINE_EXTERNAL  EQU 11
MSTATUS_MPP_MASK         EQU 0x1800
MSTATUS_MPIE             EQU 0x80
MIE_MEIE                 EQU 0x800

USER_UART_RX_IRQ_MASK    EQU 0x01
USER_UART_TX_IRQ_MASK    EQU 0x02
USER_UART_ERR_IRQ_MASK   EQU 0x04
USER_UART_IRQ_MASK       EQU 0x01
; Enable timer and UART RX-ready interrupts.
; UART sticky errors remain visible through ECALL_NET_STATUS/CLEAR_ERRORS.
; TX-ready stays disabled because it is high whenever the transmitter is idle.
KERNEL_IRQ_ENABLE_MASK   EQU 0x11


;# ----------------------------------------------------
;# User peripheral UART / Arduino network link
;# ----------------------------------------------------

PIN_FUNCTION             EQU 0x0001_0708
USER_OUTPUT_SOURCE       EQU 0x0001_070C
USER_UART_PIN_MASK       EQU 0x0180_0000
; control_io packs LED source in bits 7:0 and LCD source in bits 8/9.
; Use a word write: byte stores are replicated by store_just before MMIO.
USER_LED_SOURCE_WORD     EQU 0x0000_00FF  ; user LEDs, normal LCD path

UART_BASE                EQU 0x0002_0000
UART_TXDATA              EQU 0x00
UART_RXDATA              EQU 0x04
UART_STATUS              EQU 0x08
UART_CONTROL             EQU 0x0C

UART_STATUS_TX_READY     EQU 0x01
UART_STATUS_TX_BUSY      EQU 0x02
UART_STATUS_RX_READY     EQU 0x04
UART_STATUS_RX_OVERRUN   EQU 0x08
UART_STATUS_TX_WR_BUSY   EQU 0x10
UART_STATUS_ERROR_MASK   EQU 0x18
UART_STATUS_RX_PIN       EQU 0x100
UART_STATUS_TX_PIN       EQU 0x200

UART_CTRL_LOOPBACK       EQU 0x0001
UART_CTRL_IRQ_RX         EQU 0x0100
UART_CTRL_IRQ_TX         EQU 0x0200
UART_CTRL_IRQ_ERR        EQU 0x0400
UART_CTRL_RUNTIME        EQU 0x0100
UART_CTRL_CLEAR_ONLY     EQU 0x0001_0000
UART_CTRL_CLEAR_ERRORS   EQU 0x0001_0100

NET_RX_QUEUE_SIZE        EQU 16
NET_RX_QUEUE_MASK        EQU 15

NET_STATUS_RX_AVAILABLE  EQU 0x01
NET_STATUS_TX_READY      EQU 0x02
NET_STATUS_RX_OVERFLOW   EQU 0x04
NET_STATUS_UART_OVERRUN  EQU 0x08
NET_STATUS_UART_TX_BUSY  EQU 0x10
NET_STATUS_UART_RX_READY EQU 0x20
NET_STATUS_UART_RX_PIN   EQU 0x40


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

USER_STACK_BYTES         EQU 256
MACHINE_STACK_BYTES      EQU 500
