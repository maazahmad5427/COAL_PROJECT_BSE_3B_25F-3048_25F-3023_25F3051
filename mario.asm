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

; ==============================================================================
; PROGRAM ENTRY POINT
; ==============================================================================
Start:
    jmp Main

; ==============================================================================
; DATA SECTION (Grouped by Purpose - Module 1)
; ==============================================================================

; --- System & Interrupt State ---
buf_seg         dw 0                ; Segment address of 64KB off-screen buffer
old_int08       dd 0                ; Saved original INT 08h (timer) vector
old_int09       dd 0                ; Saved original INT 09h (keyboard) vector
timer_ticks     dw 0                ; Incremented every 30 Hz timer interrupt
last_tick       dw 0                ; Last processed tick value
sec_counter     db 0                ; Counts 0..29 ticks for 1-second game clock
keys            times 128 db 0      ; Key-state table (1 = held, 0 = released)
prev_p          db 0                ; Edge detection for P key
prev_up         db 0                ; Edge detection for Up arrow
prev_down       db 0                ; Edge detection for Down arrow
prev_enter      db 0                ; Edge detection for Enter key
prev_esc        db 0                ; Edge detection for Esc key

; --- Game State & Menus ---
game_state      db STATE_TITLE      ; Current state machine ID
menu_choice     db 0                ; Title screen selection: 0=START, 1=EXIT
state_timer     dw 0                ; General timer for Dying / LifeLost / Win
win_phase       db 0                ; 0 = sliding down flag pole, 1 = walking to castle
camera_x        dw 0                ; World X of left screen edge (0..640)

; --- Score, Coins, Lives & Clock ---
score_lo        dw 0                ; Low 16 bits of 32-bit score
score_hi        dw 0                ; High 16 bits of 32-bit score
time_bonus      dw 0                ; Calculated time_left * 50 on level win
coins           db 0                ; Coin counter (0..99)
lives           db START_LIVES      ; Remaining lives (0..99)
game_time       dw START_TIME       ; Countdown clock (300..0 seconds)
hurry_blink     db 0                ; Frame counter for <100s hurry blink

; --- Hero (Mario) Data ---
mario_x_fp      dw 0200h            ; World X in 12.4 fixed point (32.0 px)
mario_y_fp      dw 9000h            ; World Y in 8.8 fixed point (144.0 px)
mario_vx        dw 0                ; Horizontal velocity (12.4 signed)
mario_vy        dw 0                ; Vertical velocity (8.8 signed)
mario_hp        db 1                ; 1 = Small Mario, 2 = Super Mario
mario_form      db 0                ; 0 = Small (16x16), 1 = Super (16x32)
mario_facing    db 0                ; 0 = Right, 1 = Left
on_ground       db 1                ; 1 = standing on solid tile, 0 = airborne
invuln_timer    db 0                ; Invulnerability frames remaining (60..0)
stomp_chain     db 0                ; Consecutive stomps in single jump (0..11+)
anim_timer      db 0                ; Frame counter for walking stride animation
pit_death       db 0                ; 1 = died by pit (skip death hop), 0 = normal

; --- Mushroom Power-Up Entity ---
mush_active     db 0                ; 1 = mushroom active on map, 0 = none
mush_x_fp       dw 0                ; World X in 12.4 fixed point
mush_y_fp       dw 0                ; World Y in 8.8 fixed point
mush_vx         dw MUSHROOM_SPD     ; Horizontal velocity (12.4 signed)
mush_vy         dw 0                ; Vertical velocity (8.8 signed)

; --- Popping Coin Animation (when '?' coin block is hit) ---
pop_active      db 0                ; 1 = coin popping out of block
pop_timer       db 0                ; Frames left in pop animation
pop_x           dw 0                ; World X in pixels
pop_y           dw 0                ; World Y in pixels
pop_vy          dw 0                ; Vertical pixel velocity

; --- Enemies Table (8 records x 12 bytes = 96 bytes) ---
; Offsets: +0 type(1B), +1 state(1B), +2 x_fp(2B, 12.4), +4 y_fp(2B, 8.8),
;          +6 vx(2B, 12.4), +8 vy(2B, 8.8), +10 dir(1B), +11 timer(1B)
enemies         times (MAX_ENEMIES * ENEMY_REC_SIZE) db 0

; Initial Enemy Definitions for World 1-1 (4 Goombas, 2 Koopas)
init_enemies:
    db ETYPE_GOOMBA, ESTATE_WAIT
    dw 11 * 16 * 16, 9 * 16 * 256, -GOOMBA_SPD, 0
    db -1, 0

    db ETYPE_GOOMBA, ESTATE_WAIT
    dw 18 * 16 * 16, 9 * 16 * 256, -GOOMBA_SPD, 0
    db -1, 0

    db ETYPE_KOOPA,  ESTATE_WAIT
    dw 27 * 16 * 16, 9 * 16 * 256, -KOOPA_SPD, 0
    db -1, 0

    db ETYPE_GOOMBA, ESTATE_WAIT
    dw 31 * 16 * 16, 9 * 16 * 256, -GOOMBA_SPD, 0
    db -1, 0

    db ETYPE_KOOPA,  ESTATE_WAIT
    dw 43 * 16 * 16, 9 * 16 * 256, -KOOPA_SPD, 0
    db -1, 0

    db ETYPE_GOOMBA, ESTATE_WAIT
    dw 46 * 16 * 16, 9 * 16 * 256, -GOOMBA_SPD, 0
    db -1, 0

    ; Unused slots 7 & 8
    times (2 * ENEMY_REC_SIZE) db 0

; --- Stomp Chain Points Table (Section 5.4: stomps 1..10, 11+ = 1-UP) ---
stomp_table     dw 100, 200, 400, 500, 800, 1000, 2000, 4000, 5000, 8000

; --- State Machine Jump Table (Section 5.12) ---
state_table:
    dw DoStateTitle
    dw DoStatePlaying
    dw DoStatePaused
    dw DoStateDying
    dw DoStateLifeLost
    dw DoStateWinSeq
    dw DoStateLvlDone
    dw DoStateGameOver

; --- HUD & Screen Strings ---
str_title_banner db "S U P E R   M A R I O", 0
str_title_sub    db "E N G I N E", 0
str_start        db "START GAME", 0
str_exit         db "EXIT", 0
str_cursor       db ">", 0
str_controls     db "ARROWS:MOVE  SHIFT:RUN  SPACE:JUMP  P:PAUSE", 0

str_hud_score    db "SCORE", 0
str_hud_coins    db "COINS", 0
str_hud_world    db "WORLD", 0
str_hud_wval     db "1-1", 0
str_hud_time     db "TIME", 0
str_hud_lives    db "LIVES", 0
str_hud_hp       db "HEALTH", 0
str_x            db "x", 0

str_paused       db "P A U S E D", 0
str_resume       db "Press P to resume  |  ESC for Title", 0
str_world11      db "WORLD 1-1", 0
str_lives_left   db "LIVES LEFT", 0

str_lvl_done     db "LEVEL COMPLETE!", 0
str_lc_score     db "SCORE", 0
str_lc_coins     db "COINS", 0
str_lc_time      db "TIME LEFT", 0
str_lc_tmult     db "x 50 =", 0
str_lc_bonus     db "TIME BONUS  +", 0
str_lc_final     db "FINAL SCORE", 0
str_press_ent    db "Press ENTER to continue", 0

str_gameover     db "G A M E   O V E R", 0
str_go_score     db "Final Score:", 0
str_go_coins     db "Coins:", 0
str_go_time      db "Time:", 0
str_go_title     db "Press ENTER for the title", 0

; --- Decorative Cloud & Bush World X Coordinates ---
cloud_xs        dw 48, 224, 416, 608, 784
bush_xs         dw 16, 144, 336, 480, 672

; --- Level Map: 60 Columns x 12 Rows (Section 5.15 & Appendix A.2) ---
orig_map:
; Row 0 (HUD strip)
db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
; Row 1
db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
; Row 2 (Top of Flag Pole at col 55)
db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,12,0,0,0,0
; Row 3 (High '?' coin block at col 12; high coins at cols 44-45)
db 0,0,0,0,0,0,0,0,0,0,0,0,3,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,11,11,0,0,0,0,0,0,0,0,0,12,0,0,0,0
; Row 4 (High coins at cols 29-32)
db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,11,11,11,11,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,12,0,0,0,0
; Row 5 (Coins above Pit 1 cols 20-22 and Pit 2 cols 39-41)
db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,11,11,11,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,11,11,11,0,0,0,0,0,0,0,0,0,0,0,0,0,12,0,0,0,0
; Row 6 (Early Mushroom '?' at col 7; Brick groups; top stair step at col 52)
db 0,0,0,0,0,0,0,4,0,0,2,3,2,2,0,0,0,0,0,0,0,0,0,0,0,2,3,2,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,4,2,2,0,0,0,0,0,10,0,0,12,0,0,0,0
; Row 7 (3-tile Pipe top at cols 33-34; stair col 51-52)
db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,6,7,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,10,10,0,0,12,0,0,0,0
; Row 8 (2-tile Pipe top at cols 15-16; Pipe 2 body; stair cols 50-52; flag bottom)
db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,6,7,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,8,9,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,10,10,10,0,0,12,0,0,0,0
; Row 9 (Ground walking level: pipes, 4 ascending stairs cols 49-52, flag base col 55)
db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,8,9,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,8,9,0,0,0,0,0,0,0,0,0,0,0,0,0,0,10,10,10,10,0,0,10,0,0,0,0
; Row 10 (Ground top layer with two 2-tile pits at cols 20-21 and 39-40)
db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
; Row 11 (Ground bottom layer)
db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

; Working copy of the map (modified during gameplay, restored on ResetLevel)
work_map        times LEVEL_SIZE db 0

; ==============================================================================
; SPRITE & TILE BITMAPS (Original 16x16 and 16x32 Art - Module 4)
; Color 0 = Transparent
; ==============================================================================

; --- Small Mario Standing (16x16) ---
spr_mario_stand:
    db 0,0,0,0,0,4,4,4,4,4,0,0,0,0,0,0
    db 0,0,0,0,4,4,4,4,4,4,4,4,4,0,0,0
    db 0,0,0,0,6,6,6,17,17,6,17,0,0,0,0,0
    db 0,0,0,6,17,6,17,17,17,6,17,17,17,0,0,0
    db 0,0,0,6,17,6,6,17,17,17,6,17,17,17,0,0
    db 0,0,0,6,6,17,17,17,17,6,6,6,6,0,0,0
    db 0,0,0,0,0,17,17,17,17,17,17,17,0,0,0,0
    db 0,0,0,0,4,4,1,4,4,4,0,0,0,0,0,0
    db 0,0,0,4,4,4,1,4,4,1,4,4,4,0,0,0
    db 0,0,4,4,4,4,1,1,1,1,4,4,4,4,0,0
    db 0,0,17,17,4,1,14,1,1,14,1,4,17,17,0,0
    db 0,0,17,17,17,1,1,1,1,1,1,17,17,17,0,0
    db 0,0,17,17,1,1,1,1,1,1,1,1,17,17,0,0
    db 0,0,0,0,1,1,1,0,0,1,1,1,0,0,0,0
    db 0,0,0,6,6,6,0,0,0,0,6,6,6,0,0,0
    db 0,0,6,6,6,6,0,0,0,0,6,6,6,6,0,0

; --- Small Mario Running Stride (16x16) ---
spr_mario_run:
    db 0,0,0,0,0,4,4,4,4,4,0,0,0,0,0,0
    db 0,0,0,0,4,4,4,4,4,4,4,4,4,0,0,0
    db 0,0,0,0,6,6,6,17,17,6,17,0,0,0,0,0
    db 0,0,0,6,17,6,17,17,17,6,17,17,17,0,0,0
    db 0,0,0,6,17,6,6,17,17,17,6,17,17,17,0,0
    db 0,0,0,6,6,17,17,17,17,6,6,6,6,0,0,0
    db 0,0,0,0,0,17,17,17,17,17,17,17,0,0,0,0
    db 0,0,0,4,4,4,1,4,4,1,4,0,0,0,0,0
    db 0,0,4,4,4,4,1,1,1,1,4,4,17,17,0,0
    db 0,17,17,4,4,1,14,1,1,14,1,4,17,17,0,0
    db 0,17,17,0,1,1,1,1,1,1,1,1,0,0,0,0
    db 0,0,0,1,1,1,1,1,1,1,1,1,1,0,0,0
    db 0,0,6,1,1,1,0,0,0,0,1,1,1,6,0,0
    db 0,6,6,6,0,0,0,0,0,0,0,6,6,6,0,0
    db 0,6,6,0,0,0,0,0,0,0,0,0,6,6,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; --- Small Mario Jumping (16x16) ---
