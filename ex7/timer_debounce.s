;#=====================================================
;# timer_debounce.s
;#
;# Exports:
;#   init_keyboard
;#   handle_timer_irq
;#   read_key
;#
;# ECALL usage:
;#   a7 = 4
;#   ecall
;#   a0 = 0 if queue empty
;#   a0 = ASCII key character if available
;#=====================================================


;#-----------------------------------------------------
;# PIO constants
;#-----------------------------------------------------

PIO                     EQU 0x0001_0300
PIO_DATA                EQU 0
PIO_DIRECTION           EQU 0x04
PIO_CLEAR               EQU 0x08
PIO_SET                 EQU 0x0C

ROW_MASK                EQU 0x00000F00


;#-----------------------------------------------------
;# Debounce / queue constants
;#-----------------------------------------------------

DEBOUNCE_MAX            EQU 4           ; 4 ticks * 5ms = 20ms debounce
QUEUE_SIZE              EQU 16
QUEUE_MASK              EQU 15


;#-----------------------------------------------------
;# init_keyboard
;#
;# Call once during setup.
;#
;# PIO bits 8..11  = row outputs
;# PIO bits 12..15 = column inputs
;#-----------------------------------------------------

init_keyboard:
        li      t0, PIO
        li      t1, 0xFFFFF0FF
        sw      t1, PIO_DIRECTION[t0]

        li      t1, ROW_MASK
        sw      t1, PIO_CLEAR[t0]

        ret


;#-----------------------------------------------------
;# handle_timer_irq
;#
;# Timer interrupt entry for keyboard scanning.
;# Saves all registers used by this file.
;#-----------------------------------------------------

handle_timer_irq:
        addi    sp, sp, -64

        sw      ra, 60[sp]
        sw      a0, 56[sp]

        sw      t0, 52[sp]
        sw      t1, 48[sp]
        sw      t2, 44[sp]
        sw      t3, 40[sp]
        sw      t4, 36[sp]
        sw      t5, 32[sp]
        sw      t6, 28[sp]

        sw      s0, 24[sp]
        sw      s1, 20[sp]
        sw      s2, 16[sp]
        sw      s3, 12[sp]
        sw      s4, 8[sp]
        sw      s5, 4[sp]
        sw      s6, 0[sp]

        call    scan_keyboard           ; t3 = raw 16-bit key mask
        call    timer_debounce          ; debounce and enqueue stable presses

        lw      s6, 0[sp]
        lw      s5, 4[sp]
        lw      s4, 8[sp]
        lw      s3, 12[sp]
        lw      s2, 16[sp]
        lw      s1, 20[sp]
        lw      s0, 24[sp]

        lw      t6, 28[sp]
        lw      t5, 32[sp]
        lw      t4, 36[sp]
        lw      t3, 40[sp]
        lw      t2, 44[sp]
        lw      t1, 48[sp]
        lw      t0, 52[sp]

        lw      a0, 56[sp]
        lw      ra, 60[sp]

        addi    sp, sp, 64
        ret


;#-----------------------------------------------------
;# scan_keyboard
;#
;# Output:
;#   t3 = raw 16-bit key mask
;#
;# Bit layout:
;#   bits 0..3    = row PIO 8,  columns PIO 12..15
;#   bits 4..7    = row PIO 9,  columns PIO 12..15
;#   bits 8..11   = row PIO 10, columns PIO 12..15
;#   bits 12..15  = row PIO 11, columns PIO 12..15
;#-----------------------------------------------------

scan_keyboard:
        li      t0, PIO
        li      t1, 0x00000100          ; current row bit
        li      t2, 0                   ; row shift: 0, 4, 8, 12
        li      t3, 0                   ; final raw key mask

scan_row_loop:
        li      t4, ROW_MASK
        sw      t4, PIO_CLEAR[t0]       ; clear all rows

        sw      t1, PIO_SET[t0]         ; activate current row

        ; Let the previous row release before sampling the columns.
        nop
        nop
        nop
        nop
        nop
        nop
        nop
        nop

        lw      t4, PIO_DATA[t0]        ; read columns
        srli    t4, t4, 12              ; columns 12..15 -> bits 0..3
        andi    t4, t4, 0xF

        ; If your keys are active-low, uncomment these:
        ; xori    t4, t4, 0xF
        ; andi    t4, t4, 0xF

        sll     t4, t4, t2              ; move row bits into position
        or      t3, t3, t4              ; add row result to raw mask

        slli    t1, t1, 1               ; next row
        addi    t2, t2, 4

        li      t5, 16
        blt     t2, t5, scan_row_loop

        li      t4, ROW_MASK
        sw      t4, PIO_CLEAR[t0]       ; leave rows low

        ret


;#-----------------------------------------------------
;# timer_debounce
;#
;# Input:
;#   t3 = raw 16-bit key mask
;#
;# Memory reads are minimized:
;#   key_stable is loaded once and stored once.
;#   keymap is only read when a new stable press occurs.
;#   queue_head/tail are only read when enqueueing.
;#-----------------------------------------------------

