;#=====================================================
;# uart_rx_pin_probe.s
;#
;# Purpose:
;#   Pin-level bring-up test for the FPGA UART RX connection. This does not
;#   depend on UART framing or interrupts; it only asks whether the FPGA can see
;#   the voltage level on User_Peripheral.sv port_in[23].
;#
;# Expected Arduino partner:
;#   ex9/arduino/fpga_rx_pin_probe/fpga_rx_pin_probe.ino
;#
;# Expected LCD behaviour:
;#   The display alternates between PIN HIGH and PIN LOW once per second.
;#=====================================================

INCLUDE init.s


PROBE_DELAY_TICKS       EQU 100       ; 500 ms at 5 ms/tick
LAST_STATE_UNKNOWN      EQU 2


        la      sp, stack_base

        li      t0, LAST_STATE_UNKNOWN
        la      t1, last_pin_state
        sw      t0, [t1]

probe_loop:
        li      a7, ECALL_NET_STATUS
        ecall

        andi    t0, a0, NET_STATUS_UART_RX_PIN
        beqz    t0, probe_pin_low

probe_pin_high:
        la      t1, last_pin_state
        lw      t2, [t1]
        li      t3, 1
        beq     t2, t3, probe_delay

        sw      t3, [t1]
        la      a0, msg_pin_high
        call    lcd_show_message
        j       probe_delay

probe_pin_low:
        la      t1, last_pin_state
        lw      t2, [t1]
        beqz    t2, probe_delay

        sw      zero, [t1]
        la      a0, msg_pin_low
        call    lcd_show_message

probe_delay:
        li      a0, PROBE_DELAY_TICKS
        call    delay_ticks
        j       probe_loop


;# ----------------------------------------------------
;# LCD/tick helpers
;# ----------------------------------------------------

lcd_show_message:
        addi    sp, sp, -8
        sw      a0, 0[sp]
        sw      ra, 4[sp]

        li      a7, ECALL_CLEAR_DISPLAY
        ecall

        lw      a0, 0[sp]
        call    lcd_print_z

        lw      ra, 4[sp]
        addi    sp, sp, 8
        ret


lcd_print_z:
        addi    sp, sp, -4
        sw      ra, 0[sp]
        addi    t0, a0, 0

lcd_print_z_loop:
        lbu     a0, 0[t0]
        beqz    a0, lcd_print_z_done

        li      a7, ECALL_PRINT_CHAR
        ecall

        addi    t0, t0, 1
        j       lcd_print_z_loop

lcd_print_z_done:
        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret


delay_ticks:
        addi    sp, sp, -8
        sw      a0, 0[sp]
        sw      ra, 4[sp]

        li      a7, ECALL_GET_TICKS
        ecall

        lw      t0, 0[sp]
        add     t0, t0, a0

delay_ticks_loop:
        li      a7, ECALL_GET_TICKS
        ecall
        bltu    a0, t0, delay_ticks_loop

        lw      ra, 4[sp]
        addi    sp, sp, 8
        ret


;# ----------------------------------------------------
;# Data
;# ----------------------------------------------------

last_pin_state:
        defw LAST_STATE_UNKNOWN

msg_pin_high:
        defb 'P','I','N',' ','H','I','G','H',0

msg_pin_low:
        defb 'P','I','N',' ','L','O','W',' ',0

stack_align_pad:
        defb 0,0

stack_limit:
        defs    USER_STACK_BYTES
stack_base:
