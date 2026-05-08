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
;# Called only from mhandler.s, which has already saved user t0/t1/ra.
;# This wrapper preserves only the additional temporaries used below.
;#-----------------------------------------------------

handle_timer_irq:
        addi    sp, sp, -24

        sw      ra, 20[sp]
        sw      t2, 16[sp]
        sw      t3, 12[sp]
        sw      t4, 8[sp]
        sw      t5, 4[sp]
        sw      t6, 0[sp]

        call    scan_keyboard           ; t3 = raw 16-bit key mask
        call    timer_debounce          ; debounce and enqueue stable presses

        lw      ra, 20[sp]
        lw      t6, 0[sp]
        lw      t5, 4[sp]
        lw      t4, 8[sp]
        lw      t3, 12[sp]
        lw      t2, 16[sp]

        addi    sp, sp, 24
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
        li      t1, 0x00000800          ; scan high row down to low row
        li      t2, 4                   ; four keypad rows
        li      t3, 0                   ; final raw key mask

scan_row_loop:
        sw      t1, PIO_SET[t0]         ; activate current row

        nop
        nop

        lw      t4, PIO_DATA[t0]        ; read columns
        sw      t1, PIO_CLEAR[t0]       ; disable row early; release is slow

        slli    t3, t3, 4               ; work here hides PIO_CLEAR release time
        srli    t1, t1, 1               ; next row
        addi    t2, t2, -1

        srli    t4, t4, 12              ; columns 12..15 -> bits 0..3
        andi    t4, t4, 0xF

        ; If your keys are active-low, uncomment these:
        ; xori    t4, t4, 0xF
        ; andi    t4, t4, 0xF

        or      t3, t3, t4              ; add row result to raw mask

        nop                             ; guarantee >=8 cycles after PIO_CLEAR before next row set
        bnez    t2, scan_row_loop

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
        la      t2, key_count           ; t2 = current counter pointer

        la      t0, key_stable
        lw      t4, [t0]                ; t4 = stable pressed mask

        li      t5, 1                   ; t5 = current bit mask
        la      t6, key_count_end       ; t6 = loop end pointer

debounce_loop:
        and     t0, t3, t5
        lbu     t1, 0[t2]               ; t1 = key_count[i]
        beqz    t0, debounce_released


;#-----------------------------------------------------
;# Raw key currently pressed
;#-----------------------------------------------------

debounce_pressed:
        li      t0, DEBOUNCE_MAX
        bgeu    t1, t0, debounce_next   ; already saturated

        addi    t1, t1, 1
        sb      t1, 0[t2]

        bne     t1, t0, debounce_next   ; not stable yet

        and     t0, t4, t5
        la      t1, key_count
        bnez    t0, debounce_next       ; already stable, no repeat

        or      t4, t4, t5              ; mark stable

        sub     t0, t2, t1              ; t0 = key index
        la      t1, keymap
        add     t0, t0, t1
        lbu     t1, 0[t0]               ; t1 = character
        j       enqueue_char_inline


;#-----------------------------------------------------
;# Raw key currently released
;#-----------------------------------------------------

debounce_released:
        beqz    t1, debounce_next       ; already zero

        addi    t1, t1, -1
        sb      t1, 0[t2]

        xori    t0, t5, -1              ; t0 = ~current_bit_mask
        bnez    t1, debounce_next       ; not fully released yet

        and     t4, t4, t0              ; clear stable bit
        j       debounce_next


;#-----------------------------------------------------
;# enqueue_char_inline
;#
;# Input:
;#   t1 = character
;#
;# If queue is full:
;#   character is dropped
;#   queue_overflow is set to 1
;#-----------------------------------------------------

enqueue_char_inline:
        addi    sp, sp, -24             ; preserve debounce loop state
        sw      t1, 20[sp]
        sw      t2, 16[sp]
        sw      t3, 12[sp]
        sw      t4, 8[sp]
        sw      t5, 4[sp]
        sw      t6, 0[sp]

        la      t0, queue_head
        lw      t1, [t0]                ; t1 = head

        la      t3, queue_tail
        addi    t2, t1, 1

        lw      t4, [t3]                ; t4 = tail
        andi    t2, t2, QUEUE_MASK      ; t2 = next_head
        la      t5, key_queue

        beq     t2, t4, enqueue_full

        lw      t6, 20[sp]
        add     t5, t5, t1
        sb      t6, 0[t5]

        sw      t2, [t0]                ; queue_head = next_head
        j       enqueue_done

enqueue_full:
        li      t6, 1
        la      t5, queue_overflow
        sw      t6, [t5]

enqueue_done:
        lw      t6, 0[sp]
        lw      t5, 4[sp]
        lw      t4, 8[sp]
        lw      t3, 12[sp]
        lw      t2, 16[sp]
        addi    sp, sp, 24
        j       debounce_next


;#-----------------------------------------------------
;# Next debounce key
;#-----------------------------------------------------

debounce_next:
        addi    t2, t2, 1               ; next key_count byte
        slli    t5, t5, 1               ; next bit mask

        bne     t2, t6, debounce_loop

        la      t0, key_stable
        sw      t4, [t0]                ; save stable mask once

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
        la      t0, queue_tail
        lw      t1, [t0]                ; t1 = tail

        la      t0, queue_head
        lw      a0, [t0]                ; a0 = head

        la      t0, key_queue
        beq     t1, a0, read_key_empty  ; empty if tail == head

        add     t0, t0, t1
        lbu     a0, 0[t0]               ; a0 = queued character

        addi    t1, t1, 1
        andi    t1, t1, QUEUE_MASK
        la      t0, queue_tail
        sw      t1, [t0]                ; queue_tail = next_tail

        ret

read_key_empty:
        li      a0, 0
        ret


;#-----------------------------------------------------
;# Data
;#-----------------------------------------------------

key_count:
        defb 0,0,0,0
        defb 0,0,0,0
        defb 0,0,0,0
        defb 0,0,0,0

key_count_end:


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
