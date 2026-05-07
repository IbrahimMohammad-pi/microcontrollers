;#-----------------------------------------------------
;# Subroutine: handle_timer_irq
;#
;# Purpose:
;#   Find key presses:
;#     - poll all 16 keys
;#     - then enqeue key press to circular queue which can be accessed by user. 
;#
;# ABI:
;#   Input   : none
;#   Output  : none
;#   Calls   : delay
;#   Clobbers:, t0, t1, t2, t3, t4
;#-----------------------------------------------------

PIO                     EQU 0x0001_0300
PIO_DATA                EQU 0
PIO_DIRECTION           EQU 0x04
PIO_CLEAR               EQU 0x08
PIO_SET                 EQU 0x0C
PIO_DATA_INITIAL        EQU 0x100
PIO_DATA_LIMIT          EQU 

handle_timer_irq:
        li      t0, PIO 
        li      t1, 0xFFFFF0FF
        sw      t1, PIO_DIRECTION[t0]
        li      t1, PIO_DATA_INITIAL
        li      t2, 0                           ;#which row i'm on 
        li      t3, 0
                                                ;#need to set each of those individual bits. 
                                                ;#then i just read the xxxx0xxx 
; Output:
;   t3 = 16-bit raw key mask

scan_keyboard:
        li      t0, PIO

        li      t1, 0x00000100          ; first row: PIO bit 8
        li      t2, 0                   ; shift amount: 0, 4, 8, 12
        li      t3, 0                   ; raw key mask

scan_row_loop:
        ; clear all rows first
        li      t4, 0x00000F00
        sw      t4, PIO_CLEAR[t0]

        ; activate current row
        sw      t1, PIO_SET[t0]

        ; allow pins to settle
        nop
        nop

        ; read columns
        lw      t4, PIO_DATA[t0]
        srli    t4, t4, 12              ; move bits 12..15 to bits 0..3
        andi    t4, t4, 0xF


        ; place this row's 4 bits into the 16-bit raw mask
        sll     t4, t4, t2
        or      t3, t3, t4

        ; next row
        slli    t1, t1, 1               ; 0x100 -> 0x200 -> 0x400 -> 0x800
        addi    t2, t2, 4

        li      t5, 16
        blt     t2, t5, scan_row_loop

        ; clear rows after scanning
        li      t4, 0x00000F00
        sw      t4, PIO_CLEAR[t0]

        ret

QUEUE_SIZE      EQU 16
QUEUE_MASK      EQU 15

key_queue:
        defb 0,0,0,0
        defb 0,0,0,0
        defb 0,0,0,0
        defb 0,0,0,0

queue_head:
        defw 0

queue_tail:
        defw 0

