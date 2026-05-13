;#-----------------------------------------------------
;# File: read_clock_term.s
;#
;# Purpose:
;#   ECALL service for polling the one-second clock terminal flag.
;#   If the sticky terminal bit is set, clear it and report a tick.
;#-----------------------------------------------------


;#-----------------------------------------------------
;# Subroutine: read_clock_term
;#
;# ABI:
;#   Input   : none
;#   Output  : a0 = CLOCK_TICK if the terminal bit was set
;#             a0 = CLOCK_NO_TICK otherwise
;#   Calls   : none
;#   Clobbers: a0, t0, t1, t2
;#-----------------------------------------------------
read_clock_term:
        li      t2, CLOCK_BASE
        li      t0, CLOCK_TERM_MASK
        lw      t1, CLOCK_STATUS[t2]
        and     t0, t0, t1
        bnez    t0, clock_term_seen

        li      a0, CLOCK_NO_TICK
        ret

clock_term_seen:
        li      t0, CLOCK_CLEAR_TERM
        sw      t0, CLOCK_CLEAR[t2]
        li      a0, CLOCK_TICK
        ret
