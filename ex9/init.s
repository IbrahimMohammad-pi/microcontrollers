
INCLUDE header.s
INTERRUPT_CONTROLLER_BASE    EQU 0x0001_0400
INTERRUPT_ENABLES               EQU 0x04
INTERRUPT_REQUESTS              EQU 0x08
INTERRUPT_MODE                  EQU 0x0C
PIO                     EQU 0x0001_0300
PIO_DATA                EQU 0
PIO_DIRECTION           EQU 0x04
PIO_CLEAR               EQU 0x08
PIO_SET                 EQU 0x0C
PIN_FUNCTION            EQU 0x0001_0708


initialise:
        li      t2, LCD_BASE            ;# loading the lcd peripheral and clearing it.
        li      t0, LCD_CLEAR
        sh      t0, [t2]

        li      t2, INTERRUPT_CONTROLLER_BASE
        li      t0, 0x10
        sw      t0, INTERRUPT_ENABLES[t2]   ; enable timer bit 4
        sw      zero, INTERRUPT_MODE[t2]    ; level-sensitive, correct for timer


        li      t2, CLOCK_BASE
        li      t0, CLOCK_SETUP
        sw      t0, CLOCK_STATUS[t2]    ;#storing the relevant control signals.
        li      t0, MODULUS_LIMIT
        sw      t0, CLOCK_MODULUS[t2]   ;#setting the limit to the clock. 

        la      t2, PIN_FUNCTION
        li      t0, (1 << 23) | (1 << 24)
        sw      t0, [t2]               ;# Set pin 23 and 24 to function 1 (PIO)

        la      sp, machine_stack_base  
        call    init_keyboard

        li      t0, 0x1800         ; MPP bits only
        csrrc   zero, MSTATUS, t0  ; clear MPP -> 00 (U-mode on mret, if U exists)

        li      t0, 0x80           ; MPIE
        csrrs   zero, MSTATUS, t0  ; set MPIE so mret will restore MIE=1

        li      t1, (1 << 11)
        csrrs  zero, MIE, t1

        la      t0, mhandler            ;# Point at trap handler code start
        csrw    MTVEC, t0               ;# Save address in system CSR
        csrw    MSCRATCH, sp            ;# Copy ‘machine’ SP for use in handler
        la      ra, user_code           ;# Point at user code start
        csrw    MEPC, ra                ;# Save as ‘return address’
        mret                            ;# ‘Return’ to programme star

INCLUDE mhandler.s 
INCLUDE print_char.s
INCLUDE read_clock_term.s
INCLUDE clear_display.s
INCLUDE read_button.s
INCLUDE timer_debounce.s

machine_stack_limit:
        defs 500
machine_stack_base:

ORG 0x0004_0000 
user_code
