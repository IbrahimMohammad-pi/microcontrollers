;#=====================================================
;# timer_debounce.s
;#
;# Purpose:
;#   Scan the 4x4 keypad from the timer interrupt, debounce raw key states,
;#   and expose stable press events through a small non-blocking queue.
;#
;# Exported labels:
;#   init_keyboard
;#   handle_timer_irq
;#   read_key
;#   get_ticks
;#
;# Inputs/outputs:
;#   init_keyboard: no input or output.
;#   handle_timer_irq: called by mhandler.s on each timer interrupt.
;#   read_key: returns a0 = 0 if empty, otherwise one ASCII key character.
;#   get_ticks: returns a0 = number of 5 ms timer ticks since boot.
;#
;# Clobbers/preserved registers:
;#   handle_timer_irq relies on mhandler.s preserving t0, t1, and ra; it saves
;#   the additional t2-t6 temporaries used by scan/debounce. read_key clobbers
;#   a0, t0, and t1.
;#
;# Hardware timing notes:
;#   After PIO_CLEAR, the row transistor needs KEY_SCAN_SETTLE_CYCLES before
;#   another row is driven with PIO_SET. The scan loop keeps useful work in
;#   that gap and leaves one explicit nop as the final timing pad.
;#
;# Rationale:
;#   Queue insertion stays inline because new stable presses are rare. The hot
;#   no-change debounce path avoids a call and keeps load/use spacing explicit.
;#=====================================================


;# ----------------------------------------------------
;# Exported routines
;# ----------------------------------------------------

init_keyboard:
        li      t0, PIO
        li      t1, KEYPAD_ROW_DIRECTION
        sw      t1, PIO_DIRECTION[t0]

        li      t1, KEYPAD_ROW_MASK
        sw      t1, PIO_CLEAR[t0]

        ret


handle_timer_irq:
        addi    sp, sp, -24

        sw      ra, 20[sp]
        sw      t2, 16[sp]
        sw      t3, 12[sp]
        sw      t4, 8[sp]
        sw      t5, 4[sp]
        sw      t6, 0[sp]

        call    increment_kernel_ticks
        call    scan_keyboard
        call    timer_debounce

        lw      ra, 20[sp]
        lw      t6, 0[sp]
        lw      t5, 4[sp]
        lw      t4, 8[sp]
        lw      t3, 12[sp]
        lw      t2, 16[sp]

        addi    sp, sp, 24
        ret


read_key:
        la      t0, queue_tail
        lw      t1, [t0]

        la      t0, queue_head
        lw      a0, [t0]

        la      t0, key_queue
        beq     t1, a0, read_key_empty

        add     t0, t0, t1
        lbu     a0, 0[t0]

        addi    t1, t1, 1
        andi    t1, t1, QUEUE_MASK
        la      t0, queue_tail
        sw      t1, [t0]

        ret

read_key_empty:
        li      a0, 0
        ret


get_ticks:
        la      t0, kernel_ticks
        lw      a0, [t0]
        ret


;# ----------------------------------------------------
;# Private helpers
;# ----------------------------------------------------

increment_kernel_ticks:
        la      t0, kernel_ticks
        lw      t1, [t0]
        addi    t1, t1, 1
        sw      t1, [t0]
        ret

scan_keyboard:
        li      t0, PIO
        li      t1, KEYPAD_FIRST_ROW
        li      t2, KEYPAD_ROW_COUNT
        li      t3, 0

scan_row_loop:
        sw      t1, PIO_SET[t0]

        nop
        nop

        lw      t4, PIO_DATA[t0]
        sw      t1, PIO_CLEAR[t0]

        slli    t3, t3, 4
        srli    t1, t1, 1
        addi    t2, t2, -1

        srli    t4, t4, KEYPAD_COLUMN_SHIFT
        andi    t4, t4, KEYPAD_COLUMN_MASK

        or      t3, t3, t4

        ;# PIO_CLEAR must settle before the next loop's PIO_SET.
        nop
        bnez    t2, scan_row_loop

        li      t4, KEYPAD_ROW_MASK
        sw      t4, PIO_CLEAR[t0]

        ret


timer_debounce:
        la      t2, key_count

        la      t0, key_stable
        lw      t4, [t0]

        li      t5, 1
        la      t6, key_count_end

debounce_loop:
        and     t0, t3, t5
        lbu     t1, 0[t2]
        beqz    t0, debounce_released


;# ----------------------------------------------------
;# Raw key currently pressed
;# ----------------------------------------------------

debounce_pressed:
        li      t0, DEBOUNCE_MAX
        bgeu    t1, t0, debounce_next

        addi    t1, t1, 1
        sb      t1, 0[t2]

        bne     t1, t0, debounce_next

        and     t0, t4, t5
        la      t1, key_count
        bnez    t0, debounce_next

        or      t4, t4, t5

        sub     t0, t2, t1
        la      t1, keymap
        add     t0, t0, t1
        lbu     t1, 0[t0]
        j       enqueue_char_inline


;# ----------------------------------------------------
;# Raw key currently released
;# ----------------------------------------------------

debounce_released:
        beqz    t1, debounce_next

        addi    t1, t1, -1
        sb      t1, 0[t2]

        xori    t0, t5, -1
        bnez    t1, debounce_next

        and     t4, t4, t0
        j       debounce_next


enqueue_char_inline:
        addi    sp, sp, -20
        sw      t2, 16[sp]
        sw      t3, 12[sp]
        sw      t4, 8[sp]
        sw      t5, 4[sp]
        sw      t6, 0[sp]

        addi    t6, t1, 0               ; keep character while queue pointers load

        la      t0, queue_head
        lw      t1, [t0]

        la      t3, queue_tail
        addi    t2, t1, 1

        lw      t4, [t3]
        andi    t2, t2, QUEUE_MASK
        la      t5, key_queue

        beq     t2, t4, enqueue_full

        add     t5, t5, t1
        sb      t6, 0[t5]

        sw      t2, [t0]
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
        addi    sp, sp, 20
        j       debounce_next


debounce_next:
        addi    t2, t2, 1
        slli    t5, t5, 1

        bne     t2, t6, debounce_loop

        la      t0, key_stable
        sw      t4, [t0]

        ret


;# ----------------------------------------------------
;# Data
;# ----------------------------------------------------

key_count:
        defb 0,0,0,0
        defb 0,0,0,0
        defb 0,0,0,0
        defb 0,0,0,0

key_count_end:


key_stable:
        defw 0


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


kernel_ticks:
        defw 0
