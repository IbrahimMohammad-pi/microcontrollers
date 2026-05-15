Port_area           EQU 0x0001_0000
LED_port            EQU 0x0
Buttons             EQU 0x1

read_button:
li      t0, Port_area
lbu     a0, Buttons[t0]
;srli    a0, a0, 8
ret 