;#=====================================================
;# uart_basic_test.s
;#
;# Purpose:
;#   Small Ex9 user program for UART bring-up. This deliberately avoids the
;#   Simon packet protocol so that RX/TX can be tested one byte at a time.
;#
;# Demo flow:
;#   - LCD starts with "RX TEST *=?"
;#   - Press '*' on the FPGA keypad to send '?' to the Arduino.
;#   - The matching Arduino sketch replies with 'R'.
;#   - Any byte received from the Arduino is printed as "RX <byte>".
;#   - Press 'C' to clear kernel UART error flags and redraw the ready screen.
;#
;# Wiring expected by User_Peripheral.sv:
;#   FPGA TX port_out[24] -> Arduino D10
;#   Arduino D11          -> resistor divider -> FPGA RX port_in[23]
;#   FPGA GND             -> Arduino GND
;#=====================================================

INCLUDE init.s


;# ----------------------------------------------------
;# Test constants
;# ----------------------------------------------------

KEY_PING                EQU 0x2A      ; '*'
KEY_CLEAR               EQU 0x43      ; 'C'
ASCII_QUESTION          EQU 0x3F      ; '?'
REPLY_TIMEOUT_TICKS     EQU 400       ; 2 seconds at 5 ms/tick


;# ----------------------------------------------------
;# Entry point
;# ----------------------------------------------------

        la      sp, stack_base
        call    show_ready

main_loop:
        call    poll_rx_byte
        call    poll_keypad
        j       main_loop


;# ----------------------------------------------------
;# Polling front end
;# ----------------------------------------------------

poll_rx_byte:
        addi    sp, sp, -4
        sw      ra, 0[sp]

        li      a7, ECALL_NET_RECV_BYTE
        ecall
        beqz    a1, poll_rx_done

        call    show_rx_byte

poll_rx_done:
        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret


poll_keypad:
        addi    sp, sp, -4
        sw      ra, 0[sp]

        li      a7, ECALL_READ_KEY
        ecall
        beqz    a0, poll_keypad_done

        li      t0, KEY_CLEAR
        beq     a0, t0, poll_keypad_clear

        li      t0, KEY_PING
        beq     a0, t0, poll_keypad_ping

        ; Any other key is sent raw, which is handy for quick scope tests.
        call    send_test_byte
        j       poll_keypad_done

poll_keypad_ping:
        li      a0, ASCII_QUESTION
        call    send_test_byte
        call    wait_for_reply
        j       poll_keypad_done

poll_keypad_clear:
        li      a7, ECALL_NET_CLEAR_ERRORS
        ecall
        call    show_ready

poll_keypad_done:
        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret


;# ----------------------------------------------------
;# UART helpers
;# ----------------------------------------------------

send_test_byte:
        addi    sp, sp, -8
        sw      a0, 0[sp]
        sw      ra, 4[sp]

        li      a7, ECALL_NET_SEND_BYTE
        ecall

        lw      a0, 0[sp]
        call    show_tx_byte

        lw      ra, 4[sp]
        addi    sp, sp, 8
        ret


wait_for_reply:
        addi    sp, sp, -4
        sw      ra, 0[sp]

        la      a0, msg_wait_rx
        call    lcd_show_message

        li      a7, ECALL_GET_TICKS
        ecall
        addi    t0, a0, REPLY_TIMEOUT_TICKS

wait_for_reply_loop:
        li      a7, ECALL_NET_RECV_BYTE
        ecall
        bnez    a1, wait_for_reply_got_byte

        li      a7, ECALL_GET_TICKS
        ecall
        bltu    a0, t0, wait_for_reply_loop

        la      a0, msg_no_rx
        call    lcd_show_message
        j       wait_for_reply_done

wait_for_reply_got_byte:
        call    show_rx_byte

wait_for_reply_done:
        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret


;# ----------------------------------------------------
;# LCD helpers
;# ----------------------------------------------------

show_ready:
        addi    sp, sp, -4
        sw      ra, 0[sp]

        la      a0, msg_ready
        call    lcd_show_message

        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret


show_tx_byte:
        addi    sp, sp, -8
        sw      a0, 0[sp]
        sw      ra, 4[sp]

        la      a0, msg_tx
        call    lcd_show_message

        lw      a0, 0[sp]
        li      a7, ECALL_PRINT_CHAR
        ecall

        lw      ra, 4[sp]
        addi    sp, sp, 8
        ret


show_rx_byte:
        addi    sp, sp, -8
        sw      a0, 0[sp]
        sw      ra, 4[sp]

        la      a0, msg_rx
        call    lcd_show_message

        lw      a0, 0[sp]
        li      a7, ECALL_PRINT_CHAR
        ecall

        lw      ra, 4[sp]
        addi    sp, sp, 8
        ret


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


;# ----------------------------------------------------
;# Data
;# ----------------------------------------------------

msg_ready:
        defb 'R','X',' ','T','E','S','T',' ','*','=','?',0

msg_tx:
        defb 'T','X',' ',0

msg_rx:
        defb 'R','X',' ',0

msg_wait_rx:
        defb 'W','A','I','T',' ','R','X',0

msg_no_rx:
        defb 'N','O',' ','R','X',0

stack_align_pad:
        defb 0,0

stack_limit:
        defs    USER_STACK_BYTES
stack_base:
