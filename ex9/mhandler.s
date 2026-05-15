;#=====================================================
;# mhandler.s
;#
;# Purpose:
;#   Trap boundary for ECALL services, timer interrupts, and UART interrupts.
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
;#   Timer acknowledgement happens before keypad scanning. UART RX/error
;#   interrupts are cleared at User_Peripheral.sv by draining RXDATA and
;#   clearing sticky errors.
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
        defw net_send_byte
        defw net_recv_byte
        defw net_status
        defw net_clear_errors


external_interrupt_handler:
        addi    sp, sp, -20
        sw      t2, 16[sp]
        sw      t3, 12[sp]
        sw      t4, 8[sp]
        sw      t5, 4[sp]
        sw      t6, 0[sp]

        li      t0, INTERRUPT_CONTROLLER_BASE
        lw      t1, INTERRUPT_REQUESTS[t0]

        andi    t0, t1, TIMER_IRQ_MASK
        beqz    t0, external_interrupt_check_uart

        li      t0, CLOCK_BASE

        li      t1, CLOCK_TERM_CLEAR
        sw      t1, CLOCK_CLEAR[t0]

        call    handle_timer_irq

external_interrupt_check_uart:
        li      t0, INTERRUPT_CONTROLLER_BASE
        lw      t1, INTERRUPT_REQUESTS[t0]
        andi    t0, t1, USER_UART_IRQ_MASK
        beqz    t0, external_interrupt_done

        call    network_handle_uart_irq

external_interrupt_done:
        lw      t6, 0[sp]
        lw      t5, 4[sp]
        lw      t4, 8[sp]
        lw      t3, 12[sp]
        lw      t2, 16[sp]
        addi    sp, sp, 20
        j       trap_return_interrupt
