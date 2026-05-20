;#=====================================================
;# network_uart.s
;#
;# Purpose:
;#   Kernel-owned byte stream for Arduino/network traffic over the Ex9
;#   User_Peripheral.sv UART. User code sees network-style ECALLs rather than
;#   raw UART registers.
;#
;# Exported labels:
;#   init_network_uart
;#   network_handle_uart_irq
;#   net_send_byte
;#   net_recv_byte
;#   net_status
;#   net_clear_errors
;#
;# Hardware wiring:
;#   User_Peripheral.sv maps UART TX to port_out[24] and UART RX to port_in[23].
;#   init.s routes those pins to the user peripheral through PIN_FUNCTION.
;#
;# Interrupt notes:
;#   User IRQ bit 0 is RX-ready, bit 1 is TX-ready, and bit 2 is UART error.
;#   TX-ready is deliberately not enabled because it is level-high while idle.
;#=====================================================


;# ----------------------------------------------------
;# Initialisation
;# ----------------------------------------------------

init_network_uart:
        la      t0, net_rx_head
        sw      zero, [t0]
        la      t0, net_rx_tail
        sw      zero, [t0]
        la      t0, net_rx_overflow
        sw      zero, [t0]
        la      t0, net_uart_error_latch
        sw      zero, [t0]

        li      t0, UART_BASE
        li      t1, UART_CTRL_CLEAR_ONLY
        sw      t1, UART_CONTROL[t0]        ; clear stale UART errors before IRQs are exposed

init_network_uart_drain_rx:
        lw      t1, UART_STATUS[t0]
        andi    t1, t1, UART_STATUS_RX_READY
        beqz    t1, init_network_uart_enable_irqs
        lw      t1, UART_RXDATA[t0]         ; discard any byte captured during reset/setup
        j       init_network_uart_drain_rx

init_network_uart_enable_irqs:
        li      t1, UART_CTRL_RUNTIME
        sw      t1, UART_CONTROL[t0]        ; enable RX IRQ, leave TX-ready/error IRQs disabled

        ret


;# ----------------------------------------------------
;# Interrupt service
;# ----------------------------------------------------

network_handle_uart_irq:
        addi    sp, sp, -4
        sw      ra, 0[sp]

        li      t0, UART_BASE

network_irq_drain_rx:
        lw      t2, UART_STATUS[t0]
        andi    t3, t2, UART_STATUS_RX_READY
        beqz    t3, network_irq_record_errors

        lw      t3, UART_RXDATA[t0]         ; reading RXDATA clears rx_ready
        call    network_enqueue_rx_byte
        j       network_irq_drain_rx

network_irq_record_errors:
        andi    t3, t2, UART_STATUS_ERROR_MASK
        beqz    t3, network_irq_done

        la      t4, net_uart_error_latch
        lw      t5, [t4]
        or      t5, t5, t3
        sw      t5, [t4]

        li      t3, UART_CTRL_CLEAR_ERRORS
        sw      t3, UART_CONTROL[t0]        ; preserve RX IRQ enable while clearing sticky errors

network_irq_done:
        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret


network_enqueue_rx_byte:
        la      t4, net_rx_head
        lw      t5, [t4]

        addi    t6, t5, 1
        andi    t6, t6, NET_RX_QUEUE_MASK

        la      t1, net_rx_tail
        lw      t2, [t1]
        beq     t6, t2, network_enqueue_full

        la      t1, net_rx_queue
        add     t1, t1, t5
        sb      t3, 0[t1]

        sw      t6, [t4]
        ret

network_enqueue_full:
        li      t6, 1
        la      t1, net_rx_overflow
        sw      t6, [t1]
        ret


;# ----------------------------------------------------
;# ECALL services
;# ----------------------------------------------------

net_send_byte:
        li      t0, UART_BASE

net_send_wait_ready:
        lw      t1, UART_STATUS[t0]
        andi    t1, t1, UART_STATUS_TX_READY
        beqz    t1, net_send_wait_ready

        sw      a0, UART_TXDATA[t0]
        ret


net_recv_byte:
        la      t0, net_rx_tail
        lw      t1, [t0]

        la      t2, net_rx_head
        lw      t3, [t2]
        beq     t1, t3, net_recv_poll_hardware

        la      t4, net_rx_queue
        add     t4, t4, t1
        lbu     a0, 0[t4]

        addi    t1, t1, 1
        andi    t1, t1, NET_RX_QUEUE_MASK
        sw      t1, [t0]

        li      a1, 1
        ret

net_recv_poll_hardware:
        li      t0, UART_BASE
        lw      t1, UART_STATUS[t0]
        andi    t1, t1, UART_STATUS_RX_READY
        beqz    t1, net_recv_empty

        lw      a0, UART_RXDATA[t0]         ; fallback if IRQ delivery is missed
        li      a1, 1
        ret

net_recv_empty:
        li      a0, 0
        li      a1, 0
        ret


net_status:
        li      t0, UART_BASE
        lw      t1, UART_STATUS[t0]
        li      a0, 0

        la      t2, net_rx_tail
        lw      t3, [t2]
        la      t2, net_rx_head
        lw      t4, [t2]
        beq     t3, t4, net_status_no_rx
        ori     a0, a0, NET_STATUS_RX_AVAILABLE

net_status_no_rx:
        andi    t2, t1, UART_STATUS_TX_READY
        beqz    t2, net_status_no_tx_ready
        ori     a0, a0, NET_STATUS_TX_READY

net_status_no_tx_ready:
        andi    t2, t1, UART_STATUS_RX_READY
        beqz    t2, net_status_no_uart_rx_ready
        ori     a0, a0, NET_STATUS_UART_RX_READY

net_status_no_uart_rx_ready:
        andi    t2, t1, UART_STATUS_RX_PIN
        beqz    t2, net_status_no_uart_rx_pin
        ori     a0, a0, NET_STATUS_UART_RX_PIN

net_status_no_uart_rx_pin:
        la      t2, net_rx_overflow
        lw      t3, [t2]
        beqz    t3, net_status_no_overflow
        ori     a0, a0, NET_STATUS_RX_OVERFLOW

net_status_no_overflow:
        la      t2, net_uart_error_latch
        lw      t3, [t2]
        or      t3, t3, t1

        andi    t4, t3, UART_STATUS_RX_OVERRUN
        beqz    t4, net_status_no_uart_overrun
        ori     a0, a0, NET_STATUS_UART_OVERRUN

net_status_no_uart_overrun:
        andi    t4, t3, UART_STATUS_TX_WR_BUSY
        beqz    t4, net_status_done
        ori     a0, a0, NET_STATUS_UART_TX_BUSY

net_status_done:
        ret


net_clear_errors:
        la      t0, net_rx_overflow
        sw      zero, [t0]
        la      t0, net_uart_error_latch
        sw      zero, [t0]

        li      t0, UART_BASE
        li      t1, UART_CTRL_CLEAR_ERRORS
        sw      t1, UART_CONTROL[t0]

        ret


;# ----------------------------------------------------
;# Data
;# ----------------------------------------------------

net_rx_queue:
        defb 0,0,0,0
        defb 0,0,0,0
        defb 0,0,0,0
        defb 0,0,0,0

net_rx_head:
        defw 0

net_rx_tail:
        defw 0

net_rx_overflow:
        defw 0

net_uart_error_latch:
        defw 0
