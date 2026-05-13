;#=====================================================
;# ex7.s
;#
;# Purpose:
;#   User program for Ex7. Poll the queued keypad ECALL and print each
;#   returned character through the LCD ECALL.
;#
;# Exported labels:
;#   main_loop
;#   stack_limit
;#   stack_base
;#
;# Inputs/outputs:
;#   none. ECALL_READ_KEY returns a0 = 0 or an ASCII key; ECALL_PRINT_CHAR
;#   consumes a0.
;#
;# Clobbers/preserved registers:
;#   Clobbers a0 and a7 in the user loop. No long-lived user registers.
;#
;# Hardware timing notes:
;#   Hardware work is isolated behind ECALL services and timer interrupts.
;#=====================================================

INCLUDE init.s


        la      sp, stack_base



main_loop:
        li      a7, ECALL_READ_KEY
        ecall

        beqz    a0, no_key_available
        li      a7, ECALL_PRINT_CHAR
        ecall 


no_key_available
        j main_loop

;# ----------------------------------------------------
;# Data
;# ----------------------------------------------------

stack_limit:
        defs    USER_STACK_BYTES
stack_base:
