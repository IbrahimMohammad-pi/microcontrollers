;#-----------------------------------------------------
;# Traffic lights programme
;# Ibrahim Mohammad
;# Version 2.0
;# 19th February 2026
;#
;# This programme prints two strings to the lcd
;# using the on-board LCD.
;#
;#
;# Last modified: 19/02/2026
;#
;# Known bugs: None
;#
;#-----------------------------------------------------

LCD_Module  EQU 0x0001_0100

        li      s0, LCD_Module
        la      sp, stack_base


main:
        ; li     t0, 1
        ; sw     t0, [s0]
        la      a0, string1
        call    print_string
        la      a0, string2
        call    print_string

bad:
        add zero,zero,zero
        addi    sp, sp, -4
        sw      ra, 0[sp]



; a0 = address of string
print_string:
        mv      s2, a0
        addi    sp, sp, -4
        sw      ra, 0[sp]

character_loop:
        lb      a0, 0[s2]
        beqz    a0, end_print
        call    print_character
        addi    s2, s2, 1
        j       character_loop

end_print:
        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret


; a0 = character
print_character:
        addi    sp, sp, -8
        sw      a0, 0[sp]
        sw      ra, 4[sp]
step_two:
        li      t0, 0b1101          ;# 1) Read 'control' w/ data bus input {R/W=1, RS=0, E=1}
        sb      t0, 1[s0]           ;# store into control

        li      a0, 10
        call    delay

        lb      s1, 0[s0]           ;# 3) Read LCD status byte
        li      t0, 0b1001
        sb      t0, 1[s0]           ;# disable bus

        li      a0, 10
        call    delay

        andi    s1, s1, 0b1000_0000
        bnez    s1, step_two        ;# if bit7 != 0, loop back

next_part:
        li      t0, 0b010           ;# write mode, select data register
        sb      t0, 1[s0]           ;# store control signals

        lw      a0, 0[sp]
        sb      a0, 0[s0]           ;# output desired byte onto data bus

        li      s1, 0b1110          ;# backlight + enable
        sb      s1, 1[s0]

        li      a0, 10
        call    delay

        li      t0, 0b1010
        sb      t0, 1[s0]

        lw      ra, 4[sp]
        addi    sp, sp, 8
        ret


; a0 = cycles
delay:
        addi    a0, a0, -1
        bnez    a0, delay
        ret


stack_limit:
        defs    100
stack_base:

add zero,zero,zero
string1:
        defb    "Hello world\0"

string2:
        defb    "String 2\0"