timer_debounce:
        mv      s0, t3                  ; s0 = raw key mask
        la      s1, key_count           ; s1 = current counter pointer
        la      s2, keymap              ; s2 = current keymap pointer

        la      t0, key_stable
        lw      s3, [t0]                ; s3 = stable pressed mask

        li      s4, 1                   ; s4 = current bit mask
        li      s5, 16                  ; s5 = loop counter
        li      s6, DEBOUNCE_MAX        ; s6 = max debounce count


debounce_loop:
        and     t0, s0, s4
        beqz    t0, debounce_released


;#-----------------------------------------------------
;# Raw key currently pressed
;#-----------------------------------------------------

debounce_pressed:
        lbu     t1, 0[s1]               ; t1 = key_count[i]

        bgeu    t1, s6, debounce_next   ; already saturated

        addi    t1, t1, 1
        sb      t1, 0[s1]

        bne     t1, s6, debounce_next   ; not stable yet

        and     t2, s3, s4
        bnez    t2, debounce_next       ; already stable, no repeat

        or      s3, s3, s4              ; mark stable

        lbu     a0, 0[s2]               ; a0 = character
        j       enqueue_char_inline


;#-----------------------------------------------------
;# Raw key currently released
;#-----------------------------------------------------

debounce_released:
        lbu     t1, 0[s1]               ; t1 = key_count[i]

        beqz    t1, debounce_next       ; already zero

        addi    t1, t1, -1
        sb      t1, 0[s1]

        bnez    t1, debounce_next       ; not fully released yet

        xori    t2, s4, -1              ; t2 = ~current_bit_mask
        and     s3, s3, t2              ; clear stable bit
        j       debounce_next


;#-----------------------------------------------------
;# enqueue_char_inline
;#
;# Input:
;#   a0 = character
;#
;# If queue is full:
;#   character is dropped
;#   queue_overflow is set to 1
;#-----------------------------------------------------

enqueue_char_inline:
        la      t0, queue_head
        lw      t1, [t0]                ; t1 = head

        addi    t2, t1, 1
        andi    t2, t2, QUEUE_MASK      ; t2 = next_head

        la      t3, queue_tail
        lw      t4, [t3]                ; t4 = tail

        beq     t2, t4, enqueue_full

        la      t5, key_queue
        add     t5, t5, t1
        sb      a0, 0[t5]

        sw      t2, [t0]                ; queue_head = next_head
        j       debounce_next

enqueue_full:
        li      t6, 1
        la      t5, queue_overflow
        sw      t6, [t5]
        j       debounce_next


;#-----------------------------------------------------
;# Next debounce key
;#-----------------------------------------------------

debounce_next:
        addi    s1, s1, 1               ; next key_count byte
        addi    s2, s2, 1               ; next keymap byte
        slli    s4, s4, 1               ; next bit mask

        addi    s5, s5, -1
        bnez    s5, debounce_loop

        la      t0, key_stable
        sw      s3, [t0]                ; save stable mask once

        ret


;#-----------------------------------------------------
;# read_key
;#
;# ECALL routine.
;#
;# Called from:
;#   a7 = 4
;#   ecall
;#
;# Output:
;#   a0 = 0 if queue empty
;#   a0 = ASCII character if key available
;#
;# Notes:
;#   This is non-blocking.
;#   It pops one character from the queue.
;#-----------------------------------------------------

read_key:
        addi    sp, sp, -32

        sw      t0, 28[sp]
        sw      t1, 24[sp]
        sw      t2, 20[sp]
        sw      t3, 16[sp]
        sw      t4, 12[sp]

        la      t0, queue_tail
        lw      t1, [t0]                ; t1 = tail

        la      t2, queue_head
        lw      t3, [t2]                ; t3 = head

        beq     t1, t3, read_key_empty  ; empty if tail == head

        la      t4, key_queue
        add     t4, t4, t1
        lbu     a0, 0[t4]               ; a0 = queued character

        addi    t1, t1, 1
        andi    t1, t1, QUEUE_MASK
        sw      t1, [t0]                ; queue_tail = next_tail

        j       read_key_done

read_key_empty:
        li      a0, 0

read_key_done:
        lw      t4, 12[sp]
        lw      t3, 16[sp]
        lw      t2, 20[sp]
        lw      t1, 24[sp]
        lw      t0, 28[sp]

        addi    sp, sp, 32
        ret


;#-----------------------------------------------------
;# Data
;#-----------------------------------------------------

key_count:
        defb 0,0,0,0
        defb 0,0,0,0
        defb 0,0,0,0
        defb 0,0,0,0


key_stable:
        defw 0                          ; 16-bit stable pressed mask


;# Key order matches raw bit order from scan_keyboard.

keymap:
        defb '*','7','4','1'
        defb '0','8','5','2'
        defb '#','9','6','3'
        defb 'C','=','-','+'


key_queue:
        defb 0,0,0,0
        defb 0,0,0,0
        defb 0,0,0,0
        defb 0,0,0,0


queue_head:
        defw 0


queue_tail:
        defw 0


queue_overflow:
        defw 0
