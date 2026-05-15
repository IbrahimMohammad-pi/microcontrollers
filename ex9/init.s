;#=====================================================
;# init.s
;#
;# Purpose:
;#   Initialise peripherals, install the trap handler, and enter user code.
;#
;# Exported labels:
;#   initialise
;#   user_code
;#   machine_stack_limit
;#   machine_stack_base
;#
;# Inputs/outputs:
;#   none; control transfers to user_code with mret.
;#
;# Clobbers/preserved registers:
;#   Clobbers sp, ra, t0-t2 and machine CSRs during boot.
;#   No caller state exists yet, so no register preservation is required.
;#
;# Hardware timing notes:
;#   The timer modulus defines the interrupt cadence used by keypad debounce.
;#   UART RX/error interrupts are level-sensitive and are cleared at the
;#   User_Peripheral.sv source by reading RXDATA or clearing sticky errors.
;#=====================================================

INCLUDE header.s

initialise:
        li      t2, LCD_BASE
        li      t0, LCD_CLEAR
        sh      t0, [t2]

        li      t2, INTERRUPT_CONTROLLER_BASE
        sw      zero, INTERRUPT_MODE[t2]        ; level-sensitive UART/timer
        sw      zero, INTERRUPT_ENABLES[t2]     ; keep external IRQs masked during setup


        li      t2, CLOCK_BASE
        sw      zero, CLOCK_COUNT[t2]
        li      t0, MODULUS_LIMIT
        sw      t0, CLOCK_MODULUS[t2]
        li      t0, CLOCK_TERM_CLEAR
        sw      t0, CLOCK_CLEAR[t2]
        li      t0, CLOCK_SETUP
        sw      t0, CLOCK_STATUS[t2]

        li      t2, PIN_FUNCTION
        li      t0, USER_UART_PIN_MASK
        sw      t0, [t2]                         ; pins 23/24 -> User_Peripheral.sv

        li      t2, USER_OUTPUT_SOURCE
        li      t0, USER_LED_SOURCE_WORD
        sw      t0, [t2]                         ; debug LEDs from user peripheral; LCD stays normal

        la      sp, machine_stack_base
        call    init_keyboard
        call    init_network_uart

        li      t2, INTERRUPT_CONTROLLER_BASE
        li      t0, KERNEL_IRQ_ENABLE_MASK
        sw      t0, INTERRUPT_ENABLES[t2]

        li      t0, MSTATUS_MPP_MASK
        csrrc   zero, MSTATUS, t0       ; mret enters user mode when available

        li      t0, MSTATUS_MPIE
        csrrs   zero, MSTATUS, t0       ; mret restores MIE from MPIE

        li      t1, MIE_MEIE
        csrrs   zero, MIE, t1

        la      t0, mhandler
        csrw    MTVEC, t0
        csrw    MSCRATCH, sp            ; handler swaps user sp with this stack
        la      ra, user_code
        csrw    MEPC, ra
        mret

INCLUDE mhandler.s 
INCLUDE print_char.s
INCLUDE read_clock_term.s
INCLUDE clear_display.s
INCLUDE read_button.s
INCLUDE timer_debounce.s
INCLUDE network_uart.s

machine_stack_limit:
        defs MACHINE_STACK_BYTES
machine_stack_base:

ORG 0x0004_0000 
user_code
