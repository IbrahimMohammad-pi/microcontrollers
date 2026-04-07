INCLUDE init.s

        la      sp, stack_base          ; initialise stack pointer

        li      s0, 0                   ; s0 = stopwatch count in packed BCD source value
        li      s3, 0                   ; s3 = pause flag: 0 = running, nonzero = paused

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

        addi    s0, s0, 1               ; increment binary count
        mv      a0, s0
        call    bcd_convert             ; convert to packed BCD in a0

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

;-------------------------------------------------------------------------------
; Convert unsigned binary value in A0 into packed BCD, returned in A0
; Corrupts T0-T4
;-------------------------------------------------------------------------------
bcd_convert:
        la      t0, dec_table
        mv      t1, zero
        li      t3, 1
        j       bcd_loop_in

bcd_loop:
        divu    t4, a0, t2
        remu    a0, a0, t2
        add     t1, t1, t4
        slli    t1, t1, 4
        addi    t0, t0, 4

bcd_loop_in:
        lw      t2, [t0]
        bne     t2, t3, bcd_loop

bcd_out:
        add     a0, t1, a0
        ret

dec_table:
        defw    1000000000, 100000000, 10000000, 1000000
        defw    100000, 10000, 1000, 100, 10, 1

; -----------------------------------------------------
; Stack
; -----------------------------------------------------
stack_limit:
        defs    100
stack_base: