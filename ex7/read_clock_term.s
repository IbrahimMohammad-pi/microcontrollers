;#=====================================================
;# read_clock_term.s
;#
;# Purpose:
;#   ECALL_READ_CLOCK_TERM reads and clears the clock terminal sticky bit.
;#
;# Exported labels:
;#   read_clock_term
;#
;# Inputs/outputs:
;#   Input: none
;#   Output: a0 = 1 if the terminal bit was set, otherwise a0 = 0.
;#
;# Clobbers/preserved registers:
;#   Clobbers a0 and t0-t2. Preserves ra.
;#
;# Hardware timing notes:
;#   Writing CLOCK_TERM_CLEAR to CLOCK_CLEAR acknowledges the clock source.
;#=====================================================


;# ----------------------------------------------------
;# Exported routines
;# ----------------------------------------------------

read_clock_term:
        li      t2, CLOCK_BASE
        li      t0, CLOCK_TERM
        lw      t1, CLOCK_STATUS[t2]
        and     t0, t0, t1
        bnez    t0, clock_reset

        li      a0, 0
        ret

clock_reset:
        li      t0, CLOCK_TERM_CLEAR
        sw      t0, CLOCK_CLEAR[t2]
        li      a0, 1
        ret
