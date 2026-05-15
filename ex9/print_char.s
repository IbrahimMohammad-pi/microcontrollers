;#=====================================================
;# print_char.s
;#
;# Purpose:
;#   Shared HD44780 LCD backend plus ECALL_PRINT_CHAR entry point.
;#
;# Exported labels:
;#   ecall_0
;#   print_character
;#   write_data
;#   write_command
;#   delay
;#
;# Inputs/outputs:
;#   print_character/write_data: a0 = character byte, no output.
;#   write_command: a0 = command byte, no output.
;#
;# Clobbers/preserved registers:
;#   Clobbers a0 and t0-t2. Preserves ra across private helper calls.
;#
;# Hardware timing notes:
;#   The LCD busy flag is sampled with RS=0/RW=1. The enable line is held
;#   high for LCD_PULSE_DELAY iterations before data/status is trusted.
;#=====================================================


;# ----------------------------------------------------
;# Exported routines
;# ----------------------------------------------------

ecall_0:
print_character:
write_data:
        li      t0, CTRL_WRITE_DATA_E0
        li      t1, CTRL_WRITE_DATA_E1
        j       lcd_write_byte


write_command:
        li      t0, CTRL_WRITE_CMD_E0
        li      t1, CTRL_WRITE_CMD_E1
        j       lcd_write_byte


;# ----------------------------------------------------
;# Private helpers
;# ----------------------------------------------------

lcd_write_byte:
        addi    sp, sp, -16
        sw      a0, 0[sp]
        sw      t0, 4[sp]
        sw      t1, 8[sp]
        sw      ra, 12[sp]

        call    lcd_wait_idle

        li      t2, LCD_BASE
        lw      t0, 4[sp]
        sb      t0, LCD_CTRL_PORT[t2]

        lw      t1, 0[sp]
        sb      t1, LCD_DATA_PORT[t2]

        lw      t0, 8[sp]
        sb      t0, LCD_CTRL_PORT[t2]

        li      a0, LCD_PULSE_DELAY
        call    lcd_delay

        lw      t0, 4[sp]
        sb      t0, LCD_CTRL_PORT[t2]

        lw      ra, 12[sp]
        addi    sp, sp, 16
        ret


lcd_wait_idle:
        addi    sp, sp, -4
        sw      ra, 0[sp]

        li      t2, LCD_BASE

lcd_wait_loop:
        li      t0, CTRL_READ_E0
        sb      t0, LCD_CTRL_PORT[t2]

        li      t0, CTRL_READ_E1
        sb      t0, LCD_CTRL_PORT[t2]

        li      a0, LCD_PULSE_DELAY
        call    lcd_delay

        lb      t1, LCD_DATA_PORT[t2]

        li      t0, CTRL_READ_E0
        sb      t0, LCD_CTRL_PORT[t2]

        li      a0, LCD_PULSE_DELAY
        call    lcd_delay

        andi    t1, t1, LCD_BUSY_MASK
        bnez    t1, lcd_wait_loop

        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret


lcd_delay:
delay:
        addi    a0, a0, -1
        bnez    a0, lcd_delay
        ret
