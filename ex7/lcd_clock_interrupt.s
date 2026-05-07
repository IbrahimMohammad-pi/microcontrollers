INCLUDE init.s

bcd_count   defw    0
paused      defw    0 
defw    

        la      sp, stack_base          ; initialise stack pointer

        li      s0, bcd_count                   ; s0 = stopwatch count in packed BCD source value
        la      s3, paused                   ; s3 = pause flag: 0 = running, nonzero = paused

        call    lcd_clear_display
        mv      a0, s0
        call    print_hex_32            ; initial display = 00000000

main_loop:
        li      a7, 3                   ; poll buttons
        ecall                           ; a0 = button state

        li      t0, 2
        beq     a0, t0, reset_clock

        li      t0, 1
        beq     a0, t0, pause_clock

        li      t0, 4
        beq     a0, t0, play_clock

        bnez    s3, main_loop           ; paused: keep polling buttons only

        li      a7, 1                   ; poll one-second timer sticky bit
        ecall
        beqz    a0, main_loop           ; no tick yet

        mv      a0, s0
        call    bcd_increment
        mv      s0, a0

        call    lcd_clear_display
        call    print_hex_32

        j       main_loop

; -----------------------------------------------------
; pause_clock
; Toggle pause flag
; -----------------------------------------------------
pause_clock:
        li      s3, 1
        j       main_loop


; -----------------------------------------------------
; reset_clock
; Reset count, flush pending tick, and display 0 immediately
; -----------------------------------------------------
reset_clock:
        li      s0, 0

        li      a7, 1                   ; flush timer sticky bit
        ecall                           ; ignore returned value

        call    lcd_clear_display
        mv      a0, s0
        call    print_hex_32            ; show 00000000 immediately

        j       main_loop

play_clock:
        li      s3, 0
        j       main_loop

; -----------------------------------------------------
; lcd_clear_display
; Uses ecall 2
; -----------------------------------------------------
lcd_clear_display:
        addi    sp, sp, -4
        sw      a0, 0[sp]

        li      a7, 2
        ecall

        lw      a0, 0[sp]
        addi    sp, sp, 4
        ret

; -----------------------------------------------------
; print_hex_32
; Input : a0 = 32-bit value
; Prints 8 hexadecimal digits
; Packed BCD prints like decimal digits
; -----------------------------------------------------
print_hex_32:
        addi    sp, sp, -12
        sw      ra, 8[sp]
        sw      s1, 4[sp]
        sw      s2, 0[sp]

        mv      s1, a0
        li      s2, 8

ph32_loop:
        srli    a0, s1, 28
        call    print_hex_digit
        slli    s1, s1, 4
        addi    s2, s2, -1
        bnez    s2, ph32_loop

        lw      s2, 0[sp]
        lw      s1, 4[sp]
        lw      ra, 8[sp]
        addi    sp, sp, 12
        ret

; -----------------------------------------------------
; print_hex_digit
; Input : a0 = one hex digit in low 4 bits
; -----------------------------------------------------
print_hex_digit:
        addi    sp, sp, -8
        sw      a7, 4[sp]
        sw      t0, 0[sp]

        andi    a0, a0, 0xF
        li      t0, 10
        bltu    a0, t0, phd_num

        addi    a0, a0, 'A' - 10
        j       phd_out

phd_num:
        addi    a0, a0, '0'

phd_out:
        li      a7, 0
        ecall

        lw      t0, 0[sp]
        lw      a7, 4[sp]
        addi    sp, sp, 8
        ret

; -----------------------------------------------------
; bcd_increment
; Input : a0 = 8-digit packed BCD
; Output: a0 = a0 + 1 in packed BCD
; Wraps 99999999 -> 00000000
; Corrupts t0-t2 UNROLLED LOOP
; -----------------------------------------------------
bcd_increment:
        addi    a0, a0, 1

        andi    t0, a0, 0xF
        li      t1, 10
        bltu    t0, t1, bcdi_out
        addi    a0, a0, 0x6

        andi    t0, a0, 0xF0
        li      t1, 0xA0
        bltu    t0, t1, bcdi_out
        addi    a0, a0, 0x60

        li      t2, 0xF00
        and     t0, a0, t2
        li      t1, 0xA00
        bltu    t0, t1, bcdi_out
        li      t2, 0x600
        add     a0, a0, t2

        li      t2, 0xF000
        and     t0, a0, t2
        li      t1, 0xA000
        bltu    t0, t1, bcdi_out
        li      t2, 0x6000
        add     a0, a0, t2

        li      t2, 0xF0000
        and     t0, a0, t2
        li      t1, 0xA0000
        bltu    t0, t1, bcdi_out
        li      t2, 0x60000
        add     a0, a0, t2

        li      t2, 0xF00000
        and     t0, a0, t2
        li      t1, 0xA00000
        bltu    t0, t1, bcdi_out
        li      t2, 0x600000
        add     a0, a0, t2

        li      t2, 0xF000000
        and     t0, a0, t2
        li      t1, 0xA000000
        bltu    t0, t1, bcdi_out
        li      t2, 0x6000000
        add     a0, a0, t2

        li      t2, 0xF0000000
        and     t0, a0, t2
        li      t1, 0xA0000000
        bltu    t0, t1, bcdi_out
        li      t2, 0x60000000
        add     a0, a0, t2

bcdi_out:
        ret

; -----------------------------------------------------
; Stack
; -----------------------------------------------------
stack_limit:
        defs    100
stack_base: