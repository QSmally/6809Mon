
; Steve Wozniak's wozmon ported to the MC6809/HD6309, using the 6800-family of peripherals.
; Monitor runs in EEPROM (32k) from address 0x8000.
; Input buffer is placed at 0x0100 - 0x017F, with some variables at page zero.
; The stack is initialised to the top of RAM (16k), 0x03FF.
;
; Assembled using Vasm oldstyle [http://www.compilers.de/vasm.html].
;
; © 2026 Joey Smalen

; I/O mapping
ACIA_CTRL = $5000
ACIA_DATA = $5001

; a = temporary
; b = lower byte text addr, mode
; x = text addr
; y = temporary counter

h = $0000
l = $0001
xamh = $0002
xaml = $0003
sth = $0004
stl = $0005
xsaveh = $0006
xsavel = $0007

; 0x0100 - 0x017F = buffer

            .org $8000

reset:
                  lds #$03FF                    ; sp = 0x3FF
                  lda #%00000011
                  sta ACIA_CTRL                 ; reset
                  lda #%00010101
                  sta ACIA_CTRL                 ; 16x, 8n1, no interrupts

; runtime entrypoint to Wozmon

wozmon:
                  lda #$1B                      ; begin with escape

not_return:       cmpa #$08                     ; is backspace?
                  beq backspace
                  cmpa #$1B                     ; is escape?
                  beq escape
                  incb                          ; advance text index
                  bpl next_char                 ; next char only if no overflow

escape:           lda #"\\"
                  lbsr echo                     ; print "\"

newline:          lda #$0D
                  lbsr echo                     ; print newline

                  ldb #1                        ; init text index to 1
backspace:        decb                          ; backspace
                  bmi newline                   ; newline if minus/underflow

next_char:        lda #$01                      ; build x address for this char
                  tfr d,x
loop_char:        lda ACIA_CTRL                 ; load status register
                  anda #$01                     ; receive data register full?
                  beq loop_char                 ; no, loop
                  lda ACIA_DATA                 ; load available data
                  sta ,x                        ; append to buffer
                  lbsr echo
                  cmpa #$0D                     ; is return?
                  bne not_return

                  ldx #$00FF                    ; init text index to 0x0100
                  lda #0                        ; XAM mode

set_block:        asla
set_store:        asla
                  tfr a, b                      ; 0 xam, 74 store, b8 blok xam

skip_item:        leax 1,x                      ; advance text index
next_item:        lda ,x                        ; load character
                  cmpa #$0D                     ; is return?
                  beq newline
                  cmpa #"."                     ; is dot?
                  bmi skip_item
                  beq set_block
                  cmpa #":"                     ; is colon?
                  beq set_store
                  cmpa #"R"                     ; is "R"?
                  beq run
                  clr h                         ; clear high
                  clr l                         ; clear low
                  stx xsaveh

next_hex:         lda ,x                        ; load character
                  eora #$30                     ; map to 0-9
                  cmpa #$0A                     ; is digit?
                  bmi digit
                  adda #$89                     ; map A-F to FA-FF
                  cmpa #$FA                     ; is hex letter?
                  bmi exec
digit:            asla                          ; move lower to upper
                  asla
                  asla
                  asla

                  ldy #4                        ; shift count
hex_shift:        asla                          ; carry = MSB
                  rol l                         ; shift in l
                  rol h                         ; shift in h
                  leay -1,y
                  bne hex_shift                 ; shift if not done yet
                  leax 1,x                      ; advance text index
                  bra next_hex

exec:             cmpx xsaveh                   ; escape if no hex characters
                  beq escape

                  bitb #$40                     ; is (block) xam?
                  beq xam

                  lda l
                  sta [sth]                     ; store low digit at store addr
                  inc stl                       ; increment store low addr
                  bne next_item
                  inc sth                       ; increment store high addr
                  bra next_item

run:
                  jmp [xamh]

xam:
                  bitb #$80                     ; is block xam?
                  bne xam_next                  ; yes, skip addr print

                  ldy h                         ; copy addr to
                  sty sth                       ;   store addr
                  sty xamh                      ;   xam addr

praddr:           lda #$0D
                  bsr echo                      ; print newline
                  lda xamh
                  bsr echo_hex_byte             ; print xam upper
                  lda xaml
                  bsr echo_hex_byte             ; print xam lower
                  lda #":"
                  bsr echo                      ; print colon

prdata:           lda #" "
                  bsr echo                      ; print space
                  lda [xamh]                    ; load xam index
                  bsr echo_hex_byte
xam_next:         ldb #0                        ; mode = 0 (xam)
                  lda xaml
                  cmpa l
                  lda xamh
                  sbca h                        ; compare xam with range end
                  lbpl next_item                ; done? next item

                  inc xaml                      ; next xam index
                  bne mod8chk
                  inc xamh

mod8chk:          lda xaml
                  bita #$07                     ; is xam mod of 8?
                  beq praddr                    ; yes, also print address
                  bra prdata                    ; no, only print data

echo_hex_byte:
                  pshs a                        ; save lower
                  asra                          ; move upper to lower
                  asra
                  asra
                  asra
                  bsr echo_hex                  ; print upper
                  puls a                        ; restore lower, print lower

echo_hex:
                  anda #$0F                     ; mask lower nibble
                  ora #"0"                      ; offset by "0"
                  cmpa #$3A                     ; is digit?
                  bmi echo
                  adda #$07                     ; offset by "0" to "A"

echo:
                  sta ACIA_DATA
                  pshs a
acia_busy:        lda ACIA_CTRL                 ; load status register
                  anda #$02                     ; transmit data register empty?
                  beq acia_busy                 ; no, try again
                  puls a
                  rts

            .org $FFF0

                  .word reset
                  .word reset
                  .word reset
                  .word reset
                  .word reset
                  .word reset
                  .word reset
                  .word reset

            .end
