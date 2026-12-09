; ============================================================================
; TETRIS 8748 - FIRMWARE COMPLETO
; ============================================================================
; CPU: Intel 8748 (1 KB EPROM, 64 B RAM)
; Tablero: 10x18 LEDs multiplexados en 20 slots (62,5 Hz)
; Piezas: caja 3x3; L, I, + y cuadrado
; Marcador: 2 digitos 7 segmentos hexadecimales (00-FF)
; Botones: izquierda, derecha, rotar, bajar (activos a 0)
; ============================================================================

; ---- mapa de RAM -----------------------------------------------------------
ROWLO   EQU 20H              ; 18 B: columnas 0..7 de cada fila
ROWHI   EQU 32H              ; 5 B: columnas 8..9, 4 filas por byte
PIECE   EQU 10H              ; 6 B: 3 filas x 2 B de la pieza
TMP4    EQU 16H              ; temporal fuera de pieceRows
TMP5    EQU 17H              ; temporal fuera de pieceRows

; ---- variables persistentes ------------------------------------------------
PREVBTN EQU 37H              ; botones ya procesados (1 = pulsado)
LASTRAW EQU 38H              ; ultima muestra estable de botones
GRAVITY EQU 39H              ; frames hasta el siguiente descenso
SEED    EQU 3AH              ; semilla de piezas
FRAME   EQU 3BH              ; contador de frames (lo incrementa la ISR)
LASTFR  EQU 3CH              ; ultimo frame procesado por el bucle
TMP1    EQU 3DH              ; temporal (mascara / fila)
TMP2    EQU 3EH              ; temporal (mascara / fila)
TMP3    EQU 3FH              ; temporal (contador)

; ---- tablas en pagina 3 (MOVP3 usa 0x300 | A) ------------------------------
FONT_LO EQU 20H              ; fuente en 0x320
ROWP2   EQU 30H              ; 0x330 = {0BCH,07CH}
HIMASK  EQU 32H              ; 0x332 = {0FCH,0F3H,0CFH,3FH}
SPAWNX  EQU 36H              ; 0x336 = {3,3,3,4}

; ============================================================================
; Vectores
; ============================================================================
        ORG 0000H
        JMP START

        ORG 0003H
        RETR

        ORG 0007H
        JMP TICK

; ============================================================================
; ISR de barrido (pagina 0, sin CALL)
; ============================================================================
        ORG 0009H
TICK:
        SEL RB1
        MOV R6,A              ; guardar A
        MOV A,#246            ; 10 ticks x 32 ciclos = 320 ciclos = 0,8 ms
        MOV T,A

        ; apagar todo antes de cambiar de slot
        MOV A,#80H
        OUTL BUS,A
        MOV A,#0FCH
        OUTL P2,A
        CLR A
        OUTL P1,A

        ; slot 0..17 = fila; 18..19 = digito
        MOV A,R0
        ADD A,#0EEH
        JC  DIGIT

        ; ---------- fila ----------
        MOV A,R0
        MOV R4,A              ; R4 = fila
        ADD A,#ROWLO
        MOV R1,A
        MOV A,@R1
        MOV R2,A              ; R2 = columnas 0..7

        ; superposicion de la pieza: i = fila - piezaY (banco 0, R3)
        CLR A
        MOV R7,A
        SEL RB0
        MOV A,R3
        SEL RB1
        JZ  PIECE_TOP
        CPL A
        INC A
        ADD A,R4
        JNC NO_PIECE
        JMP PIECE_INDEX
PIECE_TOP:
        MOV A,R4
PIECE_INDEX:
        ADD A,#0FDH           ; i - 3
        JC  NO_PIECE          ; i >= 3
        ADD A,#3              ; i = 0..2
        MOV R7,A
        ADD A,R7              ; 2*i
        ADD A,#PIECE
        MOV R1,A
        MOV A,@R1
        ORL A,R2
        MOV R2,A
        INC R1
        MOV A,@R1
        MOV R7,A

NO_PIECE:
        ; columnas 8..9: rowHi[fila>>2] >> ((fila&3)*2)
        MOV A,R4
        ANL A,#03H
        MOV R5,A
        MOV A,R4
        RR A
        RR A
        ANL A,#07H
        ADD A,#ROWHI
        MOV R1,A
        MOV A,@R1
        MOV R3,A
        MOV A,R5
        JZ  HI_DONE
HI_LOOP:
        MOV A,R3
        RR A
        RR A
        MOV R3,A
        DJNZ R5,HI_LOOP
HI_DONE:
        MOV A,R3
        ANL A,#03H
        ORL A,R7
        ANL A,#03H
        SWAP A
        RL A
        ORL A,R4
        MOV R3,A

        MOV A,R4
        ADD A,#0F0H
        JNC ROW_LO
        ADD A,#ROWP2
        MOVP3 A,@A
        JMP ROW_P2
ROW_LO:
        MOV A,#0FCH
ROW_P2:
        OUTL P2,A

        MOV A,R2
        OUTL P1,A
        MOV A,R3
        OUTL BUS,A
        JMP NEXT

        ; ---------- digito ----------
DIGIT:
        MOV R5,A
        SEL RB0
        MOV A,R4
        SEL RB1
        MOV R7,A
        MOV A,R5
        JZ  DIGIT0
        MOV A,R7
        ANL A,#0FH
        JMP DIGIT_LOOKUP
DIGIT0:
        MOV A,R7
        SWAP A
        ANL A,#0FH
DIGIT_LOOKUP:
        ADD A,#FONT_LO
        MOVP3 A,@A
        CPL A
        OUTL P1,A
        MOV A,#80H
        OUTL BUS,A
        MOV A,R5
        JZ  DIGIT_SEL0
        MOV A,#0FEH
        JMP DIGIT_OUT
DIGIT_SEL0:
        MOV A,#0FDH
DIGIT_OUT:
        OUTL P2,A
        JMP NEXT

NEXT:
        INC R0
        MOV A,R0
        ADD A,#0ECH
        JNC NOWRAP
        CLR A
        MOV R0,A
        MOV R1,#FRAME         ; un frame completo cada 20 slots
        MOV A,@R1
        INC A
        MOV @R1,A
NOWRAP:
        MOV A,R6
        RETR

; ============================================================================
; PLACE_ROW: coloca una fila de 3 bits de la pieza en pieceRows
; Entrada: A = patron 0..7, R6 = fila relativa 0..2, R0 = x, R3 = y
; Salida:  A = 0 correcto, A = 1 fuera del tablero
; ============================================================================
        ORG 00B0H
PLACE_ROW:
        MOV R2,A
        JZ  PROW_OK
        MOV A,R3
        ADD A,R6
        MOV R7,A
        ADD A,#0EEH           ; fila - 18
        JC  PROW_FAIL
        MOV A,R0
        MOV R7,A              ; contador de desplazamiento
        MOV A,R2
        MOV R1,#0             ; parte alta
PROW_SH:
        MOV A,R7
        JZ  PROW_SH_DONE
        CLR C
        MOV A,R2
        RLC A
        MOV R2,A
        MOV A,R1
        RLC A
        MOV R1,A
        DEC R7
        JMP PROW_SH
PROW_SH_DONE:
        MOV A,R1
        ANL A,#0FCH           ; solo caben 2 bits en la parte alta
        JNZ PROW_FAIL
        MOV A,R1
        MOV R7,A
        MOV A,R6
        RL A
        ADD A,#PIECE
        MOV R1,A
        MOV A,R2
        MOV @R1,A
        INC R1
        MOV A,R7
        MOV @R1,A
PROW_OK:
        CLR A
        RET
PROW_FAIL:
        MOV A,#1
        RET

; ============================================================================
; GET_HI: devuelve los 2 bits de columnas 8/9 de una fila
; Entrada: A = fila 0..17. Salida: A = valor 0..3
; ============================================================================
        ORG 00E2H
GET_HI:
        MOV R2,A
        RR A
        RR A
        ANL A,#07H
        ADD A,#ROWHI
        MOV R1,A
        MOV A,@R1
        MOV R1,A
        MOV A,R2
        ANL A,#03H
        MOV R7,A
        JZ  GH_DONE
GH_SH:
        MOV A,R1
        RR A
        RR A
        MOV R1,A
        DJNZ R7,GH_SH
GH_DONE:
        MOV A,R1
        ANL A,#03H
        RET

; ============================================================================
; Programa principal (pagina 1)
; ============================================================================
        ORG 0100H
