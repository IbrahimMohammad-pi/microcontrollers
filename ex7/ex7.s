INCLUDE init.s

        la      sp, stack_base          ; initialise stack pointer



main_loop:
        li      a7, 4
        ecall

        beqz    a0, no_key_available
        li      a7, 0
        ecall 
        

no_key_available

        ; a0 now contains the ASCII key character
        ; for example '1', '2', '*', '#', '+'
        j main_loop

; -----------------------------------------------------
; Stack
; -----------------------------------------------------
stack_limit:
        defs    100
stack_base: