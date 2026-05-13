;#=====================================================
;# mhandler.s
;#
;# Purpose:
;#   Trap boundary for ECALL services and machine external timer interrupts.
;#
;# Exported labels:
;#   mhandler
;#   ecall_handler
;#   external_interrupt_handler
;#
;# Inputs/outputs:
;#   ECALL input a7 selects the service. Service outputs follow their own
;#   contracts, for example read_key returns a0.
;#
;# Clobbers/preserved registers:
;#   Saves user t0, t1, and ra. ECALL services may clobber caller-saved
;#   registers according to their contracts.
;#
;# Hardware timing notes:
;#   Timer acknowledgement happens before keypad scanning so a later level
;#   request can pend while debounce work is running.
;#
;# Rationale:
;#   The dispatcher needs t0/t1, and jalr/calls need ra. Timer code relies on
;#   those three already being protected and saves only t2-t6 itself.
;#=====================================================

mhandler:
        csrrw   sp, MSCRATCH, sp

        addi    sp, sp, -12
        sw      t0, 0[sp]
        sw      t1, 4[sp]
        sw      ra, 8[sp]

        csrr    t0, MCAUSE
        bltz    t0, dispatch_interrupt

dispatch_exception:
        li      t1, MCAUSE_U_ECALL
        beq     t0, t1, ecall_handler
        j       trap_return_exception

dispatch_interrupt:
        andi    t0, t0, MCAUSE_CODE_MASK
        li      t1, MCAUSE_MACHINE_EXTERNAL
        beq     t0, t1, external_interrupt_handler
        j       trap_return_interrupt


;# ----------------------------------------------------
;# Return paths
;# ----------------------------------------------------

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


;# ----------------------------------------------------
;# Exported routines
;# ----------------------------------------------------

ecall_handler:
        li      t1, ECALL_SERVICE_COUNT
        la      t0, ecall_jump
        bgeu    a7, t1, trap_return_exception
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
        defw read_key


external_interrupt_handler:
        li      t0, INTERRUPT_CONTROLLER_BASE
        lw      t1, INTERRUPT_REQUESTS[t0]
        li      t0, CLOCK_BASE
        andi    t1, t1, TIMER_IRQ_MASK
        beqz    t1, trap_return_interrupt

        li      t1, CLOCK_TERM_CLEAR
        sw      t1, CLOCK_CLEAR[t0]

        call    handle_timer_irq
        j       trap_return_interrupt
