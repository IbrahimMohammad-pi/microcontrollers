INCLUDE init.s

        la      sp, stack_base          ; initialise stack pointer



main_loop:
        nop 
        j main_loop

; -----------------------------------------------------
; Stack
; -----------------------------------------------------
stack_limit:
        defs    100
stack_base: