ORG 0x0000_0000
LCD_BASE            EQU 0x0001_0100     ;# base address
LCD_CLEAR           EQU 0b00_0000_0001
LCD_DATA_PORT       EQU 0               ;# offset 0: data/status register
LCD_CTRL_PORT       EQU 1               ;# offset 1: control register

LCD_BUSY_MASK       EQU 0x80            ;# status bit7 = busy flag
LCD_PULSE_DELAY     EQU 10              ;# delay loop count (pulse stretch)

;# Control bytes (Backlight ALWAYS ON)
;# bits: [BL][E][RS][RW]
CTRL_READ_E1        EQU 0x0D            ;# 1101 = BL=1, E=1, RS=0, RW=1
CTRL_READ_E0        EQU 0x09            ;# 1001 = BL=1, E=0, RS=0, RW=1
CTRL_WRITE_DATA_E0  EQU 0x0A            ;# 1010 = BL=1, E=0, RS=1, RW=0
CTRL_WRITE_DATA_E1  EQU 0x0E            ;# 1110 = BL=1, E=1, RS=1, RW=0

initialise:
        li      t2, LCD_BASE            ;# loading the lcd peripheral and clearing it.
        li      t0, LCD_CLEAR
        sh      t0, [t2]

        la      sp, machine_stack_base  ;
        li      t0, 0x0000_1800         ;# Load MPP mask - bits 12 & 11
        csrc    MSTATUS, t0             ;# Clear MPP bits in status
        la      t0, mhandler            ;# Point at trap handler code start
        csrw    MTVEC, t0               ;# Save address in system CSR
        csrw    MSCRATCH, sp            ;# Copy ‘machine’ SP for use in handler
        la      ra, user_code           ;# Point at user code start
        csrw    MEPC, ra                ;# Save as ‘return address’
        mret                            ;# ‘Return’ to programme star



mhandler:
        csrrw   sp, MSCRATCH, sp        ;# Save User SP, get Machine SP
        subi    sp, sp, 4               ;# Push working registers
        sw      ra, [sp]                ;# Handy for later ’calls’

        csrr    t0, MCAUSE              ;# Read why we came here
        andi    t0, t0, 0xF             ;# Cautious - guarantees in range
        la      t1, trap_table          ;# Pointer to table
        slli    t0, t0, 2               ;# Multiply cause to word offset
        add     t1, t0, t1              ;# Index into table
        lw      t1, [t1]                ;# Get handler address
        jalr    t1                      ;# Call specific handler (RA is implicit)

trap_return:
        csrrw   t0, MEPC, t0            ;# Find the trapping instruction PC
        addi    t0, t0, 4               ;# Correct to a return address
        csrrw   t0, MEPC, t0            ;# swap back
        lw      ra, 0[sp]
        addi    sp, sp, 4
        csrrw   sp, MSCRATCH, sp        ;# restore user sp into sp
        mret

trap_table:
defw general_handler                    ;# Addresses of handler code
defw general_handler 
defw general_handler 
defw general_handler 
defw general_handler 
defw general_handler 
defw general_handler 
defw general_handler 
defw ecall_handler                      ;# this is the ecall
defw general_handler
defw general_handler
defw general_handler
defw general_handler
defw general_handler
defw general_handler
defw general_handler                    ;# this is 15

ecall_handler:
        addi    sp, sp, -4
        sw      ra, 0[sp]
        li      t0, 4                   ;# Check argument is legitimate
        bgeu    a7, t0, ecall_x         ;# Out of range default
        la      t0, ecall_jump          ;# Point at table
        slli    t1, a7, 2               ;# Calculate index (in words)
        add     t0, t0, t1 
        lw      t0, [t0]                ;# Load address of service routine
        jalr    t0                      ;# and jump to it.

        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret
ecall_jump:
defw ecall_0                            ;# Jump table of (code) pointers 
ecall_x:
        lw      ra, 0[sp]
        addi    sp, sp, 4
        ret

ecall_0:
;#-----------------------------------------------------
;# Subroutine: print_character
;#
;# Purpose:
;#   Print one character to LCD:
;#     - poll busy flag (bit7 of status)
;#     - then write data byte using enable pulse
;#
;# ABI:
;#   Input   : a0 = character byte
;#   Output  : none
;#   Calls   : delay
;#   Clobbers: a0, t0, t1, t2
;#-----------------------------------------------------

print_character:
        addi    sp, sp, -8
        sw      a0, 0[sp]             ;# save character (a0 will be used for delay)
        sw      ra, 4[sp]             ;# save return address (we call delay)

        li      t2, LCD_BASE          ;# t2 = base address for LCD MMIO

pc_wait_idle:
        
        li      t0, CTRL_READ_E0        ;# (1) Set read-control and enable bus (E=0)
        sb      t0, LCD_CTRL_PORT[t2]

        li      t0, CTRL_READ_E1        ;# (2) Set read-control and enable bus (E=1)
        sb      t0, LCD_CTRL_PORT[t2]

        li      a0, LCD_PULSE_DELAY     ;# (2a) stretch pulse
        call    delay

        lb      t1, LCD_DATA_PORT[t2]   ;# (3) read status byte

        li      t0, CTRL_READ_E0        ;# (4) disable bus (E=0), still read-control
        sb      t0, LCD_CTRL_PORT[t2]

        li      a0, LCD_PULSE_DELAY     ;# (5) separate pulses
        call    delay

        andi    t1, t1, LCD_BUSY_MASK   ;# (6) if busy (bit7=1) loop again
        bnez    t1, pc_wait_idle

        li      t0, CTRL_WRITE_DATA_E0  ;# (7) write-data mode, bus inactive (E=0)
        sb      t0, LCD_CTRL_PORT[t2]

        lw      t1, 0[sp]               ;# (8) output character byte
        sb      t1, LCD_DATA_PORT[t2]

        li      t0, CTRL_WRITE_DATA_E1  ;# (9) enable bus (E=1) to latch data
        sb      t0, LCD_CTRL_PORT[t2]

        li      a0, LCD_PULSE_DELAY     ;# (9a) stretch pulse
        call    delay

        li      t0, CTRL_WRITE_DATA_E0  ;# (10) disable bus (E=0)
        sb      t0, LCD_CTRL_PORT[t2]

        lw      ra, 4[sp]
        addi    sp, sp, 8

        ret


;#-----------------------------------------------------
;# Subroutine: delay
;#
;# Purpose:
;#   Busy-wait loop for timing.
;#
;# ABI:
;#   Input : a0 = iteration count
;#   Output: none
;#   Clobbers: a0
;#-----------------------------------------------------

delay:
        addi    a0, a0, -1
        bnez    a0, delay
        ret

general_handler:

machine_stack_limit:
        defs 100
machine_stack_base:

ORG 0x0004_0000 
user_code:
        la      sp, stack_base        ;# initialise stack pointer

main:
        la      a0, string1           ;# a0 = &string1
        call    print_string

        la      a0, string2           ;# a0 = &string2
        call    print_string

halt:
        j       halt                  ;# stop here (idle forever)


;#-----------------------------------------------------
;# Subroutine: print_string
;# Input : a0 = address of NUL-terminated string
;# Calls : print_character
;# Notes : uses s2 to hold pointer so it survives calls
;#-----------------------------------------------------


print_string:
        addi    sp, sp, -12
        sw      ra, 8[sp]
        sw      s2, 4[sp]             ;# preserve callee-saved register
        sw      a7, 0[sp]

        mv      s2, a0                ;# s2 = pointer to current character
        j       ps_1

ps_loop:
        li      a7, 0
        ecall                           ;#actually printing the character
        addi    s2, s2, 1             ;# advance pointer
ps_1:
        lb      a0, 0[s2]             ;# load next character
        bnez    a0, ps_loop           ;# stop at '\0'
        
        lw      a7, 0[sp]
        lw      s2, 4[sp]
        lw      ra, 8[sp]
        addi    sp, sp, 12
        ret

;#-----------------------------------------------------
;# Stack + data
;#-----------------------------------------------------

stack_limit:
        defs    100
stack_base:

string1:
        defb    "Hello world\0"

string2:
        defb    "String 2\0"

        