spr_mario_jump:
    db 0,0,0,0,0,0,0,0,0,0,0,0,17,17,17,0
    db 0,0,0,0,0,4,4,4,4,4,0,0,17,17,17,0
    db 0,0,0,0,4,4,4,4,4,4,4,4,4,4,0,0
    db 0,0,0,0,6,6,6,17,17,6,17,0,4,4,0,0
    db 0,0,0,6,17,6,17,17,17,6,17,17,17,4,0,0
    db 0,0,0,6,17,6,6,17,17,17,6,17,17,17,0,0
    db 0,0,0,6,6,17,17,17,17,6,6,6,6,0,0,0
    db 0,0,0,0,0,17,17,17,17,17,17,17,0,0,0,0
    db 0,17,17,4,4,4,1,4,4,1,4,4,0,0,0,0
    db 0,17,17,4,4,4,1,1,1,1,1,0,0,0,0,0
    db 0,0,0,0,1,1,14,1,1,14,1,1,1,0,0,0
    db 0,0,0,1,1,1,1,1,1,1,1,1,1,6,0,0
    db 0,0,6,1,1,1,1,0,0,0,1,1,1,6,0,0
    db 0,6,6,6,0,0,0,0,0,0,0,0,6,6,0,0
    db 0,6,6,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; --- Super Mario Standing (16x32) ---
spr_super_stand:
    db 0,0,0,0,0,4,4,4,4,4,4,0,0,0,0,0
    db 0,0,0,0,4,4,4,4,4,4,4,4,4,0,0,0
    db 0,0,0,4,4,4,4,4,4,4,4,4,4,4,0,0
    db 0,0,0,0,6,6,6,17,17,6,17,0,0,0,0,0
    db 0,0,0,6,17,6,17,17,17,6,17,17,17,0,0,0
    db 0,0,0,6,17,6,17,17,17,6,17,17,17,0,0,0
    db 0,0,0,6,17,6,6,17,17,17,6,17,17,17,0,0
    db 0,0,0,6,6,17,17,17,17,6,6,6,6,0,0,0
    db 0,0,0,0,0,17,17,17,17,17,17,17,0,0,0,0
    db 0,0,0,0,0,17,17,17,17,17,17,0,0,0,0,0
    db 0,0,0,0,4,4,4,1,4,4,4,0,0,0,0,0
    db 0,0,0,4,4,4,4,1,4,4,1,4,4,0,0,0
    db 0,0,4,4,4,4,4,1,4,4,1,4,4,4,0,0
    db 0,0,4,4,4,4,4,1,1,1,1,4,4,4,0,0
    db 0,0,4,4,4,4,1,1,1,1,1,1,4,4,0,0
    db 0,0,17,17,4,4,1,14,1,1,14,1,4,17,17,0
    db 0,0,17,17,17,1,1,1,1,1,1,1,17,17,17,0
    db 0,0,17,17,17,1,1,1,1,1,1,1,17,17,17,0
    db 0,0,17,17,0,1,1,1,1,1,1,1,0,17,17,0
    db 0,0,0,0,0,1,1,1,1,1,1,1,0,0,0,0
    db 0,0,0,0,1,1,1,1,1,1,1,1,1,0,0,0
    db 0,0,0,0,1,1,1,1,0,1,1,1,1,0,0,0
    db 0,0,0,0,1,1,1,1,0,1,1,1,1,0,0,0
    db 0,0,0,0,1,1,1,0,0,0,1,1,1,0,0,0
    db 0,0,0,0,1,1,1,0,0,0,1,1,1,0,0,0
    db 0,0,0,0,1,1,1,0,0,0,1,1,1,0,0,0
    db 0,0,0,0,1,1,1,0,0,0,1,1,1,0,0,0
    db 0,0,0,0,6,6,6,0,0,0,6,6,6,0,0,0
    db 0,0,0,6,6,6,6,0,0,0,6,6,6,6,0,0
    db 0,0,6,6,6,6,6,0,0,0,6,6,6,6,6,0
    db 0,0,6,6,6,6,6,0,0,0,6,6,6,6,6,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; --- Super Mario Running Stride (16x32) ---
spr_super_run:
    db 0,0,0,0,0,4,4,4,4,4,4,0,0,0,0,0
    db 0,0,0,0,4,4,4,4,4,4,4,4,4,0,0,0
    db 0,0,0,4,4,4,4,4,4,4,4,4,4,4,0,0
    db 0,0,0,0,6,6,6,17,17,6,17,0,0,0,0,0
    db 0,0,0,6,17,6,17,17,17,6,17,17,17,0,0,0
    db 0,0,0,6,17,6,17,17,17,6,17,17,17,0,0,0
    db 0,0,0,6,17,6,6,17,17,17,6,17,17,17,0,0
    db 0,0,0,6,6,17,17,17,17,6,6,6,6,0,0,0
    db 0,0,0,0,0,17,17,17,17,17,17,17,0,0,0,0
    db 0,0,0,0,0,17,17,17,17,17,17,0,0,0,0,0
    db 0,0,0,0,4,4,4,1,4,4,4,0,0,0,0,0
    db 0,0,0,4,4,4,4,1,4,4,1,4,0,0,0,0
    db 0,0,4,4,4,4,4,1,1,1,1,4,4,0,0,0
    db 0,17,17,4,4,4,1,1,1,1,1,4,17,17,0,0
    db 0,17,17,4,4,1,14,1,1,14,1,4,17,17,0,0
    db 0,17,17,0,1,1,1,1,1,1,1,1,0,0,0,0
    db 0,0,0,0,1,1,1,1,1,1,1,1,0,0,0,0
    db 0,0,0,1,1,1,1,1,1,1,1,1,1,0,0,0
    db 0,0,0,1,1,1,1,1,1,1,1,1,1,0,0,0
    db 0,0,1,1,1,1,1,0,0,1,1,1,1,1,0,0
    db 0,0,1,1,1,1,0,0,0,0,1,1,1,1,0,0
    db 0,1,1,1,1,0,0,0,0,0,0,1,1,1,1,0
    db 0,1,1,1,0,0,0,0,0,0,0,0,1,1,1,0
    db 0,6,6,6,0,0,0,0,0,0,0,0,6,6,6,0
    db 6,6,6,6,0,0,0,0,0,0,0,0,6,6,6,6
    db 6,6,6,0,0,0,0,0,0,0,0,0,0,6,6,6
    db 6,6,0,0,0,0,0,0,0,0,0,0,0,0,6,6
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; --- Super Mario Jumping (16x32) ---
spr_super_jump:
    db 0,0,0,0,0,0,0,0,0,0,0,0,17,17,17,0
    db 0,0,0,0,0,4,4,4,4,4,4,0,17,17,17,0
    db 0,0,0,0,4,4,4,4,4,4,4,4,4,4,0,0
    db 0,0,0,4,4,4,4,4,4,4,4,4,4,4,0,0
    db 0,0,0,0,6,6,6,17,17,6,17,0,4,4,0,0
    db 0,0,0,6,17,6,17,17,17,6,17,17,17,4,0,0
    db 0,0,0,6,17,6,6,17,17,17,6,17,17,17,0,0
    db 0,0,0,6,6,17,17,17,17,6,6,6,6,0,0,0
    db 0,0,0,0,0,17,17,17,17,17,17,17,0,0,0,0
    db 0,0,0,0,0,17,17,17,17,17,17,0,0,0,0,0
    db 0,17,17,4,4,4,4,1,4,4,1,4,4,0,0,0
    db 0,17,17,4,4,4,4,1,4,4,1,4,0,0,0,0
    db 0,17,17,4,4,4,4,1,1,1,1,0,0,0,0,0
    db 0,0,0,0,4,4,1,1,1,1,1,1,0,0,0,0
    db 0,0,0,0,0,1,1,14,1,1,14,1,1,0,0,0
    db 0,0,0,0,1,1,1,1,1,1,1,1,1,1,0,0
    db 0,0,0,0,1,1,1,1,1,1,1,1,1,1,0,0
    db 0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,0
    db 0,0,1,1,1,1,1,0,0,0,1,1,1,1,1,0
    db 0,1,1,1,1,0,0,0,0,0,0,1,1,1,1,0
    db 0,1,1,1,0,0,0,0,0,0,0,0,1,1,1,0
    db 0,6,6,6,0,0,0,0,0,0,0,0,6,6,6,0
    db 6,6,6,6,0,0,0,0,0,0,0,0,6,6,6,6
    db 6,6,6,0,0,0,0,0,0,0,0,0,0,6,6,6
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; --- Goomba Walking (16x16) ---
spr_goomba_walk:
    db 0,0,0,0,0,0,6,6,6,6,0,0,0,0,0,0
    db 0,0,0,0,0,6,6,6,6,6,6,0,0,0,0,0
    db 0,0,0,0,6,6,6,6,6,6,6,6,0,0,0,0
    db 0,0,0,6,6,6,6,6,6,6,6,6,6,0,0,0
    db 0,0,6,6,8,8,6,6,6,6,8,8,6,6,0,0
    db 0,6,6,6,15,8,6,6,6,6,8,15,6,6,6,0
    db 0,6,6,6,15,8,6,6,6,6,8,15,6,6,6,0
    db 0,6,6,6,15,15,6,6,6,6,15,15,6,6,6,0
    db 0,6,6,6,6,6,6,6,6,6,6,6,6,6,6,0
    db 0,0,6,6,6,6,6,6,6,6,6,6,6,6,0,0
    db 0,0,0,0,17,17,17,17,17,17,17,17,0,0,0,0
    db 0,0,0,0,17,17,17,17,17,17,17,17,0,0,0,0
    db 0,0,0,8,8,8,17,17,17,17,8,8,8,0,0,0
    db 0,0,8,8,8,8,8,0,0,8,8,8,8,8,0,0
    db 0,0,8,8,8,8,8,0,0,8,8,8,8,8,0,0
    db 0,0,0,8,8,8,0,0,0,0,8,8,8,0,0,0

; --- Goomba Flattened (16x16) ---
spr_goomba_flat:
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,6,6,6,6,6,6,6,6,6,6,0,0,0
    db 0,6,6,6,15,8,6,6,6,6,8,15,6,6,6,0
    db 0,6,6,6,6,6,6,6,6,6,6,6,6,6,6,0
    db 0,0,0,17,17,17,17,17,17,17,17,17,0,0,0,0
    db 0,0,8,8,8,8,0,0,0,0,8,8,8,8,0,0
    db 0,0,0,8,8,0,0,0,0,0,0,8,8,0,0,0

; --- Koopa Troopa Walking (16x16) ---
spr_koopa_walk:
    db 0,0,0,0,0,14,14,14,0,0,0,0,0,0,0,0
    db 0,0,0,0,14,14,15,8,14,0,0,0,0,0,0,0
    db 0,0,0,0,14,14,15,8,14,0,0,0,0,0,0,0
    db 0,0,0,0,14,14,14,14,14,0,0,0,0,0,0,0
    db 0,0,0,0,0,14,14,14,2,2,2,0,0,0,0,0
    db 0,0,0,0,0,14,14,2,10,10,10,2,0,0,0,0
    db 0,0,0,0,14,14,2,10,15,10,10,10,2,0,0,0
    db 0,0,0,14,14,2,10,10,10,15,10,10,10,2,0,0
    db 0,0,0,0,15,2,10,10,10,10,10,10,10,2,0,0
    db 0,0,0,0,15,15,2,2,2,2,2,2,2,15,0,0
    db 0,0,0,0,0,15,15,15,15,15,15,15,15,0,0,0
    db 0,0,0,0,0,0,14,14,0,0,14,14,0,0,0,0
    db 0,0,0,0,0,14,14,14,0,0,14,14,14,0,0,0
    db 0,0,0,0,14,14,14,0,0,0,14,14,14,0,0,0
    db 0,0,0,14,14,14,14,0,0,14,14,14,14,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; --- Koopa Shell (16x16) ---
spr_koopa_shell:
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,2,2,2,2,2,2,0,0,0,0,0
    db 0,0,0,0,2,10,10,15,15,10,10,2,0,0,0,0
    db 0,0,0,2,10,10,15,10,10,15,10,10,2,0,0,0
    db 0,0,2,10,10,10,10,10,10,10,10,10,10,2,0,0
    db 0,0,2,10,10,10,10,10,10,10,10,10,10,2,0,0
    db 0,0,2,2,2,2,2,2,2,2,2,2,2,2,0,0
    db 0,0,15,15,15,15,15,15,15,15,15,15,15,15,0,0
    db 0,0,15,8,15,15,15,15,15,15,15,15,8,15,0,0
    db 0,0,0,15,15,15,15,15,15,15,15,15,15,0,0,0
    db 0,0,0,0,15,15,15,15,15,15,15,15,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; --- Power-Up Mushroom (16x16) ---
spr_mushroom:
    db 0,0,0,0,0,0,4,4,4,4,0,0,0,0,0,0
    db 0,0,0,0,4,4,4,4,4,4,4,4,0,0,0,0
    db 0,0,0,4,4,15,15,4,4,15,15,4,4,0,0,0
    db 0,0,4,4,15,15,15,15,15,15,15,15,4,4,0,0
    db 0,4,4,4,15,15,15,15,15,15,15,15,4,4,4,0
    db 0,4,15,4,4,15,15,4,4,15,15,4,4,15,4,0
    db 4,15,15,15,4,4,4,4,4,4,4,4,15,15,15,4
    db 4,15,15,15,4,4,4,15,15,4,4,4,15,15,15,4
    db 4,4,15,4,4,4,15,15,15,15,4,4,4,15,4,4
    db 0,4,4,4,4,4,4,15,15,4,4,4,4,4,4,0
    db 0,0,0,0,17,17,17,17,17,17,17,17,0,0,0,0
    db 0,0,0,17,17,8,17,17,17,17,8,17,17,0,0,0
    db 0,0,0,17,17,8,17,17,17,17,8,17,17,0,0,0
    db 0,0,0,17,17,17,17,17,17,17,17,17,17,0,0,0
    db 0,0,0,0,17,17,17,17,17,17,17,17,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; --- Collectible Coin (16x16) ---
spr_coin:
    db 0,0,0,0,0,0,14,14,14,14,0,0,0,0,0,0
    db 0,0,0,0,0,14,15,15,14,14,14,0,0,0,0,0
    db 0,0,0,0,14,15,14,14,14,14,6,14,0,0,0,0
    db 0,0,0,0,14,15,14,6,6,14,6,14,0,0,0,0
    db 0,0,0,0,14,15,14,6,14,14,6,14,0,0,0,0
    db 0,0,0,0,14,15,14,6,14,14,6,14,0,0,0,0
    db 0,0,0,0,14,15,14,6,14,14,6,14,0,0,0,0
    db 0,0,0,0,14,15,14,6,14,14,6,14,0,0,0,0
    db 0,0,0,0,14,15,14,6,14,14,6,14,0,0,0,0
    db 0,0,0,0,14,15,14,6,14,14,6,14,0,0,0,0
    db 0,0,0,0,14,15,14,6,6,14,6,14,0,0,0,0
    db 0,0,0,0,14,14,14,14,14,14,6,14,0,0,0,0
    db 0,0,0,0,0,14,14,14,14,6,14,0,0,0,0,0
    db 0,0,0,0,0,0,14,14,14,14,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; --- HUD Heart Icons (8x8) ---
icon_heart_full:
    db 0,4,4,0,0,4,4,0
    db 4,12,4,4,4,4,4,4
    db 4,12,4,4,4,4,4,4
    db 4,4,4,4,4,4,4,4
    db 0,4,4,4,4,4,4,0
    db 0,0,4,4,4,4,0,0
    db 0,0,0,4,4,0,0,0
    db 0,0,0,0,0,0,0,0

icon_heart_empty:
    db 0,8,8,0,0,8,8,0
    db 8,7,8,8,8,8,8,8
    db 8,8,8,8,8,8,8,8
    db 8,8,8,8,8,8,8,8
    db 0,8,8,8,8,8,8,0
    db 0,0,8,8,8,8,0,0
    db 0,0,0,8,8,0,0,0
    db 0,0,0,0,0,0,0,0

; ==============================================================================
; MAIN INITIALIZATION & STATE MACHINE DISPATCH LOOP
; ==============================================================================
Main:
    cld
    mov ax, cs
    mov ds, ax
    mov ss, ax

    ; Shrink .COM memory block to 64KB (1000h paragraphs) and allocate 64KB frame buffer
    mov bx, 1000h
    mov ah, 4Ah
    int 21h
    mov bx, 1000h
    mov ah, 48h
    int 21h
    jnc .SetBufSeg
    mov ax, cs
    add ax, 1000h                   ; Fallback to free segment directly above .COM
.SetBufSeg:
    mov [buf_seg], ax

    ; Switch to VGA Mode 13h (320x200, 256 colors)
    mov ax, 0013h
    int 10h

    ; Configure custom palette entries (16 = Sky Blue, 17 = Skin Peach, 18 = Stair Tan)
    call SetupPalette

    ; Save & hook INT 09h (Keyboard) and INT 08h (Timer at 30 Hz)
    call InstallInterrupts

    ; Initialize title state
    mov byte [game_state], STATE_TITLE
    mov byte [menu_choice], 0

; --- Main State Machine Loop (Section 5.12) ---
StateMachineLoop:
    xor bx, bx
    mov bl, [game_state]
    cmp bl, STATE_EXIT
    je .ExitNow
    shl bx, 1
    call [state_table + bx]
    jmp StateMachineLoop

.ExitNow:
    call RestoreInterrupts
    mov ax, 0003h                   ; Restore 80x25 VGA Text Mode
    int 10h
    mov ax, 4C00h                   ; Return cleanly to DOS
    int 21h

; ==============================================================================
; MODULE 1 & 2: PALETTE & INTERRUPT SETUP / RESTORATION
; ==============================================================================

SetupPalette:
    push ax
    push dx

    mov dx, 03C8h
    mov al, C_SKY                   ; Start writing at palette index 16
    out dx, al
    inc dx                          ; Port 03C9h (RGB data)

    ; Color 16: NES Sky Blue (R=23, G=37, B=63)
    mov al, 23
    out dx, al
    mov al, 37
    out dx, al
    mov al, 63
    out dx, al

    ; Color 17: Peach Skin (R=63, G=45, B=32)
    mov al, 63
    out dx, al
    mov al, 45
    out dx, al
    mov al, 32
    out dx, al

    ; Color 18: Stair Block Tan (R=54, G=40, B=22)
    mov al, 54
    out dx, al
    mov al, 40
    out dx, al
    mov al, 22
    out dx, al

    pop dx
    pop ax
    ret

InstallInterrupts:
    push ax
    push bx
    push dx
    push es

    ; Save original INT 09h (Keyboard)
    mov ax, 3509h
    int 21h
    mov [old_int09], bx
    mov [old_int09 + 2], es

    ; Save original INT 08h (System Timer)
    mov ax, 3508h
    int 21h
    mov [old_int08], bx
    mov [old_int08 + 2], es

    cli
    ; Install custom INT 09h
    mov dx, KeyboardISR
    mov ax, 2509h
    int 21h

    ; Install custom INT 08h
    mov dx, TimerISR
    mov ax, 2508h
    int 21h

    ; Set PIT Channel 0 to 30 Hz (divisor 39772 = 9B5Ch)
    mov al, 36h                     ; Channel 0, lobyte/hibyte, rate generator
    out 43h, al
    mov ax, PIT_DIVISOR
    out 40h, al
    mov al, ah
    out 40h, al
    sti

    pop es
    pop dx
    pop bx
    pop ax
    ret

RestoreInterrupts:
    push ax
    push dx
    push ds

    cli
    ; Restore PIT Channel 0 to 18.2 Hz (divisor 0 = 65536)
    mov al, 36h
    out 43h, al
    xor al, al
    out 40h, al
    out 40h, al

    ; Restore INT 08h
    lds dx, [cs:old_int08]
    mov ax, 2508h
    int 21h

    ; Restore INT 09h
    lds dx, [cs:old_int09]
    mov ax, 2509h
    int 21h
    sti

    pop ds
    pop dx
    pop ax
    ret

; ==============================================================================
; MODULE 7 & 8: HARDWARE INTERRUPT HANDLERS (INT 09h & INT 08h)
; ==============================================================================

KeyboardISR:
    push ax
    push bx

    in al, 60h                      ; Read scan code from keyboard controller
    cmp al, 0E0h                    ; Extended key prefix?
    je .SendEOI                     ; Ignore E0h; next interrupt carries key code

    mov bl, al
    and bx, 007Fh                   ; Mask bit 7 to get 0..127 scan code index
    test al, 80h                    ; Bit 7 set = key released
    jnz .KeyReleased
    mov byte [cs:keys + bx], 1
    jmp .SendEOI

.KeyReleased:
    mov byte [cs:keys + bx], 0

.SendEOI:
    mov al, 20h                     ; Send End-Of-Interrupt to master PIC
    out 20h, al

    pop bx
    pop ax
    iret

TimerISR:
    inc word [cs:timer_ticks]
    jmp far [cs:old_int08]          ; Chain to original BIOS handler (sends EOI)

WaitNextTick:
    push ax
.WaitLoop:
    hlt                             ; Power-friendly wait for next hardware IRQ
    mov ax, [timer_ticks]
    cmp ax, [last_tick]
    je .WaitLoop
    mov [last_tick], ax
    pop ax
    ret

; ==============================================================================
; MODULE 2 & 5: LOW-LEVEL GRAPHICS & FRAME BUFFER PROCEDURES (STACK PARAMS)
; ==============================================================================

ClearBuffer:
    push bp
    mov bp, sp
    push ax
    push cx
    push di
    push es

    mov es, [buf_seg]
    xor di, di
    mov al, [bp + 4]
    mov ah, al                      ; Duplicate color into AH for word writes
    mov cx, 32000                   ; 64,000 bytes / 2 = 32,000 words
    rep stosw

    pop es
    pop di
    pop cx
    pop ax
    pop bp
    ret 2

FlipBuffer:
    push ax
    push cx
    push si
    push di
    push ds
    push es

    mov ax, 0A000h
    mov es, ax
    mov ds, [cs:buf_seg]
    xor si, si
    xor di, di
    mov cx, 32000
    rep movsw

    pop es
    pop ds
    pop di
    pop si
    pop cx
    pop ax
    ret

PutPixel:
    push bp
    mov bp, sp
    push ax
    push bx
    push di
    push es

    mov ax, [bp + 4]                ; x
    cmp ax, 0
    jge ._tramp_1
    jmp .Done
._tramp_1:
    cmp ax, SCREEN_W
    jl ._tramp_2
    jmp .Done
._tramp_2:

    mov bx, [bp + 6]                ; y
    cmp bx, 0
    jl .Done
    cmp bx, SCREEN_H
    jge .Done

    ; Compute offset = y * 320 + x = (y << 8) + (y << 6) + x
    mov di, bx
    shl di, 8
    shl bx, 6
    add di, bx
    add di, ax

    mov es, [buf_seg]
    mov al, [bp + 8]
    mov [es:di], al

.Done:
    pop es
    pop di
    pop bx
    pop ax
    pop bp
    ret 6

FillRect:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es

    mov ax, [bp + 4]                ; x
    mov bx, [bp + 6]                ; y
    mov cx, [bp + 8]                ; w
    mov dx, [bp + 10]               ; h

    ; Clip left edge (x < 0)
    cmp ax, 0
    jge .ClipRight
    add cx, ax
    xor ax, ax
.ClipRight:
    cmp cx, 0
    jg ._tramp_3
    jmp .Done
._tramp_3:
    mov si, ax
    add si, cx
    cmp si, SCREEN_W
    jle .ClipTop
    mov cx, SCREEN_W
    sub cx, ax
    jg ._tramp_4
    jmp .Done
._tramp_4:

    ; Clip top edge (y < 0)
.ClipTop:
    cmp bx, 0
    jge .ClipBottom
    add dx, bx
    xor bx, bx
.ClipBottom:
    cmp dx, 0
    jg ._tramp_5
    jmp .Done
._tramp_5:
    mov si, bx
    add si, dx
    cmp si, SCREEN_H
    jle .Draw
    mov dx, SCREEN_H
    sub dx, bx
    jle .Done

.Draw:
    ; DI = y * 320 + x
    mov di, bx
    shl di, 8
    shl bx, 6
    add di, bx
    add di, ax

    mov es, [buf_seg]
    mov al, [bp + 12]
.RowLoop:
    push cx
    push di
    rep stosb
    pop di
    pop cx
    add di, SCREEN_W
    dec dx
    jnz .RowLoop

.Done:
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 10

DrawRectOutline:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si

    mov ax, [bp + 4]                ; x
    mov bx, [bp + 6]                ; y
    mov cx, [bp + 8]                ; w
    mov dx, [bp + 10]               ; h
    mov si, [bp + 12]               ; color

    ; Top edge
    push si
    push word 1
    push cx
    push bx
    push ax
    call FillRect

    ; Bottom edge
    push si
    push word 1
    push cx
    push bx
    add word [esp], dx
    dec word [esp]
    push ax
    call FillRect

    ; Left edge
    push si
    push dx
    push word 1
    push bx
    push ax
    call FillRect

    ; Right edge
    push si
    push dx
    push word 1
    push bx
    push ax
    add word [esp], cx
    dec word [esp]
    call FillRect

    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 10

DrawSprite:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es

    mov es, [buf_seg]
    mov si, [bp + 8]                ; Bitmap pointer
    xor dx, dx                      ; Current row (0 .. height-1)

.RowLoop:
    cmp dx, [bp + 10]
    jl .RowActive
    jmp .Done
.RowActive:

    ; Compute screen Y for this row and clip against [0, SCREEN_H)
    mov bx, [bp + 6]
    add bx, dx
    cmp bx, 0
    jge .CheckBottomY
    jmp .NextRow
.CheckBottomY:
    cmp bx, SCREEN_H
    jl .ValidRowY
    jmp .NextRow
.ValidRowY:

    ; Compute destination row base offset = screen_y * 320
    mov di, bx
    shl di, 8
    shl bx, 6
    add di, bx

    xor cx, cx                      ; Current column (0 .. 15)
.ColLoop:
    cmp cx, 16
    jl ._tramp_6
    jmp .NextRow
