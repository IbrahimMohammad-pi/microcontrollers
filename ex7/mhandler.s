mhandler:
        csrrw   sp, MSCRATCH, sp        ; swap to machine stack

        addi    sp, sp, -12             ; save dispatcher scratch + user ra
        sw      t0, 0[sp]
        sw      t1, 4[sp]
        sw      ra, 8[sp]

        csrr    t0, MCAUSE              ; why did we trap?
        bltz    t0, dispatch_interrupt  ; MSB set => interrupt

dispatch_exception:
        li      t1, 8                   ; U-mode ECALL
        beq     t0, t1, ecall_handler
        j       trap_return_exception   ; preserve previous "skip exception" behaviour

dispatch_interrupt:
        slli    t0, t0, 1               ; clear interrupt flag without aliasing cause
        srli    t0, t0, 1
        li      t1, 11                  ; machine external interrupt
        beq     t0, t1, external_interrupt_handler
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

trap_return_interrupt:
trap_restore:
        lw      t0, 0[sp]
        lw      t1, 4[sp]
        lw      ra, 8[sp]
        addi    sp, sp, 12
        csrrw   sp, MSCRATCH, sp
        mret


; -----------------------------------------------------
; ECALL handling
; Bounded service jump table: a7 must be 0..4 before indexing.
; -----------------------------------------------------
ecall_handler:
        li      t0, 5
        bgeu    a7, t0, trap_return_exception

        la      t0, ecall_jump
        slli    t1, a7, 2
        add     t0, t0, t1
        lw      t0, [t0]
        jalr    t0
        j       trap_return_exception

ecall_jump:
defw ecall_0
defw read_clock_term
defw clear_display
defw read_button
defw read_key                 ; a7 = 4


; -----------------------------------------------------
; External interrupt handling
; Only the timer source is enabled by init.s. Test bit 4 before handling.
; -----------------------------------------------------
external_interrupt_handler:
        li      t0, INTERRUPT_CONTROLLER_BASE
        lw      t1, INTERRUPT_REQUESTS[t0]
        andi    t1, t1, 0x10
        beqz    t1, trap_return_interrupt

        ; Clear the level source before scanning so a later tick can repend.
        li      t0, CLOCK_BASE
        li      t1, 0x10
        sw      t1, CLOCK_CLEAR[t0]

        call    handle_timer_irq
        j       trap_return_interrupt
