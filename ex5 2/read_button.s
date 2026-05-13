;#-----------------------------------------------------
;# File: read_button.s
;#
;# Purpose:
;#   ECALL service for reading the GPIO button register.
;#   Returns the raw button bitfield to user code.
;#-----------------------------------------------------


;#-----------------------------------------------------
;# Subroutine: read_button
;#
;# ABI:
;#   Input   : none
;#   Output  : a0 = raw button state
;#   Calls   : none
;#   Clobbers: a0, t0
;#-----------------------------------------------------
read_button:
        li      t0, PORT_BASE
        lbu     a0, PORT_BUTTON_OFFSET[t0]
        ret
