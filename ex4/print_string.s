INCLUDE init.s 
INCLUDE mhandler.s 
INCLUDE print_char.s


ORG 0x0004_0000 
user_code:
        la      sp, stack_base        ;# initialise stack pointer

main:
        la      a0, string1           ;# a0 = &string1
        call    print_string

        la      a0, string2           ;# a0 = &string2
        call    print_string

halt:
        j       halt                  ;# stop here (idle forever)


;#-----------------------------------------------------
;# Subroutine: print_string
;# Input : a0 = address of NUL-terminated string
;# Calls : print_character
;# Notes : uses s2 to hold pointer so it survives calls
;#-----------------------------------------------------


print_string:
        addi    sp, sp, -12
        sw      ra, 8[sp]
        sw      s2, 4[sp]             ;# preserve callee-saved register
        sw      a7, 0[sp]

        mv      s2, a0                ;# s2 = pointer to current character
        j       ps_1

ps_loop:
        li      a7, 0
        ecall                           ;#actually printing the character
        addi    s2, s2, 1             ;# advance pointer
ps_1:
        lb      a0, 0[s2]             ;# load next character
        bnez    a0, ps_loop           ;# stop at '\0'
        
        lw      a7, 0[sp]
        lw      s2, 4[sp]
        lw      ra, 8[sp]
        addi    sp, sp, 12
        ret

;#-----------------------------------------------------
;# Stack + data
;#-----------------------------------------------------

stack_limit:
        defs    100
stack_base:

string1:
        defb    "Hello world\0"

string2:
        defb    "String 2\0"
