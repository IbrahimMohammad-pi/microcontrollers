;#=====================================================
;# clear_display.s
;#
;# Purpose:
;#   ECALL_CLEAR_DISPLAY entry point for the shared LCD command path.
;#
;# Exported labels:
;#   clear_display
;#
;# Inputs/outputs:
;#   none
;#
;# Clobbers/preserved registers:
;#   Clobbers a0 and t0-t2 through write_command. Preserves ra.
;#
;# Hardware timing notes:
;#   The clear command uses the same busy-flag wait and enable-pulse timing
;#   as character output in print_char.s.
;#=====================================================


;# ----------------------------------------------------
;# Exported routines
;# ----------------------------------------------------

clear_display:
        addi    sp, sp, -4
        sw      ra, 0[sp]

        li      a0, LCD_CLEAR
        call    write_command

        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret
