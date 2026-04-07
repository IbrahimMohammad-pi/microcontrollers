Port_area EQU 0x0001_0000
LED_port EQU 0x0

li s1, Port_area


state_loop
    li s1, 0x1_0000 ;#base address

    li s2, 0b0001_0001  ;#state 0
    sb s2, LED_port[s1] 
    call delay

    li s2, 0b0001_0011  ;#state 1
    sb s2, LED_port[s1] 
    call delay

    li s2, 0b0001_0100  ;#state 2
    sb s2, LED_port[s1] 
    call delay
    call delay 
    call delay

    li s2, 0b0001_0010  ;#state 3
    sb s2, LED_port[s1] 
    call delay

    li s2, 0b0001_0100  ;#state 4
    sb s2, LED_port[s1] 
    call delay

    li s2, 0b0011_0001  ;#state 5
    sb s2, LED_port[s1] 
    call delay

    li s2, 0b0100_0001  ;#state 6
    sb s2, LED_port[s1] 
    call delay

    li s2, 0b0010_0001  ;#state 7
    sb s2, LED_port[s1] 
    call delay

    j state_loop




delay
    li t1, 10_000_000
delay_loop
    addi t1, t1, -1
    bnez t1, delay_loop
    ret 