._tramp_6:

    ; Compute screen X for this pixel and clip against [0, SCREEN_W)
    mov ax, [bp + 4]
    add ax, cx
    cmp ax, 0
    jl .NextCol
    cmp ax, SCREEN_W
    jge .NextCol

    ; Source column = CX (normal) or 15 - CX (mirrored)
    mov bx, cx
    cmp word [bp + 12], 0
    je .FetchPixel
    mov bx, 15
    sub bx, cx

.FetchPixel:
    mov bl, [si + bx]
    cmp bl, C_TRANS                 ; Color 0 is transparent
    je .NextCol

    push di
    add di, ax
    mov [es:di], bl
    pop di

.NextCol:
    inc cx
    jmp .ColLoop

.NextRow:
    add si, 16                      ; Advance bitmap pointer by 16 bytes
    inc dx
    jmp .RowLoop

.Done:
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 10

DrawIcon8x8:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es

    mov es, [buf_seg]
    mov si, [bp + 8]
    mov bx, [bp + 6]
    mov di, bx
    shl di, 8
    shl bx, 6
    add di, bx
    add di, [bp + 4]

    mov dx, 8
.Row:
    xor bx, bx
.Col:
    mov al, [si + bx]
    cmp al, C_TRANS
    je .Skip
    mov [es:di + bx], al
.Skip:
    inc bx
    cmp bx, 8
    jl .Col
    add si, 8
    add di, SCREEN_W
    dec dx
    jnz .Row

    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 6

; ==============================================================================
; MODULE 13: BIOS ROM FONT TEXT & NUMBER RENDERING (STACK PARAMETERS)
; ==============================================================================

DrawChar:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push ds
    push es

    mov ax, [bp + 8]
    xor ah, ah
    shl ax, 3                       ; ASCII * 8 bytes per glyph
    mov si, 0FA6Eh
    add si, ax                      ; F000h:FA6Eh + offset

    mov bx, [bp + 6]
    mov di, bx
    shl di, 8
    shl bx, 6
    add di, bx
    add di, [bp + 4]

    mov cl, [bp + 10]
    mov es, [cs:buf_seg]
    mov ax, 0F000h
    mov ds, ax

    mov dx, 8
.Row:
    lodsb
    mov ah, al
    xor bx, bx
.Bit:
    shl ah, 1
    jnc .Skip
    mov [es:di + bx], cl
.Skip:
    inc bx
    cmp bx, 8
    jl .Bit
    add di, SCREEN_W
    dec dx
    jnz .Row

    pop es
    pop ds
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 8

DrawString:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push si

    mov bx, [bp + 4]                ; Current X
    mov cx, [bp + 6]                ; Y
    mov si, [bp + 8]                ; String pointer

.Loop:
    lodsb
    or al, al
    jz .Done
    xor ah, ah
    push word [bp + 10]             ; color
    push ax                         ; ASCII char
    push cx                         ; y
    push bx                         ; x
    call DrawChar
    add bx, 8
    jmp .Loop

.Done:
    pop si
    pop cx
    pop bx
    pop ax
    pop bp
    ret 8

DrawNumber16:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si

    mov ax, [bp + 8]                ; Value
    mov cx, [bp + 10]               ; Digit count
    mov si, cx
    mov bx, 10

.DivLoop:
    xor dx, dx
    div bx                          ; AX = AX / 10, DX = remainder
    add dl, '0'
    push dx                         ; Push ASCII digit onto stack
    dec cx
    jnz .DivLoop

    mov bx, [bp + 4]                ; Start X
    mov cx, si
.PrintLoop:
    pop ax                          ; Pop digits in most-significant order
    push word [bp + 12]             ; color
    push ax                         ; char
    push word [bp + 6]              ; y
    push bx                         ; x
    call DrawChar
    add bx, 8
    dec cx
    jnz .PrintLoop

    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 10

DrawScore32:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di

    mov ax, [score_lo]
    mov dx, [score_hi]
    mov cx, 6                       ; 6 zero-padded digits
    mov bx, 10

.Div32Loop:
    mov si, ax                      ; Save low word
    mov ax, dx
    xor dx, dx
    div bx                          ; AX = high_q, DX = high_rem
    mov di, ax                      ; Save high_q
    mov ax, si                      ; Restore low word (DX already holds high_rem)
    div bx                          ; AX = low_q, DX = final digit remainder (0..9)
    add dl, '0'
    push dx                         ; Push ASCII digit
    mov dx, di                      ; DX:AX = 32-bit quotient for next iteration
    dec cx
    jnz .Div32Loop

    mov bx, [bp + 4]                ; X
    mov cx, 6
.PrintLoop:
    pop ax
    push word [bp + 8]              ; color
    push ax                         ; char
    push word [bp + 6]              ; y
    push bx                         ; x
    call DrawChar
    add bx, 8
    dec cx
    jnz .PrintLoop

    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 6
; ==============================================================================
; MODULE 3 & 6: LEVEL MAP LOOKUP, RESET & CAMERA SCROLLING
; ==============================================================================

ResetMap:
    push cx
    push si
    push di
    push es

    push ds
    pop es
    mov si, orig_map
    mov di, work_map
    mov cx, LEVEL_SIZE
    rep movsb

    pop es
    pop di
    pop si
    pop cx
    ret

GetTile:
    push bp
    mov bp, sp
    push bx
    push dx

    mov ax, [bp + 4]                ; world_x
    mov bx, [bp + 6]                ; world_y

    cmp bx, 0
    jl .RetSky
    cmp bx, PLAY_BOTTOM
    jge .RetSky
    cmp ax, 0
    jl .RetSolid
    cmp ax, LEVEL_WIDTH_PX
    jge .RetSolid

    shr ax, 4                       ; col = world_x / 16
    shr bx, 4                       ; row = world_y / 16

    ; Offset = row * 60 + col = (row << 6) - (row << 2) + col
    mov dx, bx
    shl bx, 6                       ; row * 64
    shl dx, 2                       ; row * 4
    sub bx, dx                      ; row * 60
    add bx, ax                      ; row * 60 + col
    mov al, [work_map + bx]
    jmp .Done

.RetSky:
    xor al, al
    jmp .Done
.RetSolid:
    mov al, T_GROUND
.Done:
    pop dx
    pop bx
    pop bp
    ret 4

SetTile:
    push bp
    mov bp, sp
    push ax
    push bx
    push dx

    mov ax, [bp + 4]
    mov bx, [bp + 6]
    cmp ax, 0
    jge ._tramp_7
    jmp .Done
._tramp_7:
    cmp ax, LEVEL_WIDTH_PX
    jge .Done
    cmp bx, 0
    jl .Done
    cmp bx, PLAY_BOTTOM
    jge .Done

    shr ax, 4
    shr bx, 4
    mov dx, bx
    shl bx, 6
    shl dx, 2
    sub bx, dx
    add bx, ax
    mov al, [bp + 8]
    mov [work_map + bx], al

.Done:
    pop dx
    pop bx
    pop ax
    pop bp
    ret 6

IsTileSolid:
    cmp al, T_GROUND
    jb .NotSolid
    cmp al, T_STAIR
    ja .NotSolid
    stc
    ret
.NotSolid:
    clc
    ret

UpdateCamera:
    push ax
    push bx

    mov ax, [mario_x_fp]
    sar ax, 4                       ; AX = whole-pixel mario_world_x

    ; Left edge wall: if mario_world_x < camera_x, clamp to camera_x and vx = 0
    cmp ax, [camera_x]
    jge .CheckRightEdge
    mov ax, [camera_x]
    shl ax, 4
    mov [mario_x_fp], ax
    mov word [mario_vx], 0
    jmp .Done

.CheckRightEdge:
    ; Right level boundary: max whole X is LEVEL_WIDTH_PX - 16 = 944
    cmp ax, LEVEL_WIDTH_PX - 16
    jle .CheckScroll
    mov ax, LEVEL_WIDTH_PX - 16
    shl ax, 4
    mov [mario_x_fp], ax
    mov word [mario_vx], 0

.CheckScroll:
    mov ax, [mario_x_fp]
    sar ax, 4                       ; AX = mario_world_x
    mov bx, ax
    sub bx, [camera_x]              ; BX = screen_x = mario_world_x - camera_x
    cmp bx, CAM_FOLLOW_X
    jle .Done

    ; new_camera = mario_world_x - 160
    sub ax, CAM_FOLLOW_X
    cmp ax, MAX_CAMERA_X
    jle .CheckMonotonic
    mov ax, MAX_CAMERA_X

.CheckMonotonic:
    ; Never decrease camera_x
    cmp ax, [camera_x]
    jle .Done
    mov [camera_x], ax

.Done:
    pop bx
    pop ax
    ret

; ==============================================================================
; MODULE 13: SCORING & EXTRA LIFE LOGIC (Section 5.4)
; ==============================================================================

AddScore:
    push bp
    mov bp, sp
    push ax

    mov ax, [bp + 4]
    add [score_lo], ax
    adc word [score_hi], 0

    ; Clamp to 999,999 (000Fh:423Fh)
    cmp word [score_hi], 000Fh
    jb .Done
    ja .Clamp
    cmp word [score_lo], 423Fh
    jbe .Done
.Clamp:
    mov word [score_hi], 000Fh
    mov word [score_lo], 423Fh

.Done:
    pop ax
    pop bp
    ret 2

AwardCoin:
    inc byte [coins]
    cmp byte [coins], 100
    jb .Done
    mov byte [coins], 0
    cmp byte [lives], MAX_LIVES
    jae .Done
    inc byte [lives]
.Done:
    ret

; ==============================================================================
; MODULE 9, 10 & 12: PLAYER PHYSICS, COLLISION & BLOCK TRIGGERS
; ==============================================================================

UpdateMario:
    push ax
    push bx
    push cx
    push dx
    push si

    ; --- 1. Determine Horizontal Max Speed (Walk vs Left Shift Run) ---
    mov cx, MAX_WALK_SPD
    cmp byte [keys + KEY_LSHIFT], 1
    jne .CheckHorizInput
    mov cx, MAX_RUN_SPD

.CheckHorizInput:
    mov al, [keys + KEY_LEFT]
    mov ah, [keys + KEY_RIGHT]
    cmp al, ah
    jne .HasHorizKey
    jmp .ApplyFriction              ; Neither or both pressed -> decelerate
.HasHorizKey:

    cmp ah, 1
    jne .DoAccelLeft
    jmp .AccelRight
.DoAccelLeft:

    ; --- Accelerate Left ---
    mov byte [mario_facing], 1
    mov ax, [mario_vx]
    cmp ax, 0
    jle .AccelLeftNormal
    sub ax, WALK_ACCEL * 2          ; Faster braking when reversing direction
    jmp .ClampLeft
.AccelLeftNormal:
    sub ax, WALK_ACCEL
.ClampLeft:
    neg cx
    cmp ax, cx
    jl ._tramp_8
    jmp .StoreVX
._tramp_8:
    mov ax, cx
    jmp .StoreVX

    ; --- Accelerate Right ---
.AccelRight:
    mov byte [mario_facing], 0
    mov ax, [mario_vx]
    cmp ax, 0
    jge .AccelRightNormal
    add ax, WALK_ACCEL * 2          ; Faster braking when reversing direction
    jmp .ClampRight
.AccelRightNormal:
    add ax, WALK_ACCEL
.ClampRight:
    cmp ax, cx
    jle .StoreVX
    mov ax, cx
    jmp .StoreVX

    ; --- Apply Ground/Air Friction when no direction key held ---
.ApplyFriction:
    mov ax, [mario_vx]
    cmp ax, 0
    je .StoreVX
    jg .FrictionPos
    add ax, FRICTION
    cmp ax, 0
    jl .StoreVX
    xor ax, ax
    jmp .StoreVX
.FrictionPos:
    sub ax, FRICTION
    cmp ax, 0
    jg .StoreVX
    xor ax, ax

.StoreVX:
    mov [mario_vx], ax

    ; --- 2. Jump Start & Variable Jump Height Cut-Off (Section 5.2) ---
    cmp byte [keys + KEY_SPACE], 1
    jne .CheckJumpCutoff
    cmp byte [on_ground], 1
    jne .ApplyGravity
    mov word [mario_vy], JUMP_VEL
    mov byte [on_ground], 0
    jmp .ApplyGravity

.CheckJumpCutoff:
    cmp byte [on_ground], 0
    jne .ApplyGravity
    mov ax, [mario_vy]
    cmp ax, JUMP_CUTOFF
    jge .ApplyGravity
    mov word [mario_vy], JUMP_CUTOFF

.ApplyGravity:
    mov ax, [mario_vy]
    add ax, GRAVITY
    cmp ax, MAX_FALL_SPD
    jle .StoreVY
    mov ax, MAX_FALL_SPD
.StoreVY:
    mov [mario_vy], ax

    ; --- 3. Move Horizontally (X Axis) & Resolve Wall Collisions ---
    mov ax, [mario_vx]
    add [mario_x_fp], ax

    mov ax, [mario_x_fp]
    sar ax, 4                       ; AX = whole-pixel left X
    mov bx, [mario_y_fp]
    mov bl, bh
    xor bh, bh                      ; BX = whole-pixel top Y

    ; Hitbox X is [AX + 2 .. AX + 13], height is 16 (Small) or 32 (Super)
    mov cx, 16
    cmp byte [mario_form], 1
    jne .GotHeightX
    mov cx, 32
.GotHeightX:
    cmp word [mario_vx], 0
    jne .HasHorizMove
    jmp .MoveVertical
.HasHorizMove:
    jl .DoCheckLeftWall
    jmp .CheckRightWall
.DoCheckLeftWall:

    ; Moving Left: test left hitbox edge (AX + 2) at top, middle, and bottom
    mov si, ax
    add si, 2
    push bx
    push si
    call GetTile
    call IsTileSolid
    jnc ._tramp_9
    jmp .HitLeftWall
._tramp_9:

    mov dx, bx
    add dx, cx
    dec dx                          ; y_bottom = top + height - 1
    push dx
    push si
    call GetTile
    call IsTileSolid
    jc .HitLeftWall

    cmp byte [mario_form], 1
    je .CheckLeftMid
    jmp .MoveVertical
.CheckLeftMid:
    mov dx, bx
    add dx, 16
    push dx
    push si
    call GetTile
    call IsTileSolid
    jc .HitLeftWall
    jmp .MoveVertical

.HitLeftWall:
    shr si, 4
    inc si
    shl si, 4
    sub si, 2
    mov ax, si
    shl ax, 4
    mov [mario_x_fp], ax
    mov word [mario_vx], 0
    jmp .MoveVertical

.CheckRightWall:
    ; Moving Right: test right hitbox edge (AX + 13)
    mov si, ax
    add si, 13
    push bx
    push si
    call GetTile
    call IsTileSolid
    jnc ._tramp_10
    jmp .HitRightWall
._tramp_10:

    mov dx, bx
    add dx, cx
    dec dx
    push dx
    push si
    call GetTile
    call IsTileSolid
    jc .HitRightWall

    cmp byte [mario_form], 1
    je .CheckRightMid
    jmp .MoveVertical
.CheckRightMid:
    mov dx, bx
    add dx, 16
    push dx
    push si
    call GetTile
    call IsTileSolid
    jc .HitRightWall
    jmp .MoveVertical

.HitRightWall:
    shr si, 4
    shl si, 4
    sub si, 14
    mov ax, si
    shl ax, 4
    mov [mario_x_fp], ax
    mov word [mario_vx], 0

    ; --- 4. Move Vertically (Y Axis) & Resolve Floor / Ceiling ---
.MoveVertical:
    mov ax, [mario_vy]
    add [mario_y_fp], ax

    mov ax, [mario_x_fp]
    sar ax, 4                       ; AX = whole X
    mov bx, [mario_y_fp]
    mov bl, bh
    xor bh, bh                      ; BX = whole Y

    mov cx, 16
    cmp byte [mario_form], 1
    jne .GotHeightY
    mov cx, 32
.GotHeightY:
    cmp word [mario_vy], 0
    jge .FallingOrGround
    jmp .CheckCeiling
.FallingOrGround:

    ; Falling or standing: test feet at y_feet = BX + height
    mov dx, bx
    add dx, cx
    mov si, ax
    add si, 3                       ; Left foot
    push dx
    push si
    call GetTile
    call IsTileSolid
    jc .LandOnFloor

    mov si, ax
    add si, 12                      ; Right foot
    push dx
    push si
    call GetTile
    call IsTileSolid
    jc .LandOnFloor

    mov byte [on_ground], 0
    jmp .CheckOverlaps

.LandOnFloor:
    shr dx, 4
    shl dx, 4
    sub dx, cx                      ; top_y = floor_y - height
    mov ax, dx
    mov ah, al
    xor al, al
    mov [mario_y_fp], ax
    mov word [mario_vy], 0
    mov byte [on_ground], 1
    mov byte [stomp_chain], 0
    jmp .CheckOverlaps

.CheckCeiling:
    ; Rising: test head at top Y (BX)
    mov si, ax
    add si, 8                       ; Center of Mario's head
    push bx
    push si
    call GetTile
    call IsTileSolid
    jc .HitCeilingBlock

    mov si, ax
    add si, 3
    push bx
    push si
    call GetTile
    call IsTileSolid
    jc .HitCeilingBlock

    mov si, ax
    add si, 12
    push bx
    push si
    call GetTile
    call IsTileSolid
    jc .HitCeilingBlock
    jmp .CheckOverlaps

.HitCeilingBlock:
    push bx
    push si
    call TriggerBlockFromBelow

    mov ax, [mario_y_fp]
    mov al, ah
    xor ah, ah
    shr ax, 4
    inc ax
    shl ax, 4
    mov ah, al
    xor al, al
    mov [mario_y_fp], ax
    mov word [mario_vy], 0

    ; --- 5. Check Collectible Map Coins, Flag Pole & Pit Death ---
.CheckOverlaps:
    mov ax, [mario_x_fp]
    sar ax, 4
    mov bx, [mario_y_fp]
    mov bl, bh
    xor bh, bh

    ; Check Pit Death: top of Mario passes below y >= 192 (Section 5.6)
    cmp bx, PLAY_BOTTOM
    jl .CheckTilesOverlap
    mov byte [pit_death], 1
    call TriggerMarioDeath
    jmp .Done

.CheckTilesOverlap:
    mov si, ax
    add si, 8
    mov dx, bx
    add dx, 8
    push dx
    push si
    call GetTile
    call HandleSpecialTile

    cmp byte [game_state], STATE_PLAYING
    je .StillPlaying
    jmp .Done
.StillPlaying:

    cmp byte [mario_form], 1
    jne .UpdateAnim
    mov dx, bx
    add dx, 24
    push dx
    push si
    call GetTile
    call HandleSpecialTile

.UpdateAnim:
    cmp word [mario_vx], 0
    je .ResetAnim
    inc byte [anim_timer]
    jmp .Done
.ResetAnim:
    mov byte [anim_timer], 0

.Done:
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

TriggerBlockFromBelow:
    push bp
    mov bp, sp
    push ax
    push bx
    push si

    mov si, [bp + 4]                ; hit_world_x
    mov bx, [bp + 6]                ; hit_world_y

    push bx
    push si
    call GetTile

    cmp al, T_BRICK
    je .HitBrick
    cmp al, T_QBLOCK_COIN
    je .HitCoinBlock
    cmp al, T_QBLOCK_MUSH
    jne ._tramp_11
    jmp .HitMushBlock
._tramp_11:
    jmp .Done

.HitBrick:
    cmp byte [mario_hp], 2
    je ._tramp_12
    jmp .Done
._tramp_12:
    push word T_SKY
    push bx
    push si
    call SetTile
    push word 50
    call AddScore
    jmp .Done

.HitCoinBlock:
    push word T_EMPTY
    push bx
    push si
    call SetTile
    push word 200
    call AddScore
    call AwardCoin

    and si, 0FFF0h                  ; Align popping coin to block's tile X
    mov [pop_x], si
    mov ax, bx
    and ax, 0FFF0h
    sub ax, 12
    mov [pop_y], ax
    mov word [pop_vy], -5
    mov byte [pop_timer], 14
    mov byte [pop_active], 1
    jmp .Done

.HitMushBlock:
    push word T_EMPTY
    push bx
    push si
    call SetTile

    and si, 0FFF0h
    mov ax, si
    shl ax, 4
    mov [mush_x_fp], ax

    mov ax, bx
    and ax, 0FFF0h
    sub ax, 16                      ; Spawn directly on top of the hit block
    mov ah, al
    xor al, al
    mov [mush_y_fp], ax
    mov word [mush_vx], MUSHROOM_SPD
    mov word [mush_vy], 0
    mov byte [mush_active], 1

.Done:
    pop si
    pop bx
    pop ax
    pop bp
    ret 4

HandleSpecialTile:
    push ax
    push bx

    cmp al, T_COIN
    je .CollectCoin
    cmp al, T_FLAG
    je .TouchFlagPole
    jmp .Done

.CollectCoin:
    push word T_SKY
    push dx
    push si
    call SetTile
    push word 200
    call AddScore
    call AwardCoin
    jmp .Done

.TouchFlagPole:
    mov ax, [mario_y_fp]
    mov al, ah
    xor ah, ah
    add ax, 15
    cmp byte [mario_form], 1
    jne .GotFeetY
    add ax, 16
.GotFeetY:
    shr ax, 4                       ; Map row of Mario's feet (2..8)
    cmp ax, 3
    jle .Pts5000
    cmp ax, 4
    je .Pts2000
    cmp ax, 5
    je .Pts800
    cmp ax, 7
    jle .Pts400
    mov bx, 100
    jmp .AwardFlag
.Pts5000:
    mov bx, 5000
    jmp .AwardFlag
.Pts2000:
    mov bx, 2000
    jmp .AwardFlag
.Pts800:
    mov bx, 800
    jmp .AwardFlag
.Pts400:
    mov bx, 400

.AwardFlag:
    push bx
    call AddScore

    and si, 0FFF0h
    sub si, 4
    mov ax, si
    shl ax, 4
    mov [mario_x_fp], ax
    mov word [mario_vx], 0
    mov word [mario_vy], 0
    mov byte [win_phase], 0
    mov word [state_timer], 45
    mov byte [game_state], STATE_WIN_SEQ

.Done:
    pop bx
    pop ax
    ret

GrowToSuperMario:
    cmp byte [mario_hp], 2
    je .AlreadySuper
    mov byte [mario_hp], 2
    mov byte [mario_form], 1
    sub word [mario_y_fp], 1000h    ; Move top up by 16.0 pixels (feet fixed)
.AlreadySuper:
    ret

HurtMario:
    cmp byte [invuln_timer], 0
    ja .Done

    cmp byte [mario_hp], 2
    jne .KillSmallMario

    mov byte [mario_hp], 1
    mov byte [mario_form], 0
    add word [mario_y_fp], 1000h
    mov byte [invuln_timer], INVULN_TICKS
    jmp .Done

.KillSmallMario:
    mov byte [pit_death], 0
    call TriggerMarioDeath

.Done:
    ret

TriggerMarioDeath:
    mov byte [mario_hp], 1
    mov byte [mario_form], 0
    mov word [mario_vx], 0
    mov word [state_timer], 45      ; 1.5 seconds death animation
    cmp byte [pit_death], 1
    je .SkipHop
    mov word [mario_vy], 0FB80h     ; Upward hop (-4.5 px/frame)
    jmp .SetState
.SkipHop:
    mov word [mario_vy], 0080h
.SetState:
    mov byte [game_state], STATE_DYING
    ret

; ==============================================================================
; MODULE 11 & 12: ENEMIES, KOOPA SHELLS, MUSHROOM & POPPING COIN UPDATES
; ==============================================================================

UpdateMushroom:
    cmp byte [mush_active], 1
    je .Active
    ret
.Active:
    push ax
    push bx
    push cx
    push dx

    mov ax, [mush_vx]
    add [mush_x_fp], ax

    mov ax, [mush_x_fp]
    sar ax, 4
    mov bx, [mush_y_fp]
    mov bl, bh
    xor bh, bh

    mov dx, [camera_x]
    sub dx, 32
    cmp ax, dx
    jge .CheckWallMush
    jmp .Deactivate
.CheckWallMush:

    cmp word [mush_vx], 0
    jl .CheckLeftWall
    add ax, 15
.CheckLeftWall:
    add bx, 8
    push bx
    push ax
    call GetTile
    call IsTileSolid
    jnc .ApplyMushGrav
    neg word [mush_vx]              ; Turn around at wall

.ApplyMushGrav:
    mov ax, [mush_vy]
    add ax, GRAVITY
    cmp ax, MAX_FALL_SPD
    jle .StoreMushVY
    mov ax, MAX_FALL_SPD
.StoreMushVY:
    mov [mush_vy], ax
    add [mush_y_fp], ax

    mov ax, [mush_x_fp]
    sar ax, 4
    mov bx, [mush_y_fp]
    mov bl, bh
    xor bh, bh

    cmp bx, PLAY_BOTTOM
    jl .CheckFloorMush
    jmp .Deactivate
.CheckFloorMush:

    mov dx, bx
    add dx, 16
    add ax, 8
    push dx
    push ax
    call GetTile
    call IsTileSolid
    jnc .CheckMarioMush

    shr dx, 4
    shl dx, 4
    sub dx, 16
    mov ax, dx
    mov ah, al
    xor al, al
    mov [mush_y_fp], ax
    mov word [mush_vy], 0

.CheckMarioMush:
    mov ax, [mario_x_fp]
    sar ax, 4
    mov bx, [mush_x_fp]
    sar bx, 4
    sub ax, bx
    cmp ax, -14
    jge ._tramp_13
    jmp .Done
._tramp_13:
    cmp ax, 14
    jle ._tramp_14
    jmp .Done
._tramp_14:

    mov ax, [mario_y_fp]
    mov al, ah
    xor ah, ah
    mov cx, 16
    cmp byte [mario_form], 1
    jne .GotMH
    mov cx, 32
