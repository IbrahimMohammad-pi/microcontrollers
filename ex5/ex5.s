;#-----------------------------------------------------
;# File: ex5.s
;#
;# Purpose:
;#   User-mode stopwatch program for Exercise 5.
;#   Polls buttons, polls the one-second clock flag, and displays
;#   an 8-digit packed-BCD count on the LCD.
;#
;# Notes:
;#   - The main loop favours the common no-button path.
;#   - BCD increment is deliberately unrolled for a short common path.
;#   - s0 holds the packed-BCD count across loop iterations.
;#   - s3 holds the pause state across loop iterations.
;#-----------------------------------------------------

INCLUDE init.s

        la      sp, stack_base          ; initialise stack pointer

        li      s0, STOPWATCH_START     ; s0 = stopwatch count in packed BCD
        li      s3, PAUSE_RUNNING       ; s3 = pause flag

        call    lcd_clear_display
        mv      a0, s0
        call    print_hex_32            ; initial display = 00000000

main_loop:
        li      a7, ECALL_READ_BUTTON
        ecall                           ; a0 = button state
        beqz    a0, no_button

        li      t0, BUTTON_RESET
        beq     a0, t0, reset_clock

        li      t0, BUTTON_PAUSE
        beq     a0, t0, pause_clock

        li      t0, BUTTON_PLAY
        beq     a0, t0, play_clock

no_button:
        bnez    s3, main_loop           ; paused: keep polling buttons only

        li      a7, ECALL_READ_CLOCK_TERM
        ecall
        beqz    a0, main_loop           ; no tick yet

        mv      a0, s0
        call    bcd_increment
        mv      s0, a0

        call    lcd_clear_display
        mv      a0, s0
        call    print_hex_32

        j       main_loop

; -----------------------------------------------------
; pause_clock
; Set pause flag
; Internal branch target from main_loop.
; -----------------------------------------------------
pause_clock:
        li      s3, PAUSE_PAUSED
        j       main_loop


; -----------------------------------------------------
; reset_clock
; Reset count, flush pending tick, and display 0 immediately
; Internal branch target from main_loop.
; -----------------------------------------------------
reset_clock:
        li      s0, STOPWATCH_START

        li      a7, ECALL_READ_CLOCK_TERM ; flush timer sticky bit
        ecall                           ; ignore returned value

        call    lcd_clear_display
        mv      a0, s0
        call    print_hex_32            ; show 00000000 immediately

        j       main_loop

; -----------------------------------------------------
; play_clock
; Clear pause flag
; Internal branch target from main_loop.
; -----------------------------------------------------
play_clock:
        li      s3, PAUSE_RUNNING
        j       main_loop

; -----------------------------------------------------
; lcd_clear_display
; Thin user-mode wrapper around ECALL_CLEAR_DISPLAY.
;
; ABI:
;   Input   : none
;   Output  : none
;   Calls   : ECALL_CLEAR_DISPLAY
;   Clobbers: a0, a7, t0, t1, t2
; -----------------------------------------------------
lcd_clear_display:
        li      a7, ECALL_CLEAR_DISPLAY
        ecall
        ret

; -----------------------------------------------------
; print_hex_32
;
; Purpose:
;   Print a 32-bit value as eight hexadecimal digits.
;   Packed BCD therefore appears as decimal digits on the LCD.
;
; ABI:
;   Input   : a0 = 32-bit value
;   Output  : none
;   Calls   : print_hex_digit
;   Clobbers: a0, a7, t0, t1, t2
;   Preserves: s1, s2, ra
; -----------------------------------------------------
print_hex_32:
        addi    sp, sp, -12
        sw      ra, 8[sp]
        sw      s1, 4[sp]
        sw      s2, 0[sp]

        mv      s1, a0
        li      s2, DISPLAY_DIGITS

ph32_loop:
        srli    a0, s1, HEX_TOP_SHIFT
        slli    s1, s1, NIBBLE_SHIFT
        addi    s2, s2, -1
        call    print_hex_digit
        bnez    s2, ph32_loop

        lw      s2, 0[sp]
        lw      s1, 4[sp]
        lw      ra, 8[sp]
        addi    sp, sp, 12
        ret

; -----------------------------------------------------
; print_hex_digit
;
; Purpose:
;   Convert one low-nibble value to ASCII and print it.
;
; ABI:
;   Input   : a0 = one hex digit in low 4 bits
;   Output  : none
;   Calls   : ECALL_PRINT_CHAR
;   Clobbers: a0, a7, t0, t1, t2
; -----------------------------------------------------
print_hex_digit:
        andi    a0, a0, NIBBLE_MASK
        li      t0, HEX_DIGIT_LIMIT
        bltu    a0, t0, phd_num

        addi    a0, a0, 'A' - HEX_DIGIT_LIMIT
        j       phd_out

phd_num:
        addi    a0, a0, '0'

phd_out:
        li      a7, ECALL_PRINT_CHAR
        ecall
        ret

; -----------------------------------------------------
; bcd_increment
;
; Purpose:
;   Increment an 8-digit packed-BCD value.
;   Wraps 99999999 -> 00000000.
;
; ABI:
;   Input   : a0 = 8-digit packed BCD
;   Output  : a0 = a0 + 1 in packed BCD
;   Calls   : none
;   Clobbers: t0, t1, t2
;
; Notes:
;   Unrolled for the short common path. Per nibble, test F...,
;   compare with A..., and add 6... only when carry propagation is needed.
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
        defs    USER_STACK_SIZE
stack_base:
