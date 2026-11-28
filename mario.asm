; ==============================================================================
; File:        mario.asm
; Project:     SUPER MARIO ENGINE
; Target:      16-bit x86 Real Mode (.COM executable)
; Assembler:   NASM  (nasm mario.asm -o mario.com)
; Emulator:    DOSBox v0.74-3 or later
; ==============================================================================

BITS 16
ORG 100h

; ==============================================================================
; NAMED CONSTANTS (Appendix A)
; ==============================================================================

; --- Display & Tile Grid Constants (A.1) ---
SCREEN_W        EQU 320
SCREEN_H        EQU 200
TILE_SIZE       EQU 16
VIS_COLS        EQU 20
VIS_ROWS        EQU 12
HUD_HEIGHT      EQU 16
PLAY_BOTTOM     EQU 192             ; 12 rows * 16 px (y = 192..199 stays black)
LEVEL_COLS      EQU 60              ; 60 tiles wide (3 screens)
LEVEL_ROWS      EQU 12              ; 12 tiles high
LEVEL_SIZE      EQU 720             ; 60 * 12 bytes
LEVEL_WIDTH_PX  EQU 960             ; 60 * 16 pixels
MAX_CAMERA_X    EQU 640             ; 960 - 320 pixels
CAM_FOLLOW_X    EQU 160             ; Screen midpoint where camera starts scrolling

; --- VGA Mode 13h Palette Indices ---
C_TRANS         EQU 0               ; Transparent color index (also black)
C_BLUE          EQU 1               ; Overalls blue
C_GREEN         EQU 2               ; Pipe / Koopa dark green
C_CYAN          EQU 3               ; Castle / HUD accent
C_RED           EQU 4               ; Mario cap / shirt / heart red
C_MAGENTA       EQU 5
C_BROWN         EQU 6               ; Ground / brick / Goomba brown
C_LGRAY         EQU 7               ; Empty block / light gray
C_DGRAY         EQU 8               ; Mortar / shadow / empty heart
C_LBLUE         EQU 9
C_LGREEN        EQU 10              ; Grass / pipe highlight / hills
C_LCYAN         EQU 11
C_LRED          EQU 12              ; Bright red
C_LMAGENTA      EQU 13
C_YELLOW        EQU 14              ; Coin / '?' block gold
C_WHITE         EQU 15              ; White text / eyes / clouds
C_SKY           EQU 16              ; Custom DAC color 16: NES Sky Blue
C_SKIN          EQU 17              ; Custom DAC color 17: Peach Skin
C_STAIR         EQU 18              ; Custom DAC color 18: Tan Stair Block

; --- Tile Codes (A.2) ---
T_SKY           EQU 0               ; Non-solid sky
T_GROUND        EQU 1               ; Solid ground
T_BRICK         EQU 2               ; Solid brick (breakable by Super Mario)
T_QBLOCK_COIN   EQU 3               ; Solid '?' block containing a coin
T_QBLOCK_MUSH   EQU 4               ; Solid '?' block containing a mushroom
T_EMPTY         EQU 5               ; Solid used/empty block
T_PIPE_TL       EQU 6               ; Solid pipe top-left
T_PIPE_TR       EQU 7               ; Solid pipe top-right
T_PIPE_BL       EQU 8               ; Solid pipe body-left
T_PIPE_BR       EQU 9               ; Solid pipe body-right
T_STAIR         EQU 10              ; Solid stair block
T_COIN          EQU 11              ; Non-solid collectible coin
T_FLAG          EQU 12              ; Non-solid goal flag pole

; --- Keyboard Scan Codes (A.3) ---
KEY_ESC         EQU 01h
KEY_ENTER       EQU 1Ch
KEY_P           EQU 19h
KEY_LSHIFT      EQU 2Ah
KEY_SPACE       EQU 39h
KEY_UP          EQU 48h
KEY_LEFT        EQU 4Bh
KEY_RIGHT       EQU 4Dh
KEY_DOWN        EQU 50h

; --- Game States (Section 5.12) ---
STATE_TITLE     EQU 0
STATE_PLAYING   EQU 1
STATE_PAUSED    EQU 2
STATE_DYING     EQU 3
STATE_LIFE_LOST EQU 4
STATE_WIN_SEQ   EQU 5
STATE_LVL_DONE  EQU 6
STATE_GAME_OVER EQU 7
STATE_EXIT      EQU 8

; --- Game Limits (A.4) ---
START_LIVES     EQU 3
MAX_LIVES       EQU 99
START_TIME      EQU 300
FPS_RATE        EQU 30              ; 30 Hz PIT timer
PIT_DIVISOR     EQU 39772           ; 1193182 / 30 = 39772 (9B5Ch)
INVULN_TICKS    EQU 60              ; 2 seconds at 30 FPS
FLAT_TICKS      EQU 30              ; 1 second at 30 FPS
SHELL_GRACE     EQU 8               ; 8 frames immunity after shell kick
LIFE_LOST_TICKS EQU 60              ; 2 seconds on Life-Lost screen
MAX_ENEMIES     EQU 8               ; 8 enemy slots

; --- Enemy Types & States (Section 5.5) ---
ETYPE_NONE      EQU 0
ETYPE_GOOMBA    EQU 1
ETYPE_KOOPA     EQU 2

ESTATE_WAIT     EQU 0               ; Inactive until within 1 tile of screen
ESTATE_WALK     EQU 1               ; Normal walking
ESTATE_FLAT     EQU 2               ; Flattened Goomba timer
ESTATE_SHELL    EQU 3               ; Stationary Koopa shell
ESTATE_SLIDE    EQU 4               ; Sliding Koopa shell
ENEMY_REC_SIZE  EQU 12              ; Bytes per enemy record

; --- Fixed-Point Physics Constants (12.4 Horizontal, 8.8 Vertical, 30 FPS) ---
WALK_ACCEL      EQU 0002h           ; +0.125 px/frame (12.4 fixed point)
FRICTION        EQU 0001h           ; -0.0625 px/frame (12.4 fixed point)
MAX_WALK_SPD    EQU 0018h           ;  1.5 px/frame (12.4 fixed point)
MAX_RUN_SPD     EQU 0028h           ;  2.5 px/frame (12.4 fixed point)
GRAVITY         EQU 0040h           ; +0.25 px/frame (8.8 fixed point)
JUMP_VEL        EQU 0FA80h          ; -5.5 px/frame (~3.8 tiles high)
JUMP_CUTOFF     EQU 0FE00h          ; -2.0 px/frame when Space released early
MAX_FALL_SPD    EQU 0400h           ;  4.0 px/frame
STOMP_BOUNCE    EQU 0FD00h          ; -3.0 px/frame
STOMP_HIGH      EQU 0FB80h          ; -4.5 px/frame (when Space held)
GOOMBA_SPD      EQU 0008h           ;  0.5 px/frame (12.4 fixed point)
KOOPA_SPD       EQU 000Ch           ;  0.75 px/frame (12.4 fixed point)
SHELL_SPD       EQU 0030h           ;  3.0 px/frame (12.4 fixed point)
MUSHROOM_SPD    EQU 0010h           ;  1.0 px/frame (12.4 fixed point)
