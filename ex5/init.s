;#-----------------------------------------------------
;# File: init.s
;#
;# Purpose:
;#   Machine-mode startup for Exercise 5.
;#   Initialises peripherals, installs the ECALL trap handler,
;#   sets up the machine stack, and enters user code.
;#
;# Notes:
;#   - Interrupts are not enabled in this exercise.
;#   - Clearing MSTATUS.MPP selects user mode for the final mret.
;#   - MSCRATCH stores the machine stack pointer for trap handling.
;#   - Included service files form the machine-mode ECALL service table.
;#-----------------------------------------------------

INCLUDE header.s


initialise:
        ;# Machine code starts here after reset. Set the machine stack before
        ;# installing the trap handler so early ECALLs have a safe stack.
        la      sp, machine_stack_base

        ;# Peripheral setup is done in machine mode before entering user code.
        li      t2, LCD_BASE            ;# Clear LCD peripheral before user code starts
        li      t0, LCD_CLEAR
        sh      t0, [t2]

        li      t2, CLOCK_BASE
        li      t0, CLOCK_SETUP
        sw      t0, CLOCK_STATUS[t2]    ;# Store clock control settings
        li      t0, MODULUS_LIMIT
        sw      t0, CLOCK_MODULUS[t2]   ;# Set clock terminal count

        ;# Install the synchronous ECALL handler and start user code with mret.
        la      t0, mhandler            ;# Point at trap handler code start
        csrw    MTVEC, t0               ;# Save address in system CSR
        csrw    MSCRATCH, sp            ;# Copy machine SP for use in handler
        la      ra, user_code           ;# Point at user code start
        csrw    MEPC, ra                ;# Save as return address
        li      t0, MSTATUS_MPP_MASK    ;# Load MPP mask - bits 12 & 11
        csrc    MSTATUS, t0             ;# Clear MPP bits to enter user mode
        mret                            ;# Start user program

;# Machine-mode service code is placed before the user-code ORG.
INCLUDE mhandler.s 
INCLUDE print_char.s
INCLUDE read_clock_term.s
INCLUDE clear_display.s
INCLUDE read_button.s

machine_stack_limit:
        defs MACHINE_STACK_SIZE
machine_stack_base:

ORG USER_CODE_BASE
user_code
