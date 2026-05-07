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
        call scan_keyboard
        call timer_debounce
; -----------------------------------------------------
; scan_keyboard
;
; Output:
;   t3 = 16-bit raw key mask
;
; bit layout:
;   bits 0..3    = row 8
;   bits 4..7    = row 9
;   bits 8..11   = row 10
;   bits 12..15  = row 11
; -----------------------------------------------------

scan_keyboard:
        li      t0, PIO
        li      t1, 0x00000100          ; current row bit: starts at bit 8
        li      t2, 0                   ; row shift: 0, 4, 8, 12
        li      t3, 0                   ; final raw key mask

scan_row_loop:
        li      t4, 0x00000F00
        sw      t4, PIO_CLEAR[t0]       ; clear all rows

        sw      t1, PIO_SET[t0]         ; activate current row

        nop
        nop

        lw      t4, PIO_DATA[t0]
        srli    t4, t4, 12              ; columns 12..15 become bits 0..3
        andi    t4, t4, 0xF

        sll     t4, t4, t2              ; move row bits into final 16-bit mask
        or      t3, t3, t4

        slli    t1, t1, 1               ; next row: 0x100, 0x200, 0x400, 0x800
        addi    t2, t2, 4

        li      t5, 16
        blt     t2, t5, scan_row_loop

        li      t4, 0x00000F00
        sw      t4, PIO_CLEAR[t0]

        ret
;#-------------------------
;#we take as input into t3 the bit pattern 
;# t0 = counter, t1 = address of key_count, t2 = single bit mask, t3 = bit pattern, t4 = actual key inc/other
timer_debounce:
        li      t0, 0                   ;t0 is counter
        la      t1, key_count

        and     t4, t3, t2 
        bgtz    t4, inc_key

inc_key:
        lb      t4, t0[t1]              ;value of current key press count
        addi    t4, t4, 1
        sb      t4, t0[t1]

dec_key: 
        lb      t4, t0[t1]              ;we repeat code to save register
        subi    t4, t4, 1
        sb      t4, t0[t1]      

next_key_iter:
        slli    t2, 1 
        addi    t0, t0, 1
        bgt





DEBOUNCE_MAX    EQU 4                   ; 4 ticks * 5ms = 20ms debounce

key_count:
        defb 0,0,0,0
        defb 0,0,0,0
        defb 0,0,0,0
        defb 0,0,0,0

key_stable:
        defw 0                          ; 16-bit stable pressed mask

keymap:
        defb '*','7','4','1'
        defb '0','8','5','2'
        defb '#','9','6','3'
        defb 'C','=','-','+'


; -----------------------------------------------------
; queue_push
;
; Input:
;   a0 = character to enqueue
;
; If full:
;   drops character and sets queue_overflow
; -----------------------------------------------------

queue_push:
        la      t0, queue_head
        lw      t1, [t0]                ; t1 = head

        addi    t2, t1, 1
        andi    t2, t2, QUEUE_MASK      ; t2 = next_head

        la      t3, queue_tail
        lw      t4, [t3]                ; t4 = tail

        beq     t2, t4, queue_push_full

        la      t5, key_queue
        add     t5, t5, t1
        sb      a0, 0[t5]

        sw      t2, [t0]                ; head = next_head
        ret

queue_push_full:
        li      t6, 1
        la      t5, queue_overflow
        sw      t6, [t5]
        ret