START:
        DIS TCNTI
        DIS I
        MOV A,#0FCH
        OUTL P2,A
        CLR A
        OUTL P1,A
        MOV A,#80H
        OUTL BUS,A

        ; conservar la semilla anterior: el reset no borra la RAM y asi
        ; cada partida nueva empieza con una secuencia distinta
        MOV R1,#SEED
        MOV A,@R1
        MOV R6,A

        ; limpiar RAM 0x08..0x3F
        CLR A
        MOV R0,#08H
        MOV R7,#56
CLR_ALL:
        MOV @R0,A
        INC R0
        DJNZ R7,CLR_ALL

        ; solo el marcador necesita valor inicial; SPAWN fija R0/R3/R5
        ; y el resto de registros se escribe antes de leerse
        MOV R4,A

        ; semilla: timer XOR semilla anterior (variable al encender/resetear)
        CLR A
        MOV T,A
        STRT T
        MOV R7,#0
SEED_DLY:
        DJNZ R7,SEED_DLY
        MOV A,T
        XRL A,R6
        MOV R1,#SEED
        MOV @R1,A

        MOV R1,#GRAVITY
        MOV @R1,#24

        ; timer de barrido: 0,8 ms por slot
        MOV A,#246
        MOV T,A
        STRT T
        EN TCNTI

        CALL SPAWN

; ---------------------------------------------------------------------------
; Bucle principal: un paso por frame (62,5 Hz)
; ---------------------------------------------------------------------------
MAIN:
        MOV R1,#FRAME
        MOV A,@R1
        MOV R7,A
        MOV R1,#LASTFR
        XRL A,@R1
        JZ  MAIN
        MOV A,R7
        MOV @R1,A

        ; gravedad
        MOV R1,#GRAVITY
        MOV A,@R1
        DEC A
        MOV @R1,A
        JNZ READ_BTN
        MOV @R1,#24
        CALL DO_DOWN
        JZ  READ_BTN
        CALL LOCK
        CALL SPAWN

; ---------------------------------------------------------------------------
; Botones: filtro de muestra estable y flancos de pulsacion
; P2.2=izquierda, P2.3=derecha, P2.4=rotar, P2.5=bajar
; ---------------------------------------------------------------------------
READ_BTN:
        IN A,P2
        CPL A
        RR A
        RR A
        ANL A,#0FH
        MOV R7,A
        MOV R1,#LASTRAW
        XRL A,@R1
        JNZ NEW_RAW

        ; guardar la muestra estable
        MOV R1,#TMP5
        MOV A,R7
        MOV @R1,A

        ; flancos de pulsacion: edge = raw & ~prev
        MOV R1,#PREVBTN
        MOV A,@R1
        CPL A
        ANL A,R7
        JZ  UPDATE_PREV
        MOV R1,#TMP3
        MOV @R1,A

        ; izquierda
        MOV R1,#TMP3
        MOV A,@R1
        ANL A,#01H
        JZ  NO_LEFT
        CALL DO_LEFT
NO_LEFT:
        ; derecha
        MOV R1,#TMP3
        MOV A,@R1
        ANL A,#02H
        JZ  NO_RIGHT
        CALL DO_RIGHT
NO_RIGHT:
        ; rotar
        MOV R1,#TMP3
        MOV A,@R1
        ANL A,#04H
        JZ  NO_ROT
        CALL DO_ROT
NO_ROT:
        ; bajar
        MOV R1,#TMP3
        MOV A,@R1
        ANL A,#08H
        JZ  UPDATE_PREV
        CALL DO_DOWN
        JZ  DOWN_OK
        MOV R1,#GRAVITY
        MOV @R1,#1
        JMP UPDATE_PREV
DOWN_OK:
        MOV R1,#GRAVITY
        MOV @R1,#24
UPDATE_PREV:
        MOV R1,#TMP5
        MOV A,@R1
        MOV R1,#PREVBTN
        MOV @R1,A
INPUT_END:
        JMP MAIN

NEW_RAW:
        MOV R1,#LASTRAW
        MOV A,R7
        MOV @R1,A
        JMP MAIN

; ============================================================================
; DO_LEFT / DO_ROT / DO_DOWN (pagina 1)
; ============================================================================
DO_LEFT:
        MOV A,R0
        JZ  DL_NO
        DEC R0
        CALL BUILD
        JZ  DL_CHK
        INC R0
        CALL BUILD
DL_NO:
        MOV A,#1
        RET
DL_CHK:
        CALL COLLIDE
        JZ  DL_OK
        INC R0
        CALL BUILD
        MOV A,#1
        RET
DL_OK:
        CLR A
        RET

DO_ROT:
        MOV A,R5
        ANL A,#0FCH
        MOV R2,A
        MOV A,R5
        ANL A,#03H
        INC A
        ANL A,#03H
        ORL A,R2
        MOV R5,A
        CALL BUILD
        JZ  DROT_CHK
        JMP DROT_UNDO
DROT_CHK:
        CALL COLLIDE
        JZ  DROT_OK
DROT_UNDO:
        MOV A,R5
        ANL A,#0FCH
        MOV R2,A
        MOV A,R5
        ANL A,#03H
        DEC A
        ANL A,#03H
        ORL A,R2
        MOV R5,A
        CALL BUILD
        MOV A,#1
        RET
DROT_OK:
        CLR A
        RET

DO_DOWN:
        INC R3
        CALL BUILD
        JZ  DD_CHK
DD_UNDO:
        DEC R3
        CALL BUILD
        MOV A,#1
        RET
DD_CHK:
        CALL COLLIDE
        JZ  DD_OK
        JMP DD_UNDO
DD_OK:
        CLR A
        RET

; ============================================================================
; BUILD: construye pieceRows para la pieza actual
; Entrada: R5 = tipo*4+rotacion (0..15), R0 = x, R3 = y
; Salida:  A = 0 correcto, A = 1 no cabe
; ============================================================================
        ORG 0200H
BUILD:
        MOV A,R0
        ADD A,#0F6H           ; x - 10
        JC  BUILD_FAIL

        CLR A
        MOV R1,#PIECE
        MOV R7,#6
BUILD_CLR:
        MOV @R1,A
        INC R1
        DJNZ R7,BUILD_CLR

        MOV A,R5
        ADD A,R5              ; offset = 2*(tipo*4+rot)
        MOV R6,A
        MOVP3 A,@A
        MOV R1,#TMP1
        MOV @R1,A
        MOV A,R6
        INC A
        MOVP3 A,@A
        MOV R1,#TMP2
        MOV @R1,A

        ; fila 0: bits 0..2
        MOV R1,#TMP1
        MOV A,@R1
        ANL A,#07H
        MOV R6,#0
        CALL PLACE_ROW
        JNZ BUILD_FAIL

        ; fila 1: bits 3..5
        MOV R1,#TMP1
        MOV A,@R1
        RR A
        RR A
        RR A
        ANL A,#07H
        MOV R6,#1
        CALL PLACE_ROW
        JNZ BUILD_FAIL

        ; fila 2: bits 6..8
        MOV R1,#TMP1
        MOV A,@R1
        RR A
        RR A
        RR A
        RR A
        RR A
        RR A
        ANL A,#03H
        MOV R2,A
        MOV R1,#TMP2
        MOV A,@R1
        ANL A,#01H
        RL A
        RL A
        ORL A,R2
        MOV R6,#2
        CALL PLACE_ROW
        JNZ BUILD_FAIL
        CLR A
        RET
BUILD_FAIL:
        MOV A,#1
        RET

; ============================================================================
; COLLIDE: comprueba pieceRows contra el tablero
; Entrada: R3 = y. Salida: A = 0 libre, A = 1 colision
; ============================================================================
COLLIDE:
        MOV R6,#0
C_LOOP:
        MOV A,R6
        RL A
        ADD A,#PIECE
        MOV R1,A
        MOV A,@R1
        MOV R2,A              ; pieza, columnas 0..7
        INC R1
        MOV A,@R1
        MOV R7,A              ; pieza, columnas 8..9
        MOV A,R2
        ORL A,R7
        JZ  C_NEXT

        MOV A,R3
        ADD A,R6
        MOV R1,#TMP2
        MOV @R1,A             ; fila del tablero
        ADD A,#0EEH
        JC  C_FAIL

        MOV R1,#TMP2
        MOV A,@R1
        ADD A,#ROWLO
        MOV R1,A
        MOV A,@R1
        ANL A,R2
        JNZ C_FAIL

        MOV R1,#TMP2
        MOV A,@R1
        RR A
        RR A
        ANL A,#07H
        ADD A,#ROWHI
        MOV R1,A
        MOV A,@R1
        MOV R2,A
        MOV R1,#TMP2
        MOV A,@R1
        ANL A,#03H
        MOV R1,A
        JZ  C_HI_MASK
C_HI_SH:
        MOV A,R2
        RR A
        RR A
        MOV R2,A
        DJNZ R1,C_HI_SH
C_HI_MASK:
        MOV A,R2
        ANL A,#03H
        ANL A,R7
        JNZ C_FAIL
C_NEXT:
        INC R6
        MOV A,R6
        XRL A,#03H
        JNZ C_LOOP
        CLR A
        RET
C_FAIL:
        MOV A,#1
        RET

; ============================================================================
; LOCK: vuelca la pieza al tablero, borra pieceRows y limpia lineas
; ============================================================================
        ORG 02A1H
LOCK:
        MOV R6,#0
L_ROW:
        MOV A,R6
        RL A
        ADD A,#PIECE
        MOV R1,A
        MOV A,@R1
        MOV R2,A              ; pieza, columnas 0..7
        INC R1
        MOV A,@R1
        MOV R1,#TMP1
        MOV @R1,A             ; pieza, columnas 8..9
        MOV A,R2
        MOV R1,#TMP1
        ORL A,@R1
        JZ  L_NEXT

        MOV A,R3
        ADD A,R6
        MOV R1,#TMP2
        MOV @R1,A

        MOV R1,#TMP2
        MOV A,@R1
        ADD A,#ROWLO
        MOV R1,A
        MOV A,@R1
        ORL A,R2
        MOV @R1,A

        MOV R1,#TMP2
        MOV A,@R1
        CALL GET_HI
        MOV R7,A
        MOV R1,#TMP1
        MOV A,@R1
        ANL A,#03H
        ORL A,R7
        MOV R7,A
        MOV R1,#TMP2
        MOV A,@R1
        CALL SET_HI
L_NEXT:
        INC R6
        MOV A,R6
        XRL A,#03H
        JNZ L_ROW

        CLR A
        MOV R1,#PIECE
        MOV R7,#6
L_CLR:
        MOV @R1,A
        INC R1
        DJNZ R7,L_CLR
        CALL CLEAR_LINES
        RET

; ============================================================================
; DO_RIGHT: intenta mover a la derecha; deshace si no cabe
; ============================================================================
        ORG 02E7H
DO_RIGHT:
        MOV A,R0
        ADD A,#0F7H           ; x - 9
        JC  DR_NO
        INC R0
        CALL BUILD
        JZ  DR_CHK
DR_UNDO:
        DEC R0
        CALL BUILD
DR_NO:
        MOV A,#1
        RET
DR_CHK:
        CALL COLLIDE
        JZ  DR_OK
        JMP DR_UNDO
DR_OK:
        CLR A
        RET

; ============================================================================
; Tablas en pagina 3
; ============================================================================
        ORG 0300H
PIECES:
        DB 0C9H,000H          ; L rot 0
        DB 00FH,000H          ; L rot 1
        DB 026H,001H          ; L rot 2
        DB 0E0H,001H          ; L rot 3
        DB 038H,000H          ; I rot 0
        DB 049H,000H          ; I rot 1 (columna izquierda: alcanza x=0)
        DB 038H,000H          ; I rot 2
        DB 049H,000H          ; I rot 3 (columna izquierda: alcanza x=0)
        DB 0BAH,000H          ; + rot 0
        DB 0BAH,000H          ; + rot 1
        DB 0BAH,000H          ; + rot 2
        DB 0BAH,000H          ; + rot 3
        DB 01BH,000H          ; cuadrado rot 0
        DB 01BH,000H          ; cuadrado rot 1
        DB 01BH,000H          ; cuadrado rot 2
        DB 01BH,000H          ; cuadrado rot 3

        ORG 0320H
FONT:
        DB 03FH,006H,05BH,04FH,066H,06DH,07DH,007H
        DB 07FH,06FH,077H,07CH,039H,05EH,079H,071H

        ORG 0330H
ROWP2_TAB:
        DB 0BCH,07CH

        ORG 0332H
HIMASKS:
        DB 0FCH,0F3H,0CFH,03FH

        ORG 0336H
SPAWNX_TAB:
        DB 003H,003H,003H,004H

; ============================================================================
; CLEAR_LINES: elimina filas completas, desplaza el tablero y suma marcador
; ============================================================================
        ORG 033AH
CLEAR_LINES:
        MOV R6,#17
CL_CHECK:
        MOV A,R6
        ADD A,#ROWLO
        MOV R1,A
        MOV A,@R1
        CPL A
        JNZ CL_NEXT
        MOV A,R6
        CALL GET_HI
        XRL A,#03H
        JNZ CL_NEXT

        INC R4
        MOV A,R4
        JNZ CL_SCORED
        DEC R4                ; saturar en FF, sin dar la vuelta a 00
CL_SCORED:
        MOV A,R6
        JZ  CL_TOP

        MOV R1,#TMP1
        MOV A,R6
        DEC A
        MOV @R1,A
CL_SHIFT:
        ; parte baja: fila TMP1 -> fila TMP1+1
        MOV R1,#TMP1
        MOV A,@R1
        ADD A,#ROWLO
        MOV R1,A
        MOV A,@R1
        MOV R2,A
        MOV R1,#TMP1
        MOV A,@R1
        INC A
        ADD A,#ROWLO
        MOV R1,A
        MOV A,R2
        MOV @R1,A

        ; parte alta: guardar fila+1 y pasar GET_HI(TMP1) a SET_HI(TMP1+1)
        MOV R1,#TMP1
        MOV A,@R1
        INC A
        MOV R1,#TMP2
        MOV @R1,A
        MOV R1,#TMP1
        MOV A,@R1
        CALL GET_HI
        MOV R7,A
        MOV R1,#TMP2
        MOV A,@R1
        CALL SET_HI

        MOV R1,#TMP1
        MOV A,@R1
        JZ  CL_CLEAR0
        DEC A
        MOV @R1,A
        JMP CL_SHIFT

CL_CLEAR0:
        CLR A
        MOV R1,#ROWLO
        MOV @R1,A
        MOV R7,A
        CALL SET_HI
        JMP CL_CHECK

CL_TOP:
        CLR A
        MOV R1,#ROWLO
        MOV @R1,A
        MOV R7,A
        CALL SET_HI
CL_NEXT:
        MOV A,R6
        JZ  CL_DONE
        DEC R6
        JMP CL_CHECK
CL_DONE:
        RET

; ============================================================================
; SPAWN: nueva pieza; fin de juego si no cabe
; ============================================================================
SPAWN:
        MOV R1,#SEED
        MOV A,@R1
        MOV R7,A              ; semilla anterior: guarda el tipo previo
SPAWN_ROLL:
        MOV A,@R1
        MOV R2,A
        ADD A,R2              ; 2*s
        ADD A,R2              ; 3*s
        ADD A,R2              ; 4*s
        ADD A,R2              ; 5*s
        INC A                 ; 5*s+1
        MOV @R1,A
        MOV R2,A              ; semilla nueva
        XRL A,R7
        ANL A,#0C0H           ; mismo tipo que la pieza anterior?
        JZ  SPAWN_ROLL        ; repetir hasta que cambie
        MOV A,R2
        SWAP A
        RR A
        RR A
        ANL A,#03H            ; tipo 0..3 de los bits 6-7
        MOV R5,A
        ADD A,#SPAWNX
        MOVP3 A,@A
        MOV R0,A
        MOV A,R5
        RL A
        RL A
        MOV R5,A
        MOV R3,#0
        MOV R1,#GRAVITY
        MOV @R1,#24
        CALL BUILD
        JNZ GAME_OVER
        CALL COLLIDE
        JNZ GAME_OVER
        RET
GAME_OVER:
        CLR A
        MOV R1,#PIECE
        MOV R7,#6
GO_CLR:
        MOV @R1,A
        INC R1
        DJNZ R7,GO_CLR
GO_HALT:
        JMP GO_HALT

; ============================================================================
; SET_HI: fija los 2 bits de columnas 8/9 de una fila
; Entrada: A = fila 0..17, R7 = valor 0..3
; ============================================================================
SET_HI:
        MOV R1,#TMP4
        MOV @R1,A             ; fila; R1 queda apuntando a TMP4
        MOV A,R7
        ANL A,#03H
        MOV R7,A
        MOV A,@R1
        ANL A,#03H
        MOV R2,A
        JZ  SH_READY
SH_SH:
        MOV A,R7
        RL A
        RL A
        MOV R7,A
        DJNZ R2,SH_SH
SH_READY:
        MOV A,@R1
        ANL A,#03H
        ADD A,#HIMASK
        MOVP3 A,@A
        MOV R2,A
        MOV A,@R1
        RR A
        RR A
        ANL A,#07H
        ADD A,#ROWHI
        MOV R1,A
        MOV A,@R1
        ANL A,R2
        ORL A,R7
        MOV @R1,A
        RET

        END
