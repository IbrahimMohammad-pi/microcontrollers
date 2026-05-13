;#-----------------------------------------------------
;# File: mhandler.s
;#
;# Purpose:
;#   Machine-mode trap handler for Exercise 5.
;#   Dispatches user ECALL services through a checked jump table.
;#
;# ECALL services:
;#   a7 = 0  print one character from a0
;#   a7 = 1  read clock terminal bit, returns a0 = 0/1
;#   a7 = 2  clear LCD display
;#   a7 = 3  read buttons, returns a0 = button state
;#
;# Notes:
;#   - This exercise only expects synchronous ECALL traps.
;#   - Interrupt dispatch is intentionally absent; later exercises introduce it.
;#   - MSCRATCH holds the machine stack pointer while user code runs.
;#   - The handler saves user ra because service calls overwrite ra.
;#   - ECALL_TABLE_ENTRIES is derived from table labels; do not count
;#     table entries by hand when adding or removing services.
;#   - Clobbers t0 and a7; service routines may clobber their own temporaries.
;#-----------------------------------------------------

TABLE_ENTRY_SHIFT  EQU 2
INSTRUCTION_BYTES  EQU 4


mhandler:
        ;# Swap onto the machine stack. The user SP is kept in MSCRATCH until
        ;# trap_return swaps it back immediately before mret.
        csrrw   sp, MSCRATCH, sp        ;# Swap user SP for machine SP
        addi    sp, sp, -4
        sw      ra, 0[sp]                ;# Preserve user return address

        ;# Exercise 5 only expects U-mode ECALL. Unknown synchronous traps are
        ;# treated like invalid ECALLs: skip the trapping instruction and return.
        csrr    t0, MCAUSE
        xori    t0, t0, MCAUSE_USER_ECALL ;# Zero only for U-mode ECALL
        bnez    t0, general_handler

ecall_handler:
        ;# Bounds-check a7 before using it as a table index.
        li      t0, ECALL_TABLE_ENTRIES
        bgeu    a7, t0, trap_return      ;# Ignore unknown services safely

        la      t0, ecall_jump
        slli    a7, a7, TABLE_ENTRY_SHIFT ;# Convert service number to word offset
        add     t0, t0, a7
        lw      t0, 0[t0]
        jalr    t0                       ;# Service returns to trap_return

trap_return:
        ;# ECALL is a synchronous exception, so return after the trapping ecall.
        csrr    t0, MEPC
        addi    t0, t0, INSTRUCTION_BYTES
        csrw    MEPC, t0

        lw      ra, 0[sp]
        addi    sp, sp, 4
        csrrw   sp, MSCRATCH, sp
        mret


ecall_jump:
defw print_character
defw read_clock_term
defw clear_display
defw read_button
ecall_jump_end:

ECALL_TABLE_ENTRIES EQU (ecall_jump_end - ecall_jump) >> TABLE_ENTRY_SHIFT


general_handler:
        j       trap_return