.GotMH:
    mov bx, [mush_y_fp]
    mov bl, bh
    xor bh, bh
    mov dx, bx
    add dx, 16
    cmp ax, dx
    jge .Done
    add ax, cx
    cmp ax, bx
    jle .Done

    push word 1000
    call AddScore
    call GrowToSuperMario

.Deactivate:
    mov byte [mush_active], 0

.Done:
    pop dx
    pop cx
    pop bx
    pop ax
    ret

UpdatePopCoin:
    cmp byte [pop_active], 1
    jne .Done
    push ax
    mov ax, [pop_vy]
    add [pop_y], ax
    inc word [pop_vy]
    dec byte [pop_timer]
    jnz .PopExit
    mov byte [pop_active], 0
.PopExit:
    pop ax
.Done:
    ret

UpdateEnemies:
    push ax
    push bx
    push cx
    push dx
    push si
    push di

    mov si, enemies
    mov cx, MAX_ENEMIES

.EnemyLoop:
    cmp byte [si], ETYPE_NONE
    jne .HasEnemy
    jmp .NextEnemy

.HasEnemy:
    mov ax, [si + 2]
    sar ax, 4
    mov bx, [si + 4]
    mov bl, bh
    xor bh, bh

    cmp bx, PLAY_BOTTOM
    jl .CheckLeftDespawn
    mov byte [si], ETYPE_NONE
    jmp .NextEnemy

.CheckLeftDespawn:
    mov dx, [camera_x]
    sub dx, 32
    cmp ax, dx
    jge .CheckWaitState
    mov byte [si], ETYPE_NONE
    jmp .NextEnemy

.CheckWaitState:
    cmp byte [si + 1], ESTATE_WAIT
    jne .CheckFlatState
    mov dx, [camera_x]
    add dx, SCREEN_W + 16
    cmp ax, dx
    jle .ActivateEnemy
    jmp .NextEnemy
.ActivateEnemy:
    mov byte [si + 1], ESTATE_WALK

.CheckFlatState:
    cmp byte [si + 1], ESTATE_FLAT
    jne .UpdateTimers
    dec byte [si + 11]
    jnz .GotoNext
    mov byte [si], ETYPE_NONE
.GotoNext:
    jmp .NextEnemy

.UpdateTimers:
    cmp byte [si + 11], 0
    je .MoveHorizontal
    dec byte [si + 11]

.MoveHorizontal:
    cmp byte [si + 1], ESTATE_SHELL
    jne .DoEnemyMoveX
    jmp .ApplyEnemyGravity
.DoEnemyMoveX:

    mov ax, [si + 6]                ; vx
    add [si + 2], ax

    mov ax, [si + 2]
    sar ax, 4                       ; Whole X
    mov bx, [si + 4]
    mov bl, bh
    xor bh, bh                      ; Whole Y

    mov dx, ax
    cmp byte [si + 10], 1
    jne .WallProbeLeft
    add dx, 15
.WallProbeLeft:
    mov di, bx
    add di, 8
    push di
    push dx
    call GetTile
    call IsTileSolid
    jnc .NoWallHit
    jmp .ReverseEnemy
.NoWallHit:

    cmp byte [si], ETYPE_KOOPA
    je .CheckKoopaWalk
    jmp .ApplyEnemyGravity
.CheckKoopaWalk:
    cmp byte [si + 1], ESTATE_WALK
    je .CheckKoopaEdge
    jmp .ApplyEnemyGravity
.CheckKoopaEdge:

    mov dx, ax
    cmp byte [si + 10], 1
    jne .EdgeProbeLeft
    add dx, 15
.EdgeProbeLeft:
    mov di, bx
    add di, 18                      ; 2 pixels below feet
    push di
    push dx
    call GetTile
    call IsTileSolid
    jc .ApplyEnemyGravity

.ReverseEnemy:
    neg word [si + 6]
    neg byte [si + 10]

.ApplyEnemyGravity:
    mov ax, [si + 8]
    add ax, GRAVITY
    cmp ax, MAX_FALL_SPD
    jle .StoreEnemyVY
    mov ax, MAX_FALL_SPD
.StoreEnemyVY:
    mov [si + 8], ax
    add [si + 4], ax

    mov ax, [si + 2]
    sar ax, 4
    mov bx, [si + 4]
    mov bl, bh
    xor bh, bh

    mov dx, bx
    add dx, 16
    add ax, 8
    push dx
    push ax
    call GetTile
    call IsTileSolid
    jnc .CheckShellKills

    shr dx, 4
    shl dx, 4
    sub dx, 16
    mov ax, dx
    mov ah, al
    xor al, al
    mov [si + 4], ax
    mov word [si + 8], 0

.CheckShellKills:
    cmp byte [si + 1], ESTATE_SLIDE
    jne .CheckMarioCollision
    call CheckSlidingShellHits

.CheckMarioCollision:
    cmp byte [game_state], STATE_PLAYING
    je .DoMarioBox
    jmp .NextEnemy

.DoMarioBox:
    mov ax, [mario_x_fp]
    sar ax, 4
    mov bx, [si + 2]
    sar bx, 4
    sub ax, bx
    cmp ax, -13
    jge .CheckRightOverlap
    jmp .NextEnemy
.CheckRightOverlap:
    cmp ax, 13
    jle .CheckVertOverlap
    jmp .NextEnemy
.CheckVertOverlap:

    mov ax, [mario_y_fp]
    mov al, ah
    xor ah, ah
    mov dx, 16
    cmp byte [mario_form], 1
    jne .GotMarioH
    mov dx, 32
.GotMarioH:
    mov bx, [si + 4]
    mov bl, bh
    xor bh, bh

    mov di, bx
    add di, 16
    cmp ax, di
    jl .CheckFeetOverlap
    jmp .NextEnemy
.CheckFeetOverlap:

    mov di, ax
    add di, dx                      ; DI = mario_y_feet
    cmp di, bx
    jg .HandleTouchEnemy
    jmp .NextEnemy
.HandleTouchEnemy:

    cmp byte [si + 1], ESTATE_SHELL
    jne .TestStompOrHurt
    call KickKoopaShell
    jmp .NextEnemy

.TestStompOrHurt:
    cmp word [mario_vy], 0
    jg .CheckStompHeight
    jmp .SideHitEnemy
.CheckStompHeight:
    mov di, ax
    add di, dx                      ; mario_y_feet
    mov ax, bx
    add ax, 11
    cmp di, ax
    jle .DoStompEnemy
    jmp .SideHitEnemy
.DoStompEnemy:

    ; --- STOMP SUCCEEDED ---
    call AwardStompChainPoints

    mov word [mario_vy], STOMP_BOUNCE
    cmp byte [keys + KEY_SPACE], 1
    jne .CheckStompType
    mov word [mario_vy], STOMP_HIGH

.CheckStompType:
    cmp byte [si], ETYPE_GOOMBA
    jne .StompKoopaOrSlide
    mov byte [si + 1], ESTATE_FLAT
    mov word [si + 6], 0
    mov byte [si + 11], FLAT_TICKS
    jmp .NextEnemy

.StompKoopaOrSlide:
    mov byte [si + 1], ESTATE_SHELL
    mov word [si + 6], 0
    mov byte [si + 11], SHELL_GRACE
    jmp .NextEnemy

.SideHitEnemy:
    cmp byte [si + 1], ESTATE_SLIDE
    jne .ApplyHurt
    cmp byte [si + 11], 0
    ja .NextEnemy
.ApplyHurt:
    call HurtMario

.NextEnemy:
    add si, ENEMY_REC_SIZE
    dec cx
    jz .Done
    jmp .EnemyLoop

.Done:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

KickKoopaShell:
    push ax
    push bx

    mov ax, [mario_x_fp]
    sar ax, 4
    mov bx, [si + 2]
    sar bx, 4

    cmp ax, bx
    jle .KickRight
    mov word [si + 6], -SHELL_SPD
    mov byte [si + 10], -1
    jmp .FinishKick
.KickRight:
    mov word [si + 6], SHELL_SPD
    mov byte [si + 10], 1

.FinishKick:
    mov byte [si + 1], ESTATE_SLIDE
    mov byte [si + 11], SHELL_GRACE
    push word 400
    call AddScore

    pop bx
    pop ax
    ret

CheckSlidingShellHits:
    push ax
    push bx
    push cx
    push dx
    push di

    mov di, enemies
    mov cx, MAX_ENEMIES
.Loop:
    cmp di, si
    jne ._tramp_15
    jmp .Next
._tramp_15:
    cmp byte [di], ETYPE_NONE
    jne ._tramp_16
    jmp .Next
._tramp_16:
    cmp byte [di + 1], ESTATE_WAIT
    jne ._tramp_17
    jmp .Next
._tramp_17:
    cmp byte [di + 1], ESTATE_FLAT
    jne ._tramp_18
    jmp .Next
._tramp_18:

    mov ax, [si + 2]
    sar ax, 4
    mov bx, [di + 2]
    sar bx, 4
    sub ax, bx
    cmp ax, -14
    jge ._tramp_19
    jmp .Next
._tramp_19:
    cmp ax, 14
    jle ._tramp_20
    jmp .Next
._tramp_20:

    mov ax, [si + 4]
    mov al, ah
    xor ah, ah
    mov bx, [di + 4]
    mov bl, bh
    xor bh, bh
    sub ax, bx
    cmp ax, -14
    jl .Next
    cmp ax, 14
    jg .Next

    mov byte [di], ETYPE_NONE
    push word 500
    call AddScore

.Next:
    add di, ENEMY_REC_SIZE
    dec cx
    jz ._tramp_21
    jmp .Loop
._tramp_21:

    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    ret

AwardStompChainPoints:
    push ax
    push bx

    xor bx, bx
    mov bl, [stomp_chain]
    cmp bl, 10
    jae .ExtraLife

    shl bx, 1
    mov ax, [stomp_table + bx]
    push ax
    call AddScore
    inc byte [stomp_chain]
    jmp .Done

.ExtraLife:
    cmp byte [lives], MAX_LIVES
    jae .Done
    inc byte [lives]

.Done:
    pop bx
    pop ax
    ret

; ==============================================================================
; RENDERING ENGINE: WORLD, TILES, DECORATIONS, ENTITIES & HUD
; ==============================================================================

RenderGameplayFrame:
    push ax
    push bx
    push cx
    push dx
    push si
    push di

    ; 1. Fill buffer with Sky Blue
    push word C_SKY
    call ClearBuffer

    ; 2. Draw decorative clouds (half-speed parallax) & bushes
    call DrawDecorations

    ; 3. Draw End-of-Level Castle at column 57 (world x = 912)
    call DrawEndCastle

    ; 4. Draw Popping Coin behind block top if active
    cmp byte [pop_active], 1
    jne .DrawVisibleTiles
    mov ax, [pop_x]
    sub ax, [camera_x]
    cmp ax, -16
    jl .DrawVisibleTiles
    cmp ax, SCREEN_W
    jge .DrawVisibleTiles
    push word 0                     ; flip_x = 0
    push word 16                    ; height = 16
    push word spr_coin
    push word [pop_y]
    push ax
    call DrawSprite

    ; 5. Draw 21 Visible Tile Columns (start_col = camera_x >> 4)
.DrawVisibleTiles:
    mov ax, [camera_x]
    mov si, ax
    shr si, 4                       ; SI = first visible column
    and ax, 15
    neg ax
    mov di, ax                      ; DI = screen_x (-15..0)

    mov cx, 21                      ; 20 visible + 1 partial column
.ColLoop:
    cmp si, LEVEL_COLS
    jl .ColActive
    jmp .DrawEntities
.ColActive:

    mov bx, 1                       ; Start at row 1 (row 0 is HUD)
.RowLoop:
    mov ax, bx
    mov dx, bx
    shl ax, 6
    shl dx, 2
    sub ax, dx                      ; row * 60
    add ax, si
    push bx
    mov bx, ax
    mov al, [work_map + bx]
    pop bx

    cmp al, T_SKY
    je .NextRow

    mov dx, bx
    shl dx, 4                       ; screen_y = row * 16
    xor ah, ah
    push ax                         ; tile_id
    push dx                         ; screen_y
    push di                         ; screen_x
    call DrawTileAt

.NextRow:
    inc bx
    cmp bx, LEVEL_ROWS
    jge ._tramp_22
    jmp .RowLoop
._tramp_22:

    add di, 16
    inc si
    dec cx
    jz .DrawEntities
    jmp .ColLoop

    ; 6. Draw Active Mushroom Power-Up
.DrawEntities:
    cmp byte [mush_active], 1
    je ._tramp_23
    jmp .DrawEnemies
._tramp_23:
    mov ax, [mush_x_fp]
    sar ax, 4
    sub ax, [camera_x]
    cmp ax, -16
    jl .DrawEnemies
    cmp ax, SCREEN_W
    jge .DrawEnemies
    mov bx, [mush_y_fp]
    mov bl, bh
    xor bh, bh
    push word 0
    push word 16
    push word spr_mushroom
    push bx
    push ax
    call DrawSprite

    ; 7. Draw Active Enemies (Goombas, Koopas, Shells)
.DrawEnemies:
    mov si, enemies
    mov cx, MAX_ENEMIES
