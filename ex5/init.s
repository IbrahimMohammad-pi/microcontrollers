
INCLUDE header.s


initialise:
        li      t2, LCD_BASE            ;# loading the lcd peripheral and clearing it.
        li      t0, LCD_CLEAR
        sh      t0, [t2]

        li      t2, CLOCK_BASE
        li      t0, CLOCK_SETUP
        sw      t0, CLOCK_STATUS[t2]    ;#storing the relevant control signals.
        li      t0, MODULUS_LIMIT
        sw      t0, CLOCK_MODULUS[t2]   ;#setting the limit to the clock. 

        la      sp, machine_stack_base  
        li      t0, 0x0000_1800         ;# Load MPP mask - bits 12 & 11
        csrc    MSTATUS, t0             ;# Clear MPP bits in status
        la      t0, mhandler            ;# Point at trap handler code start
        csrw    MTVEC, t0               ;# Save address in system CSR
        csrw    MSCRATCH, sp            ;# Copy ‘machine’ SP for use in handler
        la      ra, user_code           ;# Point at user code start
        csrw    MEPC, ra                ;# Save as ‘return address’
        mret                            ;# ‘Return’ to programme star

INCLUDE mhandler.s 
INCLUDE print_char.s
INCLUDE read_clock_term.s
INCLUDE clear_display.s
INCLUDE read_button.s

machine_stack_limit:
        defs 100
machine_stack_base:

ORG 0x0004_0000 
user_code