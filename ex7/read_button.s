;#=====================================================
;# read_button.s
;#
;# Purpose:
;#   ECALL_READ_BUTTONS returns the current discrete button state.
;#
;# Exported labels:
;#   read_button
;#
;# Inputs/outputs:
;#   Input: none
;#   Output: a0 = byte read from the button port.
;#
;# Clobbers/preserved registers:
;#   Clobbers a0 and t0. Preserves ra.
;#
;# Hardware timing notes:
;#   The byte load reads the memory-mapped button register directly.
;#=====================================================


;# ----------------------------------------------------
;# Exported routines
;# ----------------------------------------------------

read_button:
        li      t0, Port_area
        lbu     a0, Buttons[t0]
        ret
