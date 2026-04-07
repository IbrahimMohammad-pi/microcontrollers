
CLOCK_BASE          EQU 0x0001_0200
CLOCK_MODULUS       EQU 0x04
CLOCK_STATUS        EQU 0x0C
CLOCK_CLEAR         EQU 0x10
CLOCK_SET           EQU 0x14

CLOCK_SETUP         EQU 0b10011             ;# clear_term=1, Interrupt_En=0, One_Shot=0, Modulus=0, RW=1
CLOCK_TERM          EQU 0x80_00_00_00       ;# bit mask for 31st bit
CLOCK_RESET_TERM    EQU 0x00_00_00_10           ;#using bit 4 as reset 
;#-----------------------------------------------------
;# Subroutine:  <=1s clock read
;#
;# Purpose:
;#   check if at least 1s has passed since term bit was last checked 
;#     - poll 31st bit of timer status register
;#     - if term bit is set, clear it and return 1
;#
;# ABI:
;#   Input   : none
;#   Output  : a0; if 
;#   Calls   : 
;#   Clobbers: a0, 
;#-----------------------------------------------------
read_clock_term:
        li      t2, CLOCK_BASE          ;# t2 = base address for LCD MMIO
        li      t0, CLOCK_TERM
        lw      t1, CLOCK_STATUS[t2]                ;# load
        and     t0, t0, t1 
        bgtu    t0, zero, clock_reset                ;# if term is set we go to reset

        li      a0, 0
        ret

clock_reset:
        li      t0, CLOCK_RESET_TERM
        sw      t0, CLOCK_CLEAR[t2]
        li      a0, 1
        ret


