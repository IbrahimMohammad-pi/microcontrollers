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
;#=====================================================

INCLUDE header.s

initialise:
        li      t2, LCD_BASE
        li      t0, LCD_CLEAR
        sh      t0, [t2]

        li      t2, INTERRUPT_CONTROLLER_BASE
        li      t0, TIMER_IRQ_MASK
        sw      t0, INTERRUPT_ENABLES[t2]
        sw      zero, INTERRUPT_MODE[t2]    ; level-sensitive timer request


        li      t2, CLOCK_BASE
        li      t0, CLOCK_SETUP
        sw      t0, CLOCK_STATUS[t2]
        li      t0, MODULUS_LIMIT
        sw      t0, CLOCK_MODULUS[t2]

        la      sp, machine_stack_base
        call    init_keyboard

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

machine_stack_limit:
        defs MACHINE_STACK_BYTES
machine_stack_base:

ORG 0x0004_0000 
user_code
