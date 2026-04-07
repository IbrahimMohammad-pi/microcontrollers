;#-----------------------------------------------------
;# LCD string-print demo (Exercise 2)
;# Ibrahim Mohammad
;# Version 2.0
;# 19th February 2026
;#
;# Prints multiple NUL-terminated strings to the on-board LCD.
;# Uses two subroutines:
;#   - print_character(a0 = char)
;#   - print_string(a0 = &NUL_terminated_string)
;#
;# ABI:
;#   - a0 used for argument passing
;#   - ra saved/restored by any routine that calls another routine
;#   - t* registers may be clobbered by subroutines
;#-----------------------------------------------------


;#-----------------------------------------------------
;# LCD constants 
;#-----------------------------------------------------

LCD_BASE            EQU 0x0001_0100   ;# base address
LCD_DATA_PORT       EQU 0             ;# offset 0: data/status register
LCD_CTRL_PORT       EQU 1             ;# offset 1: control register

LCD_BUSY_MASK       EQU 0x80          ;# status bit7 = busy flag
LCD_PULSE_DELAY     EQU 10            ;# delay loop count (pulse stretch)

;# Control bytes (Backlight ALWAYS ON)
;# bits: [BL][E][RS][RW]
CTRL_READ_E1        EQU 0x0D          ;# 1101 = BL=1, E=1, RS=0, RW=1
CTRL_READ_E0        EQU 0x09          ;# 1001 = BL=1, E=0, RS=0, RW=1
CTRL_WRITE_DATA_E0  EQU 0x0A          ;# 1010 = BL=1, E=0, RS=1, RW=0
CTRL_WRITE_DATA_E1  EQU 0x0E          ;# 1110 = BL=1, E=1, RS=1, RW=0


;#-----------------------------------------------------
;# Program entry
;#-----------------------------------------------------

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
        addi    sp, sp, -8
        sw      ra, 4[sp]
        sw      s2, 0[sp]             ;# preserve callee-saved register

        mv      s2, a0                ;# s2 = pointer to current character

ps_loop:
        lb      a0, 0[s2]             ;# load next character
        beqz    a0, ps_done           ;# stop at '\0'
        call    print_character
        addi    s2, s2, 1             ;# advance pointer
        j       ps_loop

ps_done:
        lw      s2, 0[sp]
        lw      ra, 4[sp]
        addi    sp, sp, 8
        ret



;#-----------------------------------------------------
;# Subroutine: print_character
;#
;# Purpose:
;#   Print one character to LCD:
;#     - poll busy flag (bit7 of status)
;#     - then write data byte using enable pulse
;#
;# ABI:
;#   Input   : a0 = character byte
;#   Output  : none
;#   Calls   : delay
;#   Clobbers: a0, t0, t1, t2
;#-----------------------------------------------------

print_character:
        addi    sp, sp, -8
        sw      a0, 0[sp]             ;# save character (a0 will be used for delay)
        sw      ra, 4[sp]             ;# save return address (we call delay)

        li      t2, LCD_BASE          ;# t2 = base address for LCD MMIO

pc_wait_idle:
        ;# (1)+(2) Set read-control and enable bus (E=1)
        li      t0, CTRL_READ_E1
        sb      t0, LCD_CTRL_PORT[t2]

        ;# (2a) stretch pulse
        li      a0, LCD_PULSE_DELAY
        call    delay

        ;# (3) read status byte
        lb      t1, LCD_DATA_PORT[t2]

        ;# (4) disable bus (E=0), still read-control
        li      t0, CTRL_READ_E0
        sb      t0, LCD_CTRL_PORT[t2]

        ;# (5) separate pulses
        li      a0, LCD_PULSE_DELAY
        call    delay

        ;# (6) if busy (bit7=1) loop again
        andi    t1, t1, LCD_BUSY_MASK
        bnez    t1, pc_wait_idle


        ;# (7) write-data mode, bus inactive (E=0)
        li      t0, CTRL_WRITE_DATA_E0
        sb      t0, LCD_CTRL_PORT[t2]

        ;# (8) output character byte
        lw      t1, 0[sp]
        sb      t1, LCD_DATA_PORT[t2]

        ;# (9) enable bus (E=1) to latch data
        li      t0, CTRL_WRITE_DATA_E1
        sb      t0, LCD_CTRL_PORT[t2]

        ;# (9a) stretch pulse
        li      a0, LCD_PULSE_DELAY
        call    delay

        ;# (10) disable bus (E=0)
        li      t0, CTRL_WRITE_DATA_E0
        sb      t0, LCD_CTRL_PORT[t2]

        lw      ra, 4[sp]
        addi    sp, sp, 8
        ret


;#-----------------------------------------------------
;# Subroutine: delay
;#
;# Purpose:
;#   Busy-wait loop for timing.
;#
;# ABI:
;#   Input : a0 = iteration count
;#   Output: none
;#   Clobbers: a0
;#-----------------------------------------------------

delay:
        addi    a0, a0, -1
        bnez    a0, delay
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
