;#=====================================================
;# ex9.s
;#
;# Purpose:
;#   User program for Ex9. Keypad presses are printed locally and sent to the
;#   Arduino/network bridge. Bytes received from the bridge are printed locally.
;#
;# Exported labels:
;#   main_loop
;#   stack_limit
;#   stack_base
;#
;# Inputs/outputs:
;#   ECALL_READ_KEY returns a0 = 0 or an ASCII key.
;#   ECALL_NET_RECV_BYTE returns a1 = 1 when a0 contains a received byte.
;#
;# Clobbers/preserved registers:
;#   Clobbers a0, a1, and a7 in the user loop.
;#
;# Hardware timing notes:
;#   UART hardware is isolated behind kernel ECALLs and interrupts.
;#=====================================================

INCLUDE init.s


        la      sp, stack_base

        li     a7, ECALL_CLEAR_DISPLAY
        ecall

main_loop:
        li      a7, ECALL_READ_KEY
        ecall

        beqz    a0, check_network_rx
        addi    sp, sp, -4
        sw      a0, 0[sp]

        li      a7, ECALL_PRINT_CHAR
        ecall 

        lw      a0, 0[sp]
        addi    sp, sp, 4
        li      a7, ECALL_NET_SEND_BYTE
        ecall

check_network_rx:
        li      a7, ECALL_NET_RECV_BYTE
        ecall
        beqz    a1, no_network_byte

        li      a7, ECALL_PRINT_CHAR
        ecall

no_network_byte
        j main_loop

;# ----------------------------------------------------
;# Data
;# ----------------------------------------------------

stack_limit:
        defs    USER_STACK_BYTES
stack_base:
