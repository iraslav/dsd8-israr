; @title Loop: multiply by repeated addition
; @desc Appendix B.1 of the specification: 13 x 7 = 91 (0x5B) on the LEDs, 51 instructions.
; @periph reference
        LDI  R1, 13       ; multiplicand
        LDI  R2, 7        ; multiplier (counts down)
        LDI  R3, 0        ; product
        LDI  R4, 1
LOOP:   LDI  R5, 0
        CMP  R2, R5
        BEQ  DONE
        ADD  R3, R3, R1
        SUB  R2, R2, R4
        JMP  LOOP
DONE:   OUT  0x02, R3
        HLT
