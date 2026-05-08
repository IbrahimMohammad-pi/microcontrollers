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
;#-----------------------------------------------------

INCLUDE init.s

;# Masks, limits, and correction values for each packed-BCD digit.
;# When a digit reaches A, adding 6 carries it into the next BCD nibble.
BCD_MASK_0          EQU 0x0000000F
BCD_LIMIT_0         EQU 0x0000000A
BCD_FIX_0           EQU 0x00000006
BCD_MASK_1          EQU 0x000000F0
BCD_LIMIT_1         EQU 0x000000A0
BCD_FIX_1           EQU 0x00000060
BCD_MASK_2          EQU 0x00000F00
BCD_LIMIT_2         EQU 0x00000A00
BCD_FIX_2           EQU 0x00000600
BCD_MASK_3          EQU 0x0000F000
BCD_LIMIT_3         EQU 0x0000A000
BCD_FIX_3           EQU 0x00006000
BCD_MASK_4          EQU 0x000F0000
BCD_LIMIT_4         EQU 0x000A0000
BCD_FIX_4           EQU 0x00060000
BCD_MASK_5          EQU 0x00F00000
BCD_LIMIT_5         EQU 0x00A00000
BCD_FIX_5           EQU 0x00600000
BCD_MASK_6          EQU 0x0F000000
BCD_LIMIT_6         EQU 0x0A000000
BCD_FIX_6           EQU 0x06000000
BCD_MASK_7          EQU 0xF0000000
BCD_LIMIT_7         EQU 0xA0000000
BCD_FIX_7           EQU 0x60000000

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
; -----------------------------------------------------
pause_clock:
        li      s3, PAUSE_PAUSED
        j       main_loop


; -----------------------------------------------------
; reset_clock
; Reset count, flush pending tick, and display 0 immediately
; -----------------------------------------------------
reset_clock:
        li      s0, STOPWATCH_START

        li      a7, ECALL_READ_CLOCK_TERM ; flush timer sticky bit
        ecall                           ; ignore returned value

        call    lcd_clear_display
        mv      a0, s0
        call    print_hex_32            ; show 00000000 immediately

        j       main_loop

play_clock:
        li      s3, PAUSE_RUNNING
        j       main_loop

; -----------------------------------------------------
; lcd_clear_display
; Uses ecall 2
; -----------------------------------------------------
lcd_clear_display:
        li      a7, ECALL_CLEAR_DISPLAY
        ecall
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
; Input : a0 = one hex digit in low 4 bits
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
; Input : a0 = 8-digit packed BCD
; Output: a0 = a0 + 1 in packed BCD
; Wraps 99999999 -> 00000000
; Corrupts t0-t2 UNROLLED LOOP
; -----------------------------------------------------
bcd_increment:
        addi    a0, a0, 1

        andi    t0, a0, BCD_MASK_0
        li      t1, BCD_LIMIT_0
        bltu    t0, t1, bcdi_out
        addi    a0, a0, BCD_FIX_0

        andi    t0, a0, BCD_MASK_1
        li      t1, BCD_LIMIT_1
        bltu    t0, t1, bcdi_out
        addi    a0, a0, BCD_FIX_1

        li      t2, BCD_MASK_2
        and     t0, a0, t2
        li      t1, BCD_LIMIT_2
        bltu    t0, t1, bcdi_out
        li      t2, BCD_FIX_2
        add     a0, a0, t2

        li      t2, BCD_MASK_3
        and     t0, a0, t2
        li      t1, BCD_LIMIT_3
        bltu    t0, t1, bcdi_out
        li      t2, BCD_FIX_3
        add     a0, a0, t2

        li      t2, BCD_MASK_4
        and     t0, a0, t2
        li      t1, BCD_LIMIT_4
        bltu    t0, t1, bcdi_out
        li      t2, BCD_FIX_4
        add     a0, a0, t2

        li      t2, BCD_MASK_5
        and     t0, a0, t2
        li      t1, BCD_LIMIT_5
        bltu    t0, t1, bcdi_out
        li      t2, BCD_FIX_5
        add     a0, a0, t2

        li      t2, BCD_MASK_6
        and     t0, a0, t2
        li      t1, BCD_LIMIT_6
        bltu    t0, t1, bcdi_out
        li      t2, BCD_FIX_6
        add     a0, a0, t2

        li      t2, BCD_MASK_7
        and     t0, a0, t2
        li      t1, BCD_LIMIT_7
        bltu    t0, t1, bcdi_out
        li      t2, BCD_FIX_7
        add     a0, a0, t2

bcdi_out:
        ret

; -----------------------------------------------------
; Stack
; -----------------------------------------------------
stack_limit:
        defs    USER_STACK_SIZE
stack_base:
