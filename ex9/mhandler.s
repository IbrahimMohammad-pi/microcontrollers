mhandler:
        csrrw   sp, MSCRATCH, sp        ; swap to machine stack

        addi    sp, sp, -12             ; save registers used by dispatcher
        sw      t1, 0[sp]
        sw      t0, 4[sp]
        sw      ra, 8[sp]

        csrr    t0, MCAUSE              ; why did we trap?
        bltz    t0, dispatch_interrupt  ; MSB set => interrupt

dispatch_exception:
        andi    t0, t0, 0xF             ; low cause bits
        la      t1, exception_table
        slli    t0, t0, 2
        add     t1, t1, t0
        lw      t1, [t1]
        jalr    t1
        j       trap_return_exception

dispatch_interrupt:
        andi    t0, t0, 0xF             ; low cause bits
        la      t1, interrupt_table
        slli    t0, t0, 2
        add     t1, t1, t0
        lw      t1, [t1]
        jalr    t1
        j       trap_return_interrupt


; -----------------------------------------------------
; Return paths
; Exceptions like ECALL must skip the trapping instruction
; Interrupts must return to the interrupted instruction
; -----------------------------------------------------
trap_return_exception:
        csrr    t0, MEPC
        addi    t0, t0, 4
        csrw    MEPC, t0
        j       trap_restore

trap_return_interrupt:
        j       trap_restore

trap_restore:
        lw      t1, 0[sp]
        lw      t0, 4[sp]
        lw      ra, 8[sp]
        addi    sp, sp, 12
        csrrw   sp, MSCRATCH, sp
        mret


; -----------------------------------------------------
; Cause tables
; -----------------------------------------------------
exception_table:
defw general_exception_handler
defw general_exception_handler
defw general_exception_handler
defw general_exception_handler
defw general_exception_handler
defw general_exception_handler
defw general_exception_handler
defw general_exception_handler
defw ecall_handler                  ; cause 8 = U-mode ECALL
defw general_exception_handler
defw general_exception_handler
defw general_exception_handler
defw general_exception_handler
defw general_exception_handler
defw general_exception_handler
defw general_exception_handler

interrupt_table:
defw general_interrupt_handler
defw general_interrupt_handler
defw general_interrupt_handler
defw general_interrupt_handler
defw general_interrupt_handler
defw general_interrupt_handler
defw general_interrupt_handler
defw general_interrupt_handler
defw general_interrupt_handler
defw general_interrupt_handler
defw general_interrupt_handler
defw external_interrupt_handler     ; cause 11 = machine external interrupt
defw general_interrupt_handler
defw general_interrupt_handler
defw general_interrupt_handler
defw general_interrupt_handler


; -----------------------------------------------------
; ECALL handling
; Keep this path behaving as before
; -----------------------------------------------------
ecall_handler:
        addi    sp, sp, -4
        sw      ra, 0[sp]

        li      t0, 5
        bgeu    a7, t0, ecall_x

        la      t0, ecall_jump
        slli    t1, a7, 2
        add     t0, t0, t1
        lw      t0, [t0]
        jalr    t0

ecall_x:
        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret

ecall_jump:
defw ecall_0
defw read_clock_term
defw clear_display
defw read_button
defw read_key                 ; a7 = 4


; -----------------------------------------------------
; Barebones external interrupt skeleton
; For now this only identifies requests.
; Later: test bits and acknowledge the source here.
; -----------------------------------------------------
external_interrupt_handler:
        addi    sp, sp, -32
        sw      ra, 28[sp]
        sw      t0, 24[sp]
        sw      t1, 20[sp]
        sw      t2, 16[sp]
        sw      t3, 12[sp]
        sw      t4, 8[sp]
        sw      t5, 4[sp]
        sw      t6, 0[sp]

        li      t0, INTERRUPT_CONTROLLER_BASE
        lw      t1, INTERRUPT_REQUESTS[t0]

        ; test timer request bit here
        call    handle_timer_irq

        ; Acknowledge the timer source so the level interrupt can drop.
        li      t2, CLOCK_BASE
        li      t3, 0x10
        sw      t3, CLOCK_CLEAR[t2]

        lw      t6, 0[sp]
        lw      t5, 4[sp]
        lw      t4, 8[sp]
        lw      t3, 12[sp]
        lw      t2, 16[sp]
        lw      t1, 20[sp]
        lw      t0, 24[sp]
        lw      ra, 28[sp]
        addi    sp, sp, 32
        ret


general_exception_handler:
        ret

general_interrupt_handler:
        ret