.EnemyDrawLoop:
    cmp byte [si], ETYPE_NONE
    jne .DrawOneEnemy
    jmp .NextEnemyDraw
.DrawOneEnemy:

    mov ax, [si + 2]
    sar ax, 4
    sub ax, [camera_x]              ; screen_x
    cmp ax, -16
    jge ._tramp_24
    jmp .NextEnemyDraw
._tramp_24:
    cmp ax, SCREEN_W
    jl ._tramp_25
    jmp .NextEnemyDraw
._tramp_25:

    mov bx, [si + 4]
    mov bl, bh
    xor bh, bh                      ; screen_y

    mov dx, spr_goomba_walk
    cmp byte [si], ETYPE_GOOMBA
    jne .SelectKoopaSprite
    cmp byte [si + 1], ESTATE_FLAT
    jne .BlitEnemy
    mov dx, spr_goomba_flat
    jmp .BlitEnemy

.SelectKoopaSprite:
    mov dx, spr_koopa_walk
    cmp byte [si + 1], ESTATE_WALK
    je .BlitEnemy
    mov dx, spr_koopa_shell

.BlitEnemy:
    xor di, di
    cmp byte [si + 10], 1           ; Mirror Koopa when walking right
    jne .DoBlitEnemy
    mov di, 1
.DoBlitEnemy:
    push di                         ; flip_x
    push word 16                    ; height
    push dx                         ; sprite_ptr
    push bx                         ; screen_y
    push ax                         ; screen_x
    call DrawSprite

.NextEnemyDraw:
    add si, ENEMY_REC_SIZE
    dec cx
    jz .AfterEnemies
    jmp .EnemyDrawLoop

    ; 8. Draw Mario (blink on alternate frames if invuln_timer > 0)
.AfterEnemies:
    cmp byte [invuln_timer], 0
    je .DrawMarioNow
    test byte [invuln_timer], 2
    jnz .DrawBottomAndHUD

.DrawMarioNow:
    call DrawMarioSprite

    ; 9. Black bottom border (y = 192..199) and Top 16px HUD Strip
.DrawBottomAndHUD:
    push word C_TRANS
    push word 8
    push word SCREEN_W
    push word PLAY_BOTTOM
    push word 0
    call FillRect

    call DrawHUD

    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

DrawMarioSprite:
    push ax
    push bx
    push cx
    push dx
    push si

    mov ax, [mario_x_fp]
    sar ax, 4
    sub ax, [camera_x]              ; screen_x
    mov bx, [mario_y_fp]
    mov bl, bh
    xor bh, bh                      ; screen_y

    xor cx, cx
    mov cl, [mario_facing]          ; flip_x

    cmp byte [mario_form], 1
    je .SuperSprites

    ; Small Mario (16x16)
    mov dx, 16
    cmp byte [on_ground], 0
    je .SmallJump
    cmp word [mario_vx], 0
    je .SmallStand
    test byte [anim_timer], 4
    jz .SmallStand
    mov si, spr_mario_run
    jmp .BlitMario
.SmallStand:
    mov si, spr_mario_stand
    jmp .BlitMario
.SmallJump:
    mov si, spr_mario_jump
    jmp .BlitMario

    ; Super Mario (16x32)
.SuperSprites:
    mov dx, 32
    cmp byte [on_ground], 0
    je .SuperJump
    cmp word [mario_vx], 0
    je .SuperStand
    test byte [anim_timer], 4
    jz .SuperStand
    mov si, spr_super_run
    jmp .BlitMario
.SuperStand:
    mov si, spr_super_stand
    jmp .BlitMario
.SuperJump:
    mov si, spr_super_jump

.BlitMario:
    push cx                         ; flip_x
    push dx                         ; height
    push si                         ; sprite_ptr
    push bx                         ; screen_y
    push ax                         ; screen_x
    call DrawSprite

    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

DrawTileAt:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx

    mov ax, [bp + 4]                ; screen_x
    mov bx, [bp + 6]                ; screen_y
    mov cx, [bp + 8]                ; tile_id

    cmp cl, T_GROUND
    je .IsGround
    jmp .ChkBrick
.IsGround:
    push word C_LGREEN
    push word 4
    push word 16
    push bx
    push ax
    call FillRect

    push word C_BROWN
    push word 12
    push word 16
    push bx
    add word [esp], 4
    push ax
    call FillRect

    push word C_DGRAY
    push word 2
    push word 2
    push bx
    add word [esp], 7
    push ax
    add word [esp], 4
    call FillRect

    push word C_DGRAY
    push word 2
    push word 2
    push bx
    add word [esp], 11
    push ax
    add word [esp], 11
    call FillRect
    jmp .Done

.ChkBrick:
    cmp cl, T_BRICK
    je .IsBrick
    jmp .ChkQBlock
.IsBrick:
    push word C_BROWN
    push word 16
    push word 16
    push bx
    push ax
    call FillRect
    push word C_DGRAY
    push word 1
    push word 16
    push bx
    add word [esp], 7
    push ax
    call FillRect
    push word C_DGRAY
    push word 1
    push word 16
    push bx
    add word [esp], 15
    push ax
    call FillRect
    push word C_DGRAY
    push word 7
    push word 1
    push bx
    push ax
    add word [esp], 8
    call FillRect
    push word C_DGRAY
    push word 7
    push word 1
    push bx
    add word [esp], 8
    push ax
    add word [esp], 3
    call FillRect
    jmp .Done

.ChkQBlock:
    cmp cl, T_QBLOCK_COIN
    je .DrawQ
    cmp cl, T_QBLOCK_MUSH
    je .DrawQ
    jmp .ChkEmpty
.DrawQ:
    push word C_YELLOW
    push word 16
    push word 16
    push bx
    push ax
    call FillRect
    push word C_BROWN
    push word 16
    push word 16
    push bx
    push ax
    call DrawRectOutline
    push word C_WHITE
    push word '?'
    push bx
    add word [esp], 4
    push ax
    add word [esp], 4
    call DrawChar
    jmp .Done

.ChkEmpty:
    cmp cl, T_EMPTY
    jne .ChkPipe
    push word C_LGRAY
    push word 16
    push word 16
    push bx
    push ax
    call FillRect
    push word C_DGRAY
    push word 16
    push word 16
    push bx
    push ax
    call DrawRectOutline
    jmp .Done

.ChkPipe:
    cmp cl, T_PIPE_TL
    jae ._tramp_26
    jmp .ChkStair
._tramp_26:
    cmp cl, T_PIPE_BR
    jbe ._tramp_27
    jmp .ChkStair
._tramp_27:
    push word C_GREEN
    push word 16
    push word 16
    push bx
    push ax
    call FillRect
    push word C_LGREEN
    push word 16
    push word 4
    push bx
    push ax
    add word [esp], 2
    call FillRect
    cmp cl, T_PIPE_TR
    jbe ._tramp_28
    jmp .Done
._tramp_28:
    push word C_DGRAY
    push word 2
    push word 16
    push bx
    add word [esp], 14
    push ax
    call FillRect
    jmp .Done

.ChkStair:
    cmp cl, T_STAIR
    jne .ChkCoin
    push word C_STAIR
    push word 16
    push word 16
    push bx
    push ax
    call FillRect
    push word C_BROWN
    push word 16
    push word 16
    push bx
    push ax
    call DrawRectOutline
    jmp .Done

.ChkCoin:
    cmp cl, T_COIN
    jne .ChkFlag
    push word 0
    push word 16
    push word spr_coin
    push bx
    push ax
    call DrawSprite
    jmp .Done

.ChkFlag:
    cmp cl, T_FLAG
    je ._tramp_29
    jmp .Done
._tramp_29:
    push word C_GREEN
    push word 16
    push word 2
    push bx
    push ax
    add word [esp], 7
    call FillRect
    cmp bx, 32
    jne .Done
    push word C_LGREEN
    push word 4
    push word 4
    push bx
    push ax
    add word [esp], 6
    call FillRect
    push word C_WHITE
    push word 6
    push word 7
    push bx
    add word [esp], 4
    push ax
    call FillRect

.Done:
    pop cx
    pop bx
    pop ax
    pop bp
    ret 6

DrawDecorations:
    push ax
    push bx
    push cx
    push si

    ; Clouds (half-speed parallax: screen_x = cloud_x - (camera_x >> 1))
    mov bx, [camera_x]
    shr bx, 1
    mov si, cloud_xs
    mov cx, 5
.CloudLoop:
    lodsw
    sub ax, bx
    cmp ax, -32
    jl .NextCloud
    cmp ax, SCREEN_W
    jge .NextCloud
    push word C_WHITE
    push word 8
    push word 24
    push word 36
    push ax
    call FillRect
    push word C_WHITE
    push word 6
    push word 14
    push word 31
    push ax
    add word [esp], 5
    call FillRect
.NextCloud:
    dec cx
    jz ._tramp_30
    jmp .CloudLoop
._tramp_30:

    ; Ground Bushes (1:1 world scroll)
    mov bx, [camera_x]
    mov si, bush_xs
    mov cx, 5
.BushLoop:
    lodsw
    sub ax, bx
    cmp ax, -32
    jl .NextBush
    cmp ax, SCREEN_W
    jge .NextBush
    push word C_LGREEN
    push word 8
    push word 24
    push word 152
    push ax
    call FillRect
    push word C_LGREEN
    push word 5
    push word 12
    push word 148
    push ax
    add word [esp], 6
    call FillRect
.NextBush:
    dec cx
    jz ._tramp_31
    jmp .BushLoop
._tramp_31:

    pop si
    pop cx
    pop bx
    pop ax
    ret

DrawEndCastle:
    push ax
    mov ax, 912
    sub ax, [camera_x]
    cmp ax, -48
    jge ._tramp_32
    jmp .Done
._tramp_32:
    cmp ax, SCREEN_W
    jl ._tramp_33
    jmp .Done
._tramp_33:

    ; Main brick tower (40x48 at y = 112..159)
    push word C_BROWN
    push word 48
    push word 40
    push word 112
    push ax
    call FillRect

    ; Battlements
    push word C_BROWN
    push word 8
    push word 8
    push word 104
    push ax
    call FillRect
    push word C_BROWN
    push word 8
    push word 8
    push word 104
    push ax
    add word [esp], 16
    call FillRect
    push word C_BROWN
    push word 8
    push word 8
    push word 104
    push ax
    add word [esp], 32
    call FillRect

    ; Dark archway door
    push word C_TRANS
    push word 22
    push word 12
    push word 138
    push ax
    add word [esp], 14
    call FillRect

.Done:
    pop ax
    ret

DrawHUD:
    push ax
    push bx

    ; Black HUD background bar (y = 0..15)
    push word C_TRANS
    push word HUD_HEIGHT
    push word SCREEN_W
    push word 0
    push word 0
    call FillRect

    ; --- SCORE (6 zero-padded digits) ---
    push word C_WHITE
    push word str_hud_score
    push word 0
    push word 6
    call DrawString

    push word C_WHITE
    push word 8
    push word 6
    call DrawScore32

    ; --- COINS (x + 2 digits) ---
    push word C_YELLOW
    push word str_hud_coins
    push word 0
    push word 68
    call DrawString

    push word C_WHITE
    push word str_x
    push word 8
    push word 72
    call DrawString

    xor ax, ax
    mov al, [coins]
    push word C_WHITE
    push word 2
    push ax
    push word 8
    push word 80
    call DrawNumber16

    ; --- WORLD 1-1 ---
    push word C_WHITE
    push word str_hud_world
    push word 0
    push word 122
    call DrawString

    push word C_WHITE
    push word str_hud_wval
    push word 8
    push word 130
    call DrawString

    ; --- TIME (3 digits, blinks red when < 100s) ---
    push word C_WHITE
    push word str_hud_time
    push word 0
    push word 174
    call DrawString

    mov bx, C_WHITE
    cmp word [game_time], 100
    jae .DrawTimeDigits
    test byte [hurry_blink], 8
    jz .DrawTimeDigits
    mov bx, C_LRED
.DrawTimeDigits:
    push bx
    push word 3
    push word [game_time]
    push word 8
    push word 178
    call DrawNumber16

    ; --- LIVES (x + 2 digits) ---
    push word C_LGREEN
    push word str_hud_lives
    push word 0
    push word 220
    call DrawString

    push word C_WHITE
    push word str_x
    push word 8
    push word 224
    call DrawString

    xor ax, ax
    mov al, [lives]
    push word C_WHITE
    push word 2
    push ax
    push word 8
    push word 232
    call DrawNumber16

    ; --- HEALTH (Two heart icons: 1 filled for Small, 2 filled for Super) ---
    push word C_LRED
    push word str_hud_hp
    push word 0
    push word 268
    call DrawString

    push word icon_heart_full
    push word 8
    push word 280
    call DrawIcon8x8

    mov ax, icon_heart_empty
    cmp byte [mario_hp], 2
    jne .DrawSecondHeart
    mov ax, icon_heart_full
.DrawSecondHeart:
    push ax
    push word 8
    push word 292
    call DrawIcon8x8

    pop bx
    pop ax
    ret

; ==============================================================================
; MODULE 14 & 15: GAME STATE HANDLERS, RESET & END SEQUENCES
; ==============================================================================

