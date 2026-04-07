INCLUDE init.s

        la      sp, stack_base          ; initialise stack pointer

        li      s0, 0                   ; s0 = stopwatch count in packed BCD

        call    lcd_clear_display
        mv      a0, s0
        call    print_hex_32            ; initial display = 00000000

main_loop:
        li      a7, 1                   ; poll one-second timer sticky bit
        ecall
        beqz    a0, main_loop           ; no tick yet
        addi    s0, s0, 1
        mv      a0, s0

        call    bcd_convert               ; increment packed BCD count
        call    lcd_clear_display
        call    print_hex_32            ; print BCD as 8 decimal digits

        j       main_loop


; -----------------------------------------------------
; lcd_clear_display
; Uses ecall 2
; -----------------------------------------------------
lcd_clear_display:
        addi    sp, sp, -4
        sw      a7, 0[sp]

        li      a7, 2
        ecall

        lw      a7, 0[sp]
        addi    sp, sp, 4
        ret


; -----------------------------------------------------
; print_hex_32
; Input : a0 = 32-bit value
; Prints 8 hexadecimal digits
;
; Here we store the stopwatch count in packed BCD, so
; printing it as hex gives a decimal display.
; Example:
;   decimal 1234 stored as 0x00001234
;   print_hex_32 outputs 00001234
; -----------------------------------------------------
print_hex_32:
        addi    sp, sp, -12
        sw      ra, 8[sp]
        sw      s1, 4[sp]
        sw      s2, 0[sp]

        mv      s1, a0                  ; working copy
        li      s2, 8                   ; 8 digits

ph32_loop:
        srli    a0, s1, 28              ; top nibble into low 4 bits
        call    print_hex_digit
        slli    s1, s1, 4               ; bring next nibble to top
        addi    s2, s2, -1
        bnez    s2, ph32_loop

        lw      s2, 0[sp]
        lw      s1, 4[sp]
        lw      ra, 8[sp]
        addi    sp, sp, 12
        ret


; -----------------------------------------------------
; print_hex_digit
; Input : a0 = value whose low 4 bits are one hex digit
; Prints one character using ecall 0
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
; Convert unsigned binary value in A0 into BCD representation, returned in A0
; Any overflowing digits are generated, but not retained or returned in this
; version.
; Corrupts registers T0-T4, inclusive.
; Does not require a stack
bcd_convert:
        la t0, dec_table ; Point at conversion table
        mv t1, zero ; Zero accumulator
        li t3, 1 ; Termination value
        j bcd_loop_in ; Enter loop
bcd_loop:
        divu t4, a0, t2 ; T4 is next decimal digit
        remu a0, a0, t2 ; A0 is the remainder
        add t1, t1, t4 ; Accumulate result
        slli t1, t1, 4 ; Shift accumulator
        addi t0, t0, 4 ; Step pointer
bcd_loop_in:
        lw t2, [t0] ; Get next divisor
        bne t2, t3, bcd_loop ; Termination condition?
bcd_out: 
        add a0, t1, a0 ; Accumulate result to output
        ret
dec_table:      defw 1000000000, 100000000, 10000000, 1000000
                defw 100000, 10000, 1000, 100, 10, 1
;-------------------------------------------------------------------------------


; -----------------------------------------------------
; Stack
; -----------------------------------------------------
stack_limit:
        defs    100
stack_base: