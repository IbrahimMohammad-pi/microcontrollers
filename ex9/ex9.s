;#=====================================================
;# ex9.s
;#
;# Purpose:
;#   User-level Simon Says game for Ex9. The kernel owns hardware mechanisms
;#   (timer/keypad interrupts, LCD byte writes, UART byte queues); this program
;#   owns the game architecture, packet protocol, state machine, and sequence
;#   checking.
;#
;# Demo model:
;#   FPGA keypad/LCD = Simon console
;#   Arduino         = tiny UART server that supplies random sequence steps
;#
;# Packet format:
;#   0xA5, type, payload, type XOR payload XOR 0x5A
;#=====================================================

INCLUDE init.s


;# ----------------------------------------------------
;# Game and packet constants
;# ----------------------------------------------------

MAX_LEVEL               EQU 3

KEY_START               EQU 0x2A      ; '*'
KEY_CANCEL              EQU 0x43      ; 'C'
ASCII_ZERO              EQU 0x30
ASCII_ONE               EQU 0x31
ASCII_FIVE              EQU 0x35

PACKET_SOF              EQU 0xA5
PACKET_XOR_KEY          EQU 0x5A

PKT_START               EQU 0x10
PKT_RAND_REQ            EQU 0x11
PKT_KEY_PRESS           EQU 0x12
PKT_WIN                 EQU 0x13
PKT_FAIL                EQU 0x14

PKT_STEP                EQU 0x20

DELAY_SHORT             EQU 30        ; 150 ms at 5 ms/tick
DELAY_KEY               EQU 100       ; 500 ms at 5 ms/tick
DELAY_MESSAGE           EQU 160       ; 800 ms at 5 ms/tick


;# ----------------------------------------------------
;# Entry point
;# ----------------------------------------------------

        la      sp, stack_base
        j       game_idle


;# ----------------------------------------------------
;# Top-level game states
;# ----------------------------------------------------

game_idle:
        call    reset_packet_parser
        la      a0, msg_start
        call    lcd_show_message

game_idle_loop:
        li      a7, ECALL_READ_KEY
        ecall

        li      t0, KEY_START
        beq     a0, t0, game_start
        j       game_idle_loop


game_start:
        call    reset_packet_parser
        call    drain_network_queue

        la      t0, simon_level
        sw      zero, [t0]
        la      t0, simon_index
        sw      zero, [t0]
        la      t0, simon_score
        sw      zero, [t0]

        li      a0, PKT_START
        li      a1, 0
        call    send_packet

        j       round_add_step


round_add_step:
        la      t0, simon_level
        lw      t1, [t0]
        addi    a0, t1, 1
        call    request_next_step

        la      t0, simon_level
        lw      t1, [t0]
        la      t2, simon_sequence
        add     t2, t2, t1
        sb      a0, 0[t2]

        addi    t1, t1, 1
        sw      t1, [t0]

        j       round_show_sequence


round_show_sequence:
        la      a0, msg_watch
        call    lcd_show_message
        li      a0, DELAY_MESSAGE
        call    delay_ticks

        la      t0, simon_index
        sw      zero, [t0]

round_show_loop:
        la      t0, simon_index
        lw      t1, [t0]
        la      t2, simon_level
        lw      t3, [t2]
        bgeu    t1, t3, round_read_input

        la      t2, simon_sequence
        add     t2, t2, t1
        lbu     a0, 0[t2]
        call    lcd_show_key

        li      a0, DELAY_KEY
        call    delay_ticks
        li      a7, ECALL_CLEAR_DISPLAY
        ecall
        li      a0, DELAY_SHORT
        call    delay_ticks

        la      t0, simon_index
        lw      t1, [t0]
        addi    t1, t1, 1
        sw      t1, [t0]
        j       round_show_loop


round_read_input:
        la      a0, msg_turn
        call    lcd_show_message

        la      t0, simon_index
        sw      zero, [t0]

round_input_loop:
        li      a7, ECALL_READ_KEY
        ecall
        beqz    a0, round_input_loop

        li      t0, KEY_CANCEL
        beq     a0, t0, game_idle
        li      t0, KEY_START
        beq     a0, t0, game_start

        la      t0, last_key
        sb      a0, 0[t0]
        call    report_key_press

        la      t0, last_key
        lbu     t1, 0[t0]

        la      t0, simon_index
        lw      t2, [t0]
        la      t3, simon_sequence
        add     t3, t3, t2
        lbu     t4, 0[t3]
        bne     t1, t4, game_fail

        addi    t2, t2, 1
        sw      t2, [t0]

        la      t3, simon_level
        lw      t4, [t3]
        bgeu    t2, t4, round_success
        j       round_input_loop


round_success:
        la      t0, simon_level
        lw      a1, [t0]
        la      a0, msg_ok_level
        call    lcd_show_score

        li      a0, DELAY_MESSAGE
        call    delay_ticks

        la      t0, simon_level
        lw      t1, [t0]
        li      t2, MAX_LEVEL
        bgeu    t1, t2, game_win
        j       round_add_step


game_win:
        li      a0, PKT_WIN
        li      a1, MAX_LEVEL
        call    report_result

        la      a0, msg_win_score
        li      a1, MAX_LEVEL
        call    lcd_show_score

        li      a0, DELAY_MESSAGE
        call    delay_ticks
        j       game_idle


game_fail:
        la      t0, simon_level
        lw      t1, [t0]
        beqz    t1, game_fail_score_ready
        addi    t1, t1, -1

game_fail_score_ready:
        la      t0, simon_score
        sw      t1, [t0]

        li      a0, PKT_FAIL
        addi    a1, t1, 0
        call    report_result

        la      a0, msg_fail_score
        la      t0, simon_score
        lw      a1, [t0]
        call    lcd_show_score

        li      a0, DELAY_MESSAGE
        call    delay_ticks
        j       game_idle


;# ----------------------------------------------------
;# LCD helpers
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


lcd_show_key:
        addi    sp, sp, -8
        sw      a0, 0[sp]
        sw      ra, 4[sp]

        la      a0, msg_key
        call    lcd_show_message

        lw      a0, 0[sp]
        li      a7, ECALL_PRINT_CHAR
        ecall

        lw      ra, 4[sp]
        addi    sp, sp, 8
        ret


lcd_show_score:
        addi    sp, sp, -12
        sw      a0, 0[sp]
        sw      a1, 4[sp]
        sw      ra, 8[sp]

        lw      a0, 0[sp]
        call    lcd_show_message

        lw      a0, 4[sp]
        call    lcd_print_digit

        lw      ra, 8[sp]
        addi    sp, sp, 12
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


lcd_print_digit:
        addi    a0, a0, ASCII_ZERO
        li      a7, ECALL_PRINT_CHAR
        ecall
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
;# UART packet helpers
;# ----------------------------------------------------

send_packet:
        addi    sp, sp, -12
        sw      a0, 0[sp]
        sw      a1, 4[sp]
        sw      ra, 8[sp]

        li      a0, PACKET_SOF
        li      a7, ECALL_NET_SEND_BYTE
        ecall

        lw      a0, 0[sp]
        li      a7, ECALL_NET_SEND_BYTE
        ecall

        lw      a0, 4[sp]
        li      a7, ECALL_NET_SEND_BYTE
        ecall

        lw      t0, 0[sp]
        lw      t1, 4[sp]
        xor     a0, t0, t1
        xori    a0, a0, PACKET_XOR_KEY
        li      a7, ECALL_NET_SEND_BYTE
        ecall

        lw      ra, 8[sp]
        addi    sp, sp, 12
        ret


recv_packet_poll:
        li      a7, ECALL_NET_RECV_BYTE
        ecall
        bnez    a1, recv_packet_have_byte

        li      a0, 0
        ret

recv_packet_have_byte:
        addi    t0, a0, 0
        la      t1, packet_rx_state
        lw      t2, [t1]

        beqz    t2, recv_packet_wait_sof

        li      t3, 1
        beq     t2, t3, recv_packet_type

        li      t3, 2
        beq     t2, t3, recv_packet_payload

        j       recv_packet_checksum

recv_packet_wait_sof:
        li      t3, PACKET_SOF
        bne     t0, t3, recv_packet_not_ready

        li      t2, 1
        sw      t2, [t1]
        j       recv_packet_not_ready

recv_packet_type:
        la      t3, packet_rx_type
        sb      t0, 0[t3]
        li      t2, 2
        sw      t2, [t1]
        j       recv_packet_not_ready

recv_packet_payload:
        la      t3, packet_rx_payload
        sb      t0, 0[t3]
        li      t2, 3
        sw      t2, [t1]
        j       recv_packet_not_ready

recv_packet_checksum:
        la      t3, packet_rx_type
        lbu     t4, 0[t3]
        la      t3, packet_rx_payload
        lbu     t5, 0[t3]

        xor     t6, t4, t5
        xori    t6, t6, PACKET_XOR_KEY
        bne     t0, t6, recv_packet_bad_checksum

        sw      zero, [t1]
        li      a0, 1
        addi    a1, t4, 0
        addi    a2, t5, 0
        ret

recv_packet_bad_checksum:
        sw      zero, [t1]
        la      t3, packet_error_count
        lw      t4, [t3]
        addi    t4, t4, 1
        sw      t4, [t3]

recv_packet_not_ready:
        li      a0, 0
        ret


request_next_step:
        addi    sp, sp, -8
        sw      a0, 0[sp]
        sw      ra, 4[sp]

        li      a0, PKT_RAND_REQ
        lw      a1, 0[sp]
        call    send_packet

request_next_step_loop:
        call    recv_packet_poll
        beqz    a0, request_next_step_loop

        li      t0, PKT_STEP
        bne     a1, t0, request_next_step_loop

        addi    a0, a2, 0
        call    is_game_key
        beqz    a1, request_next_step_loop

        lw      ra, 4[sp]
        addi    sp, sp, 8
        ret


report_key_press:
        addi    sp, sp, -8
        sw      a0, 0[sp]
        sw      ra, 4[sp]

        li      a0, PKT_KEY_PRESS
        lw      a1, 0[sp]
        call    send_packet

        lw      ra, 4[sp]
        addi    sp, sp, 8
        ret


report_result:
        addi    sp, sp, -12
        sw      a0, 0[sp]
        sw      a1, 4[sp]
        sw      ra, 8[sp]

        lw      a0, 0[sp]
        lw      a1, 4[sp]
        call    send_packet

        lw      ra, 8[sp]
        addi    sp, sp, 12
        ret


drain_network_queue:
        li      a7, ECALL_NET_RECV_BYTE
        ecall
        bnez    a1, drain_network_queue
        ret


reset_packet_parser:
        la      t0, packet_rx_state
        sw      zero, [t0]
        la      t0, packet_error_count
        sw      zero, [t0]
        ret


is_game_key:
        li      t0, ASCII_ONE
        bltu    a0, t0, is_game_key_no

        li      t0, ASCII_FIVE
        bgeu    a0, t0, is_game_key_no

        li      a1, 1
        ret

is_game_key_no:
        li      a1, 0
        ret


;# ----------------------------------------------------
;# Data
;# ----------------------------------------------------

simon_level:
        defw 0

simon_index:
        defw 0

simon_score:
        defw 0

packet_rx_state:
        defw 0

packet_error_count:
        defw 0

simon_sequence:
        defb 0,0,0,0

packet_rx_type:
        defb 0

packet_rx_payload:
        defb 0

last_key:
        defb 0

data_pad:
        defb 0


msg_start:
        defb 'S','I','M','O','N',' ',' ','*','=','S','T','A','R','T',0

msg_watch:
        defb 'W','A','T','C','H',0

msg_key:
        defb 'K','E','Y',' ',0

msg_turn:
        defb 'Y','O','U','R',' ','T','U','R','N',0

msg_ok_level:
        defb 'O','K',' ','L','E','V','E','L',' ',0

msg_win_score:
        defb 'W','I','N',' ','S','C','O','R','E',' ',0

msg_fail_score:
        defb 'F','A','I','L',' ','S','C','O','R','E',' ',0


stack_align_pad:
        defb 0,0,0


stack_limit:
        defs    USER_STACK_BYTES
stack_base:
