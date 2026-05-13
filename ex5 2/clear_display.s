;#-----------------------------------------------------
;# File: clear_display.s
;#
;# Purpose:
;#   ECALL service for clearing the HD44780 LCD.
;#   Sends the LCD clear-display command after busy-flag polling.
;#
;# Notes:
;#   - Assumes the LCD peripheral has already been initialised.
;#   - Backlight control bits are kept enabled in the control constants.
;#   - Command-write code is separate from print_char.s so the character
;#     hot path stays simple and direct.
;#-----------------------------------------------------



;#-----------------------------------------------------
;# Subroutine: clear_display
;#
;# Purpose:
;#   Send the HD44780 clear-display command.
;#
;# ABI:
;#   Input   : none
;#   Output  : none
;#   Calls   : write_command
;#   Clobbers: a0, t0, t1, t2
;#   Preserves: ra
;#-----------------------------------------------------
clear_display:
        addi    sp, sp, -4
        sw      ra, 0[sp]

        li      a0, LCD_CLEAR
        call    write_command

        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret


;#-----------------------------------------------------
;# Subroutine: write_command
;#
;# Purpose:
;#   Write one command byte to LCD:
;#     - poll busy flag
;#     - write command byte with enable pulse
;#
;# ABI:
;#   Input   : a0 = command byte
;#   Output  : none
;#   Calls   : lcd_delay_1
;#   Clobbers: a0, t0, t1, t2
;#   Preserves: ra
;#-----------------------------------------------------
write_command:
        addi    sp, sp, -8
        sw      a0, 0[sp]
        sw      ra, 4[sp]

        li      t2, LCD_BASE

wc_wait_idle:
        li      t0, CTRL_READ_E0
        sb      t0, LCD_CTRL_PORT[t2]

        li      t0, CTRL_READ_E1
        sb      t0, LCD_CTRL_PORT[t2]

        li      a0, LCD_PULSE_DELAY
        call    lcd_delay_1

        lb      t1, LCD_DATA_PORT[t2]

        li      t0, CTRL_READ_E0
        sb      t0, LCD_CTRL_PORT[t2]

        li      a0, LCD_PULSE_DELAY
        call    lcd_delay_1

        li      t0, LCD_BUSY_MASK
        and     t1, t1, t0
        bnez    t1, wc_wait_idle

        li      t0, CTRL_WRITE_CMD_E0
        sb      t0, LCD_CTRL_PORT[t2]

        lw      t1, 0[sp]
        sb      t1, LCD_DATA_PORT[t2]

        li      t0, CTRL_WRITE_CMD_E1
        sb      t0, LCD_CTRL_PORT[t2]

        li      a0, LCD_PULSE_DELAY
        call    lcd_delay_1

        li      t0, CTRL_WRITE_CMD_E0
        sb      t0, LCD_CTRL_PORT[t2]

        lw      ra, 4[sp]
        addi    sp, sp, 8
        ret


;#-----------------------------------------------------
;# Subroutine: lcd_delay_1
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
lcd_delay_1:
        addi    a0, a0, -1
        bnez    a0, lcd_delay_1
        ret
