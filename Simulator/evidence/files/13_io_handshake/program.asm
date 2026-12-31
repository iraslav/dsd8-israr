; @title I/O handshake with SLOW_ECHO
; @desc Port 0x40 holds io_ready low for 0-7 cycles. The CPU stalls in MEM/IO, holding the request, port and data steady.
; @periph reference
        LDI R1, 0x11
        LDI R2, 0x22
        OUT 0x40, R1      ; write, possibly stalled
        IN  R3, 0x40      ; read back, possibly stalled
        OUT 0x40, R2
        IN  R4, 0x40
        ADD R5, R3, R4
        OUT 0x02, R5
        HLT
