; @title UART echo (spec 7.3 / Appendix B.4)
; @desc Echoes every received byte; halts after echoing '!'. Stimulus sends "Hi!".
; @periph uart
; @clock 1843200
; @baud 7
; @rx 200:48,600:69,1000:21
; @maxcycles 3000
        LDI  R2, 0x02     ; rx_valid mask
        LDI  R5, 0x01     ; tx_busy mask
        LDI  R6, 0x21     ; '!'
WAIT:   IN   R1, 0x22
        AND  R3, R1, R2
        BEQ  WAIT
        IN   R4, 0x21
TXW:    IN   R1, 0x22
        AND  R3, R1, R5
        BNE  TXW
        OUT  0x20, R4
        CMP  R4, R6
        BNE  WAIT
TXD:    IN   R1, 0x22
        AND  R3, R1, R5
        BNE  TXD
        HLT
