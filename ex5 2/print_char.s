;#-----------------------------------------------------
;# File: print_char.s
;#
;# Purpose:
;#   ECALL service for writing one character to the HD44780 LCD.
;#   The service waits until the LCD is idle, then writes the byte in a0.
;#
;# Notes:
;#   This service keeps the data-write path inline rather than sharing a
;#   slower generic LCD helper; printing eight digits is the display hot path.
;#-----------------------------------------------------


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
;#   Preserves: ra
;#-----------------------------------------------------
print_character:
        addi    sp, sp, -8
        sw      a0, 0[sp]             ;# save character (a0 will be used for delay)
        sw      ra, 4[sp]             ;# save return address (we call delay)

        li      t2, LCD_BASE          ;# t2 = base address for LCD MMIO

pc_wait_idle:
        li      t0, CTRL_READ_E0        ;# (1) Set read-control and enable bus (E=0)
        sb      t0, LCD_CTRL_PORT[t2]

        li      t0, CTRL_READ_E1        ;# (2) Set read-control and enable bus (E=1)
        sb      t0, LCD_CTRL_PORT[t2]

        li      a0, LCD_PULSE_DELAY     ;# (2a) stretch pulse
        call    delay

        lb      t1, LCD_DATA_PORT[t2]   ;# (3) read status byte

        li      t0, CTRL_READ_E0        ;# (4) disable bus (E=0), still read-control
        sb      t0, LCD_CTRL_PORT[t2]

        li      a0, LCD_PULSE_DELAY     ;# (5) separate pulses
        call    delay

        andi    t1, t1, LCD_BUSY_MASK   ;# (6) if busy (bit7=1) loop again
        bnez    t1, pc_wait_idle

        li      t0, CTRL_WRITE_DATA_E0  ;# (7) write-data mode, bus inactive (E=0)
        sb      t0, LCD_CTRL_PORT[t2]

        lw      t1, 0[sp]               ;# (8) output character byte
        sb      t1, LCD_DATA_PORT[t2]

        li      t0, CTRL_WRITE_DATA_E1  ;# (9) enable bus (E=1) to latch data
        sb      t0, LCD_CTRL_PORT[t2]

        li      a0, LCD_PULSE_DELAY     ;# (9a) stretch pulse
        call    delay

        li      t0, CTRL_WRITE_DATA_E0  ;# (10) disable bus (E=0)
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
;#   Input   : a0 = iteration count
;#   Output  : none
;#   Calls   : none
;#   Clobbers: a0
;#-----------------------------------------------------

delay:
        addi    a0, a0, -1
        bnez    a0, delay
        ret
