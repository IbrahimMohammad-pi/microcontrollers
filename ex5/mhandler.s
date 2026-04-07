mhandler:
        csrrw   sp, MSCRATCH, sp        ;# Save User SP, get Machine SP
        subi    sp, sp, 4               ;# Push working registers
        sw      ra, [sp]                ;# Handy for later ’calls’

        csrr    t0, MCAUSE              ;# Read why we came here
        andi    t0, t0, 0xF             ;# Cautious - guarantees in range
        la      t1, trap_table          ;# Pointer to table
        slli    t0, t0, 2               ;# Multiply cause to word offset
        add     t1, t0, t1              ;# Index into table
        lw      t1, [t1]                ;# Get handler address
        jalr    t1                      ;# Call specific handler (RA is implicit)

trap_return:
        csrrw   t0, MEPC, t0            ;# Find the trapping instruction PC
        addi    t0, t0, 4               ;# Correct to a return address
        csrrw   t0, MEPC, t0            ;# swap back
        lw      ra, 0[sp]
        addi    sp, sp, 4
        csrrw   sp, MSCRATCH, sp        ;# restore user sp into sp
        mret

trap_table:
defw general_handler                    ;# Addresses of handler code
defw general_handler 
defw general_handler 
defw general_handler 
defw general_handler 
defw general_handler 
defw general_handler 
defw general_handler 
defw ecall_handler                      ;# this is the ecall
defw general_handler
defw general_handler
defw general_handler
defw general_handler
defw general_handler
defw general_handler
defw general_handler                    ;# this is 15

ecall_handler:
        addi    sp, sp, -4
        sw      ra, 0[sp]
        li      t0, 5                   ;# Check argument is legitimate
        bgeu    a7, t0, ecall_x         ;# Out of range default
        la      t0, ecall_jump          ;# Point at table
        slli    t1, a7, 2               ;# Calculate index (in words)
        add     t0, t0, t1 
        lw      t0, [t0]                ;# Load address of service routine
        jalr    t0                      ;# and jump to it.

        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret
ecall_jump:
defw ecall_0                            ;# Jump table of (code) pointers 
defw read_clock_term
defw clear_display
defw read_button
ecall_x:
        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret

general_handler:
        ret