ResetLevel:
    push cx
    push si
    push di
    push es

    call ResetMap

    push ds
    pop es
    mov si, init_enemies
    mov di, enemies
    mov cx, MAX_ENEMIES * ENEMY_REC_SIZE
    rep movsb

    mov word [mario_x_fp], 0200h    ; 32.0 px (12.4 fixed point)
    mov word [mario_y_fp], 9000h    ; 144.0 px (8.8 fixed point)
    mov word [mario_vx], 0
    mov word [mario_vy], 0
    mov byte [mario_hp], 1
    mov byte [mario_form], 0
    mov byte [mario_facing], 0
    mov byte [on_ground], 1
    mov byte [invuln_timer], 0
    mov byte [stomp_chain], 0
    mov byte [pit_death], 0

    mov byte [mush_active], 0
    mov byte [pop_active], 0
    mov word [camera_x], 0
    mov word [game_time], START_TIME
    mov byte [sec_counter], 0

    pop es
    pop di
    pop si
    pop cx
    ret

NewGame:
    mov word [score_lo], 0
    mov word [score_hi], 0
    mov byte [coins], 0
    mov byte [lives], START_LIVES
    call ResetLevel
    ret

DoStateTitle:
    call WaitNextTick

    mov al, [keys + KEY_UP]
    cmp al, [prev_up]
    mov [prev_up], al
    je .CheckDown
    cmp al, 1
    jne .CheckDown
    xor byte [menu_choice], 1

.CheckDown:
    mov al, [keys + KEY_DOWN]
    cmp al, [prev_down]
    mov [prev_down], al
    je .CheckEsc
    cmp al, 1
    jne .CheckEsc
    xor byte [menu_choice], 1

.CheckEsc:
    mov al, [keys + KEY_ESC]
    cmp al, [prev_esc]
    mov [prev_esc], al
    je .CheckEnter
    cmp al, 1
    jne .CheckEnter
    mov byte [game_state], STATE_EXIT
    ret

.CheckEnter:
    mov al, [keys + KEY_ENTER]
    cmp al, [prev_enter]
    mov [prev_enter], al
    je .RenderTitle
    cmp al, 1
    jne .RenderTitle

    cmp byte [menu_choice], 0
    jne .ChooseExit
    call NewGame
    mov byte [game_state], STATE_PLAYING
    ret
.ChooseExit:
    mov byte [game_state], STATE_EXIT
    ret

.RenderTitle:
    push word C_SKY
    call ClearBuffer

    push word C_LGREEN
    push word 4
    push word SCREEN_W
    push word 168
    push word 0
    call FillRect
    push word C_BROWN
    push word 28
    push word SCREEN_W
    push word 172
    push word 0
    call FillRect

    push word C_RED
    push word 42
    push word 240
    push word 24
    push word 40
    call FillRect
    push word C_WHITE
    push word 42
    push word 240
    push word 24
    push word 40
    call DrawRectOutline

    push word C_YELLOW
    push word str_title_banner
    push word 36
    push word 76
    call DrawString

    push word C_WHITE
    push word str_title_sub
    push word 52
    push word 116
    call DrawString

    push word C_TRANS
    push word 54
    push word 148
    push word 84
    push word 86
    call FillRect
    push word C_WHITE
    push word 54
    push word 148
    push word 84
    push word 86
    call DrawRectOutline

    mov ax, C_WHITE
    mov bx, C_YELLOW
    cmp byte [menu_choice], 0
    jne .DrawStartOpt
    xchg ax, bx
.DrawStartOpt:
    push ax
    push word str_start
    push word 96
    push word 124
    call DrawString

    push bx
    push word str_exit
    push word 116
    push word 124
    call DrawString

    mov dx, 96
    cmp byte [menu_choice], 0
    je .DrawCursor
    mov dx, 116
.DrawCursor:
    push word C_YELLOW
    push word str_cursor
    push dx
    push word 106
    call DrawString

    push word 0
    push word 16
    push word spr_mario_stand
    push word 152
    push word 36
    call DrawSprite

    push word 0
    push word 16
    push word spr_goomba_walk
    push word 152
    push word 268
    call DrawSprite

    push word C_YELLOW
    push word str_controls
    push word 190
    push word 4
    call DrawString

    call FlipBuffer
    ret

DoStatePlaying:
    call WaitNextTick

    mov al, [keys + KEY_P]
    cmp al, [prev_p]
    mov [prev_p], al
    je .CheckEscPlay
    cmp al, 1
    jne .CheckEscPlay
    mov byte [game_state], STATE_PAUSED
    ret

.CheckEscPlay:
    mov al, [keys + KEY_ESC]
    cmp al, [prev_esc]
    mov [prev_esc], al
    je .StepPhysics
    cmp al, 1
    jne .StepPhysics
    mov byte [game_state], STATE_TITLE
    ret

.StepPhysics:
    call UpdateMario
    cmp byte [game_state], STATE_PLAYING
    je .AfterMario
    jmp .Done
.AfterMario:

    call UpdateMushroom
    call UpdatePopCoin
    call UpdateEnemies
    cmp byte [game_state], STATE_PLAYING
    je .AfterEnemies
    jmp .Done
.AfterEnemies:

    inc byte [hurry_blink]
    cmp byte [invuln_timer], 0
    je .TickClock
    dec byte [invuln_timer]

.TickClock:
    inc byte [sec_counter]
    cmp byte [sec_counter], FPS_RATE
    jb .StepCamera
    mov byte [sec_counter], 0
    cmp word [game_time], 0
    je .TimeExpired
    dec word [game_time]
    jnz .StepCamera

.TimeExpired:
    mov byte [pit_death], 0
    call TriggerMarioDeath
    ret

.StepCamera:
    call UpdateCamera
    call RenderGameplayFrame
    call FlipBuffer

.Done:
    ret

DoStatePaused:
    call WaitNextTick

    mov al, [keys + KEY_P]
    cmp al, [prev_p]
    mov [prev_p], al
    je .CheckEscPause
    cmp al, 1
    jne .CheckEscPause
    mov byte [game_state], STATE_PLAYING
    ret

.CheckEscPause:
    mov al, [keys + KEY_ESC]
    cmp al, [prev_esc]
    mov [prev_esc], al
    je .RenderPause
    cmp al, 1
    jne .RenderPause
    mov byte [game_state], STATE_TITLE
    ret

.RenderPause:
    call RenderGameplayFrame

    push word C_TRANS
    push word 48
    push word 292
    push word 76
    push word 14
    call FillRect

    push word C_WHITE
    push word 48
    push word 292
    push word 76
    push word 14
    call DrawRectOutline

    push word C_YELLOW
    push word str_paused
    push word 88
    push word 116
    call DrawString

    push word C_WHITE
    push word str_resume
    push word 106
    push word 20
    call DrawString

    call FlipBuffer
    ret

DoStateDying:
    call WaitNextTick

    mov ax, [mario_vy]
    add ax, GRAVITY
    cmp ax, MAX_FALL_SPD
    jle .StoreVY
    mov ax, MAX_FALL_SPD
.StoreVY:
    mov [mario_vy], ax
    add [mario_y_fp], ax

    mov byte [on_ground], 0
    call RenderGameplayFrame
    call FlipBuffer

    dec word [state_timer]
    jnz .Done

    dec byte [lives]
    jz .OutOfLives
    mov word [state_timer], LIFE_LOST_TICKS
    mov byte [game_state], STATE_LIFE_LOST
    ret

.OutOfLives:
    mov byte [game_state], STATE_GAME_OVER
.Done:
    ret

DoStateLifeLost:
    call WaitNextTick

    push word C_TRANS
    call ClearBuffer

    push word C_WHITE
    push word str_world11
    push word 56
    push word 124
    call DrawString

    push word 0
    push word 16
    push word spr_mario_stand
    push word 88
    push word 116
    call DrawSprite

    push word C_WHITE
    push word str_x
    push word 92
    push word 146
    call DrawString

    xor ax, ax
    mov al, [lives]
    push word C_WHITE
    push word 2
    push ax
    push word 92
    push word 164
    call DrawNumber16

    push word C_YELLOW
    push word str_lives_left
    push word 132
    push word 120
    call DrawString

    call FlipBuffer

    dec word [state_timer]
    jnz .Done
    call ResetLevel
    mov byte [game_state], STATE_PLAYING
.Done:
    ret

DoStateWinSeq:
    call WaitNextTick

    cmp byte [win_phase], 0
    je ._tramp_34
    jmp .WalkToCastle
._tramp_34:

    mov bx, [mario_y_fp]
    mov bl, bh
    xor bh, bh
    mov cx, 144
    cmp byte [mario_form], 1
    jne .CheckBaseY
    mov cx, 128
.CheckBaseY:
    cmp bx, cx
    jge .StartCastleWalk
    add word [mario_y_fp], 0200h    ; Slide down at 2 px/frame
    jmp .RenderWinFrame

.StartCastleWalk:
    mov byte [win_phase], 1
    mov byte [on_ground], 1
    mov byte [mario_facing], 0
    mov word [mario_vx], 0010h

.WalkToCastle:
    inc byte [anim_timer]
    add word [mario_x_fp], 0010h    ; Walk right toward castle door (world x = 924)
    mov ax, [mario_x_fp]
    sar ax, 4
    cmp ax, 924
    jl .RenderWinFrame

    mov ax, [game_time]
    mov bx, 50
    mul bx                          ; AX = time_left * 50 (max 300 * 50 = 15000)
    mov [time_bonus], ax
    push ax
    call AddScore

    mov byte [game_state], STATE_LVL_DONE
    ret

.RenderWinFrame:
    call UpdateCamera
    call RenderGameplayFrame
    call FlipBuffer
    ret

DoStateLvlDone:
    call WaitNextTick

    mov al, [keys + KEY_ENTER]
    cmp al, [prev_enter]
    mov [prev_enter], al
    je .RenderLvlDone
    cmp al, 1
    jne .RenderLvlDone
    mov byte [game_state], STATE_TITLE
    ret

.RenderLvlDone:
    push word C_TRANS
    call ClearBuffer

    push word C_YELLOW
    push word 168
    push word 288
    push word 16
    push word 16
    call DrawRectOutline

    push word C_YELLOW
    push word str_lvl_done
    push word 32
    push word 100
    call DrawString

    push word C_WHITE
    push word str_lc_score
    push word 60
    push word 56
    call DrawString

    push word C_WHITE
    push word 60
    push word 168
    call DrawScore32

    push word C_WHITE
    push word str_lc_coins
    push word 78
    push word 56
    call DrawString

    push word C_WHITE
    push word str_x
    push word 78
    push word 168
    call DrawString

    xor ax, ax
    mov al, [coins]
    push word C_WHITE
    push word 2
    push ax
    push word 78
    push word 184
    call DrawNumber16

    push word C_WHITE
    push word str_lc_time
    push word 96
    push word 56
    call DrawString

    push word C_WHITE
    push word 3
    push word [game_time]
    push word 96
    push word 168
    call DrawNumber16

    push word C_WHITE
    push word str_lc_tmult
    push word 96
    push word 200
    call DrawString

    push word C_WHITE
    push word 5
    push word [time_bonus]
    push word 96
    push word 252
    call DrawNumber16

    push word C_WHITE
    push word str_lc_bonus
    push word 114
    push word 56
    call DrawString

    push word C_WHITE
    push word 5
    push word [time_bonus]
    push word 114
    push word 176
    call DrawNumber16

    push word C_YELLOW
    push word str_lc_final
    push word 134
    push word 56
    call DrawString

    push word C_YELLOW
    push word 134
    push word 168
    call DrawScore32

    push word C_LGREEN
    push word str_press_ent
    push word 164
    push word 68
    call DrawString

    call FlipBuffer
    ret

DoStateGameOver:
    call WaitNextTick

    mov al, [keys + KEY_ENTER]
    cmp al, [prev_enter]
    mov [prev_enter], al
    je .RenderGameOver
    cmp al, 1
    jne .RenderGameOver
    mov byte [game_state], STATE_TITLE
    ret

.RenderGameOver:
    push word C_TRANS
    call ClearBuffer

    push word C_RED
    push word 152
    push word 264
    push word 24
    push word 28
    call DrawRectOutline

    push word C_RED
    push word str_gameover
    push word 52
    push word 92
    call DrawString

    push word C_WHITE
    push word str_go_score
    push word 88
    push word 84
    call DrawString

    push word C_WHITE
    push word 88
    push word 188
    call DrawScore32

    push word C_YELLOW
    push word str_go_coins
    push word 110
    push word 84
    call DrawString

    xor ax, ax
    mov al, [coins]
    push word C_YELLOW
    push word 2
    push ax
    push word 110
    push word 140
    call DrawNumber16

    push word C_YELLOW
    push word str_go_time
    push word 110
    push word 180
    call DrawString

    push word C_YELLOW
    push word 3
    push word [game_time]
    push word 110
    push word 228
    call DrawNumber16

    push word C_LGREEN
    push word str_go_title
    push word 148
    push word 60
    call DrawString

    call FlipBuffer
    ret
