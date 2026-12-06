; ==============================================================================
; Project      SUPER BUNNY ENGINE (EL2003 COAL Semester Project)
; Architecture 16-bit x86 Real Mode (.COM format, ORG 100h)
; Assembler    NASM (nasm -f bin MARIO.ASM -o MARIO.COM)
; Reference    Assembly Language Programming by Belal Hashmi (Chapters 1-9)
; ==============================================================================

[org 0x0100]

   ;25F0823

    jmp main_init 

; PHASE 1 - MODULE 1 PROGRAM SKELETON, CONSTANTS & CONFIGURATION

SCREEN_W        equ 320
SCREEN_H        equ 200
TILE_SIZE       equ 16
MAP_COLS        equ 64   ; 64 tiles wide = 1024 px ( 60 tiles min)
MAP_ROWS        equ 12
MAP_SIZE        equ (MAP_COLS  MAP_ROWS)
WORLD_W         equ (MAP_COLS  TILE_SIZE)
MAX_CAMERA_X    equ (WORLD_W - SCREEN_W) ; 1024 - 320 = 704

; VGA Mode 13h Default Palette Colours (Phase 1 - Module 2)
COL_TRANSPARENT equ 0x00
COL_BLACK       equ 0x00
COL_BLUE_SKY    equ 0x35        ; Morning sky blue
COL_WHITE       equ 0x0F        ; Bunny fur  Text  Flag pole
COL_PINK        equ 0x26        ; Bunny inner ears & nose
COL_RED         equ 0x28        ; Hearts  Eyes  Boots
COL_ORANGE      equ 0x2A        ; Carrots  Tunic
COL_BROWN       equ 0x06        ; Earth  Hedgehog
COL_WOOD_DARK   equ 0x72        ; Crate  Spikes
COL_GREEN       equ 0x02        ; Emerald Log (Pipe)
COL_GREEN_LIGHT equ 0x2F        ; Meadow grass top
COL_YELLOW      equ 0x2C        ; Coins  '' blocks
COL_PURPLE      equ 0x23        ; Beetle shell
COL_CYAN        equ 0x33        ; Beetle trim
COL_GRAY        equ 0x07        ; Stairs
COL_DARK_GRAY   equ 0x08        ; Used block

; Tile Codes (Appendix A.2 - Phase 1 - Module 3)
TILE_SKY        equ 0
TILE_GROUND     equ 1
TILE_BRICK      equ 2
TILE_Q_COIN     equ 3
TILE_Q_MUSH     equ 4
TILE_EMPTY      equ 5
TILE_PIPE_TL    equ 6
TILE_PIPE_TR    equ 7
TILE_PIPE_BL    equ 8
TILE_PIPE_BR    equ 9
TILE_STAIR      equ 10
TILE_COIN       equ 11
TILE_FLAG       equ 12

; Keyboard scan codes (Appendix A.3 - Phase 3 - Module 7)
KEY_ESC         equ 0x01
KEY_ENTER       equ 0x1C
KEY_P           equ 0x19
KEY_LSHIFT      equ 0x2A
KEY_SPACE       equ 0x39
KEY_UP          equ 0x48
KEY_LEFT        equ 0x4B
KEY_RIGHT       equ 0x4D
KEY_DOWN        equ 0x50
KEY_F1          equ 0x3B ;  Set Time = 5s
KEY_F2          equ 0x3C ;  Set Coins = 99

; 8.8 Fixed-Point Physics Constants (Phase 3 - Module 9, 18.2 Hz Timer Speed)
WALK_ACCEL      equ 0x0070
FRICTION        equ 0x0050
MAX_WALK_SPD    equ 0x0380      ; 3.5 pxtick
MAX_RUN_SPD     equ 0x0540      ; 5.25 pxtick
GRAVITY         equ 0x00B8      ; Crisp gravity
JUMP_VEL        equ 0xF580      ; -10.5 pxtick
JUMP_CUTOFF     equ 0xFB80      ; -4.5 pxtick
MAX_FALL_SPD    equ 0x0700      ; +7.0 pxtick
STOMP_BOUNCE    equ 0xF800      ; -8.0 pxtick
HEDGEHOG_SPD    equ 0x0120
BEETLE_SPD      equ 0x01A0
SHELL_SPD       equ 0x0580
CARROT_SPD      equ 0x01C0

; Game States (Section 5.12 - Phase 5 - Module 14)
STATE_TITLE     equ 0
STATE_PLAYING   equ 1
STATE_PAUSED    equ 2
STATE_DYING     equ 3
STATE_LIFELOST  equ 4
STATE_WINSEQ    equ 5
STATE_COMPLETE  equ 6
STATE_GAMEOVER  equ 7
STATE_EXIT      equ 8

; Enemy & Entity Constants (Phase 4 - Module 11)
MAX_ENEMIES     equ 8
ENEMY_NONE      equ 0
ENEMY_HEDGEHOG  equ 1
ENEMY_BEETLE    equ 2
ENEMY_SHELL     equ 3

ESTATE_INACTIVE equ 0
ESTATE_ACTIVE   equ 1
ESTATE_FLAT     equ 2
ESTATE_SLIDING  equ 3

; PHASE 1 - MODULE 1 DATA & VARIABLES LAYOUT

old_kb_isr     dd 0            ; Saved INT 09h vector
old_tmr_isr    dd 0            ; Saved INT 08h vector 
buffer_seg     dw 0            ; Segment address of 64KB off-screen frame buffer

tick_counter   dw 0            ; Incremented by INT 08h (18.2 Hz) 
sec_ticks      db 0            ; Sub-second tick accumulator (0..18) 
key_states     times 128 db 0  ; 1 = pressed, 0 = released 

game_state     db STATE_TITLE  ; Current game state 
menu_choice    db 0            ; 0 = START GAME, 1 = EXIT 
state_timer    dw 0            ; General purpose timer for DyingLifeLostWin 

; Player (Bunny) Data Block (Phase 3 - Module 9)
bunny_x        dw 32           ; World X whole pixels (0..1008)
bunny_sub_x    db 0            ; World X fractional byte (0..255)
bunny_y        dw 144          ; World Y whole pixels (144 = feet at 160 on Row 10)
bunny_sub_y    db 0            ; World Y fractional byte (0..255)
bunny_vx       dw 0            ; 8.8 fixed-point horizontal velocity
bunny_vy       dw 0            ; 8.8 fixed-point vertical velocity
bunny_on_gnd   db 1
bunny_dir      db 0            ; 0 = Right, 1 = Left
bunny_form     db 1            ; 1 = Small Bunny (16x16), 2 = Big Bunny (16x32)
bunny_hp       db 1            ; 1 or 2
bunny_invuln   dw 0            ;;Invulnerability frames (~36 ticks = 2s)
stomp_chain    db 0            ; Consecutive stomps in single jump
space_locked   db 0            ;;Prevent holding space for auto-bhop
p_key_locked   db 0            ; Debounce P key

; Camera & HUD Data (Phase 2 - Module 6 & Phase 4 - Module 13)
camera_x       dw 0            ; Whole pixel camera X (0..MAX_CAMERA_X)
score_low      dw 0            ; 32-bit score low word (Ch. 4 ADDADC)
score_high     dw 0            ; 32-bit score high word
coins_count    db 0            ; 0..99
lives_count    db 3            ; 0..99
time_left      dw 300          ; 300 down to 0

; Stomp Chain Points Table (Section 5.4 - Phase 4 - Module 11)
stomp_table    dw 100, 200, 400, 500, 800, 1000, 2000, 4000, 5000, 8000

; Golden Carrot Power-Up Entity (Phase 4 - Module 12)
carrot_active  db 0
carrot_x       dw 0
carrot_sub_x   db 0
carrot_y       dw 0
carrot_sub_y   db 0
carrot_vx      dw CARROT_SPD
carrot_vy      dw 0

; Enemy Table (8 records x 14 bytes = 112 bytes - Phase 4 - Module 11)
ENEMY_REC_SIZE  equ 14
enemy_table    times (MAX_ENEMIES  ENEMY_REC_SIZE) db 0

; Initial Enemy Spawns (Type, Map Column, Map Row)
initial_enemies
    db ENEMY_HEDGEHOG, 19, 9
    db ENEMY_HEDGEHOG, 29, 9
    db ENEMY_BEETLE,   35, 9
    db ENEMY_HEDGEHOG, 45, 9
    db ENEMY_BEETLE,   49, 9
    db ENEMY_NONE,      0, 0;
    db ENEMY_NONE,      0, 0;
    db ENEMY_NONE,      0, 0;

; Jump Table for Game State Machine (Phase 5 - Module 14)
state_jump_table
    dw state_title_proc
    dw state_playing_proc
    dw state_paused_proc
    dw state_dying_proc
    dw state_lifelost_proc
    dw state_winseq_proc
    dw state_complete_proc
    dw state_gameover_proc


; PHASE 1 - MODULE 3 LEVEL MAP DATA (64 cols x 12 rows = 768 bytes, Two Copies)

;building map harcoded,

original_map
; Row 0 (64 cols) Reserved for HUD (all sky)
times 64 db 0

; Row 1 (64 cols) Sky
times 64 db 0

; Row 2 (64 cols) Goal Flag Pole Top (col 59)
times 59 db 0
db 12, 0, 0, 0, 0

; Row 3 (64 cols) High coins & Goal Pole
times 14 db 0
db 11, 11, 11   ; cols 14..16 (3)
times 42 db 0     ; cols 17..58 (42)
db 12, 0, 0, 0, 0  ; cols 59..63 (5)

; Row 4 (64 cols) High platform & Goal Pole
times 13 db 0     ; cols 0..12 (13)
db 2, 3, 2, 3, 2    ; cols 13..17 (5)
times 22 db 0    ; cols 18..39 (22)
db 11, 11, 11   ; cols 40..42 (3)
times 16 db 0     ; cols 43..58 (16)
db 12, 0, 0, 0, 0   ; cols 59..63 (5)

; Row 5 (64 cols) Stairs step 4 & Goal Pole
times 54 db 0        ; cols 0..53 (54)
db 10, 10            ; cols 54..55 (2)
times 3 db 0         ; cols 56..58 (3)
db 12, 0, 0, 0, 0    ; cols 59..63 (5)

; Row 6 (64 cols) Crate & '' blocks (3=Coin, 4=Golden Carrot) + Stairs step 3
times 6 db 0                    ; cols 0..5 (6)
db 3, 2, 4, 2, 3   ; cols 6..10 (5) First Golden Carrot at col 8
times 21 db 0                   ; cols 11..31 (21)
db 2, 4, 2, 3   ; cols 32..35 (4) Second Golden Carrot at col 33
times 17 db 0                   ; cols 36..52 (17)
db 10, 10, 10                   ; cols 53..55 (3)
times 3 db 0                    ; cols 56..58 (3)
db 12, 0, 0, 0, 0               ; cols 59..63 (5)

; Row 7 (64 cols) Tall Log Top (cols 26-27), Coins over Pit 2, Stairs step 2
times 26 db 0                   ; cols 0..25 (26)
db 6, 7         ; cols 26..27 (2) Tall Emerald Log Top
times 12 db 0                   ; cols 28..39 (12)
db 11, 11         ; cols 40..41 (2) Coins over Pit 2
times 10 db 0                   ; cols 42..51 (10)
db 10, 10, 10, 10               ; cols 52..55 (4)
times 3 db 0                    ; cols 56..58 (3)
db 12, 0, 0, 0, 0               ; cols 59..63 (5)

; Row 8 (64 cols) Short Log Top (cols 16-17), Coins over Pit 1, Tall Log Body, Stairs step 1
times 16 db 0                   ; cols 0..15 (16)
db 6, 7         ; cols 16..17 (2) Short Emerald Log Top
times 3 db 0                    ; cols 18..20 (3)
db 11, 11         ; cols 21..22 (2) Coins over Pit 1
times 3 db 0                    ; cols 23..25 (3)
db 8, 9          ; cols 26..27 (2) Tall Log Middle
times 23 db 0                   ; cols 28..50 (23)
db 10, 10, 10, 10, 10           ; cols 51..55 (5)
times 3 db 0                    ; cols 56..58 (3)
db 12, 0, 0, 0, 0               ; cols 59..63 (5)

; Row 9 (64 cols) Walking Row (Clear starting runway cols 0..15)
times 16 db 0                   ; cols 0..15 (16)
db 8, 9           ; cols 16..17 (2) Short Log Base
times 8 db 0                    ; cols 18..25 (8)
db 8, 9            ; cols 26..27 (2) Tall Log Base
times 31 db 0                   ; cols 28..58 (31)
db 10           ; col 59 (1) Flag Base Block
times 4 db 0                    ; cols 60..63 (4)

; Row 10 (64 cols) Grassy Ground (Pit 1 at cols 21-22, Pit 2 at cols 40-41)
times 21 db 1                   ; cols 0..20 (21)
db 0, 0                         ; cols 21..22 (2)
times 17 db 1                   ; cols 23..39 (17)
db 0, 0                         ; cols 40..41 (2)
times 22 db 1                   ; cols 42..63 (22)

; Row 11 (64 cols) Deep Ground (matches Row 10)
times 21 db 1                   ; cols 0..20 (21)
db 0, 0                         ; cols 21..22 (2)
times 17 db 1                   ; cols 23..39 (17)
db 0, 0                         ; cols 40..41 (2)
times 22 db 1                   ; cols 42..63 (22)

working_map    times MAP_SIZE db 0


; PHASE 2 - MODULE 4 ORIGINAL BITMAP SPRITES & UI STRINGS

; Small Bunny Sprite (16x16)
spr_small_bunny
    db 0,0,0,0,0x0F,0x0F,0,0,0,0x0F,0x0F,0,0,0,0,0
    db 0,0,0,0,0x0F,0x26,0x0F,0,0x0F,0x26,0x0F,0,0,0,0,0
    db 0,0,0,0,0x0F,0x26,0x0F,0,0x0F,0x26,0x0F,0,0,0,0,0
    db 0,0,0,0,0x0F,0x26,0x0F,0,0x0F,0x26,0x0F,0,0,0,0,0
    db 0,0,0,0,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0,0,0,0,0
    db 0,0,0,0x0F,0x0F,0x0F,0x0F,0x0F,0x28,0x0F,0x0F,0x0F,0,0,0,0
    db 0,0,0,0x0F,0x0F,0x0F,0x0F,0x0F,0x28,0x0F,0x0F,0x26,0,0,0,0
    db 0,0,0,0,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0,0,0,0,0
    db 0,0,0,0x2A,0x2A,0x0F,0x0F,0x2A,0x2A,0x2A,0,0,0,0,0,0
    db 0,0x0F,0x0F,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0x0F,0x0F,0,0,0,0,0
    db 0x0F,0x0F,0x0F,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0x0F,0x0F,0,0,0,0,0
    db 0,0x0F,0x0F,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0,0,0,0,0,0,0
    db 0,0,0,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0,0,0,0,0,0,0
    db 0,0,0,0x0F,0x0F,0,0,0x0F,0x0F,0,0,0,0,0,0,0
    db 0,0,0x26,0x26,0x26,0,0,0x26,0x26,0x26,0,0,0,0,0,0
    db 0,0,0x26,0x26,0x26,0,0,0x26,0x26,0x26,0,0,0,0,0,0

; Dedicated Big Bunny Sprite (16x32 = 512 bytes)
spr_big_bunny
    db 0,0,0,0x0F,0x0F,0x0F,0,0,0,0x0F,0x0F,0x0F,0,0,0,0
    db 0,0,0,0x0F,0x26,0x0F,0,0,0,0x0F,0x26,0x0F,0,0,0,0
    db 0,0,0,0x0F,0x26,0x0F,0,0,0,0x0F,0x26,0x0F,0,0,0,0
    db 0,0,0,0x0F,0x26,0x0F,0,0,0,0x0F,0x26,0x0F,0,0,0,0
    db 0,0,0,0x0F,0x26,0x0F,0,0,0,0x0F,0x26,0x0F,0,0,0,0
    db 0,0,0,0x0F,0x26,0x0F,0,0,0,0x0F,0x26,0x0F,0,0,0,0
    db 0,0,0,0x0F,0x26,0x0F,0,0,0,0x0F,0x26,0x0F,0,0,0,0
    db 0,0,0,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0,0,0,0
    db 0,0,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0,0,0
    db 0,0,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x28,0x28,0x0F,0x0F,0x0F,0,0,0
    db 0,0,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x28,0x0F,0x0F,0x0F,0x26,0x26,0,0
    db 0,0,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x26,0x26,0,0
    db 0,0,0,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0,0,0,0
    db 0,0,0,0,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0,0,0,0,0
    db 0,0,0,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0,0,0,0,0
    db 0,0,0x0F,0x0F,0x2A,0x2A,0x2C,0x2C,0x2A,0x2A,0x0F,0x0F,0,0,0,0
    db 0,0x0F,0x0F,0x2A,0x2A,0x2A,0x2C,0x2C,0x2A,0x2A,0x2A,0x0F,0x0F,0,0,0
    db 0,0x0F,0x0F,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0x0F,0x0F,0,0,0
    db 0x0F,0x0F,0x0F,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0x0F,0x0F,0,0,0
    db 0x0F,0x0F,0x0F,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x0F,0x0F,0,0,0
    db 0,0x0F,0x0F,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0,0,0,0,0
    db 0,0,0,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0,0,0,0,0
    db 0,0,0,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0,0,0,0,0
    db 0,0,0,0x0F,0x0F,0x0F,0,0,0x0F,0x0F,0x0F,0,0,0,0,0
    db 0,0,0,0x0F,0x0F,0x0F,0,0,0x0F,0x0F,0x0F,0,0,0,0,0
    db 0,0,0,0x0F,0x0F,0x0F,0,0,0x0F,0x0F,0x0F,0,0,0,0,0
    db 0,0,0,0x0F,0x0F,0x0F,0,0,0x0F,0x0F,0x0F,0,0,0,0,0
    db 0,0,0x28,0x28,0x28,0x28,0,0,0x28,0x28,0x28,0x28,0,0,0,0
    db 0,0,0x28,0x28,0x28,0x28,0,0,0x28,0x28,0x28,0x28,0,0,0,0
    db 0,0x28,0x28,0x2C,0x28,0x28,0,0,0x28,0x28,0x2C,0x28,0x28,0,0,0
    db 0,0x28,0x28,0x28,0x28,0x28,0,0,0x28,0x28,0x28,0x28,0x28,0,0,0
    db 0,0x28,0x28,0x28,0x28,0x28,0,0,0x28,0x28,0x28,0x28,0x28,0,0,0

; Spiky Hedgehog Enemy (16x16)
spr_hedgehog
    db 0,0,0,0,0,0,0x06,0,0x06,0,0,0,0,0,0,0
    db 0,0,0,0,0x06,0,0x06,0x06,0x06,0,0x06,0,0,0,0,0
    db 0,0,0,0x06,0x06,0x06,0x06,0x06,0x06,0x06,0x06,0x06,0,0,0,0
    db 0,0,0x06,0x06,0x72,0x06,0x72,0x06,0x72,0x06,0x06,0x06,0x06,0,0,0
    db 0,0x06,0x06,0x72,0x06,0x72,0x06,0x72,0x06,0x06,0x06,0x06,0x06,0x06,0,0
    db 0x06,0x06,0x06,0x06,0x06,0x06,0x06,0x06,0x2B,0x2B,0x2B,0x2B,0x2B,0,0,0
    db 0,0x06,0x06,0x06,0x06,0x06,0x06,0x2B,0x2B,0x0F,0x00,0x2B,0x2B,0x2B,0,0
    db 0,0x06,0x72,0x06,0x72,0x06,0x06,0x2B,0x2B,0x0F,0x00,0x2B,0x2B,0x2B,0x26,0
    db 0x06,0x06,0x06,0x06,0x06,0x06,0x06,0x2B,0x2B,0x2B,0x2B,0x2B,0x2B,0x2B,0,0
    db 0,0x06,0x06,0x06,0x06,0x06,0x06,0x2B,0x2B,0x2B,0x2B,0x2B,0x2B,0,0,0
    db 0,0,0x06,0x06,0x06,0x06,0x06,0x06,0x2B,0x2B,0x2B,0,0,0,0,0
    db 0,0,0,0x2B,0x2B,0x2B,0x2B,0x2B,0x2B,0x2B,0,0,0,0,0,0
    db 0,0,0,0x2B,0x2B,0,0,0x2B,0x2B,0,0,0,0,0,0,0
    db 0,0,0x26,0x26,0x26,0,0x26,0x26,0x26,0,0,0,0,0,0,0
    db 0,0,0x26,0x26,0x26,0,0x26,0x26,0x26,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; Armored Beetle Enemy (16x16)
spr_beetle
    db 0,0,0,0,0,0,0,0,0,0,0x2C,0,0x2C,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0x2C,0,0x2C,0,0,0
    db 0,0,0,0,0x23,0x23,0x23,0x23,0x23,0x33,0x33,0x33,0x33,0,0,0
    db 0,0,0,0x23,0x23,0x33,0x23,0x23,0x23,0x33,0x0F,0x00,0x33,0x33,0,0
    db 0,0,0x23,0x23,0x33,0x33,0x23,0x23,0x23,0x33,0x0F,0x00,0x33,0x33,0,0
    db 0,0x23,0x23,0x23,0x23,0x23,0x33,0x23,0x23,0x33,0x33,0x33,0x33,0x33,0,0
    db 0,0x23,0x33,0x23,0x23,0x23,0x33,0x23,0x23,0x23,0x33,0x33,0x33,0,0,0
    db 0x23,0x23,0x33,0x23,0x23,0x23,0x23,0x33,0x23,0x23,0x23,0x23,0,0,0,0
    db 0x23,0x23,0x23,0x23,0x23,0x23,0x23,0x33,0x23,0x23,0x23,0x23,0,0,0,0
    db 0,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0,0,0,0,0
    db 0,0,0x2C,0x2C,0,0x2C,0x2C,0,0x2C,0x2C,0,0,0,0,0,0
    db 0,0,0x2C,0x2C,0,0x2C,0x2C,0,0x2C,0x2C,0,0,0,0,0,0
    db 0,0,0x33,0x33,0,0x33,0x33,0,0x33,0x33,0,0,0,0,0,0
    db 0,0x33,0x33,0x33,0,0x33,0x33,0,0x33,0x33,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; Stomped Beetle Shell (16x16)
spr_shell
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0x23,0x23,0x23,0x23,0x23,0x23,0,0,0,0,0
    db 0,0,0,0x23,0x23,0x33,0x23,0x23,0x33,0x23,0x23,0x23,0x23,0,0,0
    db 0,0,0x23,0x23,0x23,0x23,0x33,0x33,0x23,0x23,0x23,0x23,0x23,0x23,0,0
    db 0,0x23,0x23,0x33,0x23,0x23,0x23,0x23,0x23,0x23,0x33,0x23,0x23,0x23,0x23,0
    db 0,0x23,0x23,0x23,0x33,0x23,0x23,0x23,0x23,0x33,0x23,0x23,0x23,0x23,0x23,0
    db 0x23,0x23,0x23,0x23,0x23,0x33,0x33,0x33,0x33,0x23,0x23,0x23,0x23,0x23,0x23,0x23
    db 0x0F,0x0F,0x23,0x23,0x23,0x23,0x23,0x23,0x23,0x23,0x23,0x23,0x23,0x23,0x0F,0x0F
    db 0,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0x0F,0
    db 0,0,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0,0
    db 0,0,0,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; Golden Carrot Power-Up Sprite (16x16)
spr_carrot
    db 0,0,0,0,0,0,0,0,0,0,0x02,0,0x02,0,0,0
    db 0,0,0,0,0,0,0,0,0,0x02,0x2F,0x02,0x2F,0x02,0,0
    db 0,0,0,0,0,0,0,0,0,0,0x02,0x2F,0x02,0,0,0
    db 0,0,0,0,0,0,0,0x2A,0x2A,0x2A,0x2A,0,0,0,0,0
    db 0,0,0,0,0,0,0x2A,0x2C,0x2A,0x2A,0x2A,0x2A,0,0,0,0
    db 0,0,0,0,0,0x2A,0x2C,0x2A,0x2A,0x2A,0x2A,0x2A,0,0,0,0
    db 0,0,0,0,0x2A,0x2C,0x2A,0x2A,0x2A,0x2A,0x2A,0,0,0,0,0
    db 0,0,0,0,0x2A,0x2A,0x2A,0x2A,0x2A,0x2A,0,0,0,0,0,0
    db 0,0,0,0x2A,0x2C,0x2A,0x2A,0x2A,0x2A,0,0,0,0,0,0,0
    db 0,0,0,0x2A,0x2A,0x2A,0x2A,0x2A,0,0,0,0,0,0,0,0
    db 0,0,0x2A,0x2A,0x2A,0x2A,0,0,0,0,0,0,0,0,0,0
    db 0,0,0x2A,0x2A,0x2A,0,0,0,0,0,0,0,0,0,0,0
    db 0,0x2A,0x2A,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0x2A,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; Gold Coin Sprite (16x16)
spr_coin
    db 0,0,0,0,0,0,0x2C,0x2C,0x2C,0x2C,0,0,0,0,0,0
    db 0,0,0,0,0,0x2C,0x0F,0x2C,0x2C,0x2C,0x2C,0,0,0,0,0
    db 0,0,0,0,0x2C,0x0F,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0,0,0,0
    db 0,0,0,0x2C,0x0F,0x2C,0x2C,0x06,0x06,0x2C,0x2C,0x2C,0x2C,0,0,0
    db 0,0,0,0x2C,0x0F,0x2C,0x2C,0x06,0x06,0x2C,0x2C,0x2C,0x2C,0,0,0
    db 0,0,0,0x2C,0x0F,0x2C,0x2C,0x06,0x06,0x2C,0x2C,0x2C,0x2C,0,0,0
    db 0,0,0,0x2C,0x0F,0x2C,0x2C,0x06,0x06,0x2C,0x2C,0x2C,0x2C,0,0,0
    db 0,0,0,0x2C,0x0F,0x2C,0x2C,0x06,0x06,0x2C,0x2C,0x2C,0x2C,0,0,0
    db 0,0,0,0x2C,0x0F,0x2C,0x2C,0x06,0x06,0x2C,0x2C,0x2C,0x2C,0,0,0
    db 0,0,0,0x2C,0x0F,0x2C,0x2C,0x06,0x06,0x2C,0x2C,0x2C,0x2C,0,0,0
    db 0,0,0,0x2C,0x0F,0x2C,0x2C,0x06,0x06,0x2C,0x2C,0x2C,0x2C,0,0,0
    db 0,0,0,0x2C,0x0F,0x2C,0x2C,0x06,0x06,0x2C,0x2C,0x2C,0x2C,0,0,0
    db 0,0,0,0,0x2C,0x0F,0x2C,0x2C,0x2C,0x2C,0x2C,0x2C,0,0,0,0
    db 0,0,0,0,0,0x2C,0x0F,0x2C,0x2C,0x2C,0x2C,0,0,0,0,0
    db 0,0,0,0,0,0,0x2C,0x2C,0x2C,0x2C,0,0,0,0,0,0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; UI Strings (Null-terminated, Phase 4 - Module 13 & Phase 5 - Module 14)
str_title1     db 'SUPER BUNNY MEADOW', 0 ;(0 is null terminating character)
str_start      db 'START GAME', 0
str_exit       db 'EXIT', 0
str_team       db 'COAL PROJECT - 16-BIT NASM', 0
str_hud_lbl    db 'SCORE   COINS WORLD TIME LIVES HP', 0
str_world_val  db '1-1', 0
str_paused     db 'PAUSED - PRESS P TO RESUME', 0
str_lifelost   db 'WORLD 1-1   LIVES LEFT', 0
str_gameover   db 'GAME OVER - PRESS ENTER', 0
str_complete   db 'LEVEL COMPLETE! PRESS ENTER', 0
str_timebonus  db 'TIME BONUS ADDED!', 0


; PHASE 1 & 3 - MODULES 1, 7, 8 INITIALIZATION, MAIN LOOP & INTERRUPT HANDLERS

;
; Procedure main_init
; Phase  Module Phase 1 - Module 1 (Program Skeleton & Build Setup)
; Purpose Allocates off-screen frame buffer segment, hooks custom INT 09h &
;          INT 08h vectors, enters VGA Mode 13h, and starts main loop.
; Inputs None
; Outputs Initializes buffer_seg, IVT entries, VGA Mode 13h, and game state
; Registers Changed AX, BX, ES
;
main_init
    mov ax, cs
    add ax, 0x1000
    mov [buffer_seg], ax

    xor ax, ax
    mov es, ax
    mov ax, [es0x094]
    mov [old_kb_isr], ax
    mov ax, [es0x094+2]
    mov [old_kb_isr+2], ax

    mov ax, [es0x084]
    mov [old_tmr_isr], ax
    mov ax, [es0x084+2]
    mov [old_tmr_isr+2], ax

    cli
    mov word [es0x094], kb_isr
    mov [es0x094+2], cs
    mov word [es0x084], timer_isr
    mov [es0x084+2], cs
    sti

    mov ax, 0x0013
    int 0x10

    call new_game

main_loop
    cmp byte [game_state], STATE_EXIT
    jne .not_exit
    jmp clean_exit
.not_exit

    mov ax, [tick_counter]
.wait_tick
    cmp ax, [tick_counter]
    je .wait_tick

    xor bx, bx
    mov bl, [game_state]
    shl bx, 1
    call [state_jump_table + bx]

    call flip_buffer
    jmp main_loop

; ------------------------------------------------------------------------------
; Procedure clean_exit
; Phase  Module Phase 1 - Module 1 & Phase 5 - Module 15 (Clean Exit)
; Purpose Restores original INT 09h and INT 08h interrupt vectors, switches
;          back to 80x25 DOS text mode, and terminates cleanly to DOS.
; Inputs old_kb_isr, old_tmr_isr
; Outputs Returns control to DOS
; Registers Changed AX, ES (terminates program)
; ------------------------------------------------------------------------------
clean_exit
    xor ax, ax
    mov es, ax
    cli
    mov ax, [old_kb_isr]
    mov [es0x094], ax
    mov ax, [old_kb_isr+2]
    mov [es0x094+2], ax

    mov ax, [old_tmr_isr]
    mov [es0x084], ax
    mov ax, [old_tmr_isr+2]
    mov [es0x084+2], ax
    sti

    mov ax, 0x0003
    int 0x10
    mov ax, 0x4C00
    int 0x21

; ------------------------------------------------------------------------------
; Procedure kb_isr
; Phase  Module Phase 3 - Module 7 (Keyboard Interrupt Handler)
; Purpose Custom INT 09h hardware ISR that reads scan codes from port 60h,
;          ignores 0xE0 prefix bytes, updates the 128-byte key_states table,
;          and sends EOI to PIC (port 20h).
; Inputs Hardware port 0x60 scan code
; Outputs Updates key_states[scancode] (1 = held, 0 = released)
; Registers Changed None (all preserved via stack)
; ------------------------------------------------------------------------------
kb_isr
    push ax
    push bx
    push ds

    push cs
    pop ds

    in al, 0x60
    cmp al, 0xE0
    je .kb_done

    mov bl, al
    and bx, 0x007F
    test al, 0x80
    jnz .key_released

    mov byte [key_states + bx], 1
    jmp .kb_done

.key_released
    mov byte [key_states + bx], 0

.kb_done
    mov al, 0x20
    out 0x20, al
    pop ds
    pop bx
    pop ax
    iret

; 
; Procedure timer_isr
; Phase  Module Phase 3 - Module 8 (Timer and Game Clock)
; Purpose Custom INT 08h hardware ISR that increments frame tick_counter and
;          sub-second sec_ticks, then chains to the original BIOS timer ISR.
; Inputs Hardware IRQ0 timer pulse (18.2 Hz)
; Outputs Increments tick_counter and sec_ticks
; Registers Changed None (chains via far jump)
;
timer_isr
    inc word [cstick_counter]
    inc byte [cssec_ticks]
    jmp far [csold_tmr_isr]

; PHASE 1 & 2 - MODULES 2, 4, 5 GRAPHICS PRIMITIVES & FRAME BUFFER

;
; Procedure clear_buffer clear screen 
; Phase  Module Phase 2 - Module 5 (Frame Buffer and Block Operations)
; Purpose Fills the entire 64,000-byte off-screen frame buffer (buffer_seg)
;          with a solid background color using REP STOSW.
; Inputs [bp+4] = fill color byte
; Outputs Writes 32,000 words to buffer_seg0000
; Registers Changed None (all preserved)
;
clear_buffer
    push bp
    mov bp, sp
    push ax
    push cx
    push di
    push es

    mov es, [buffer_seg]
    xor di, di
    mov al, [bp+4]
    mov ah, al
    mov cx, 32000
    cld
    rep stosw

    pop es
    pop di
    pop cx
    pop ax
    pop bp
    ret 2

; 
; Procedure flip_buffer
; Phase  Module Phase 2 - Module 5 (Frame Buffer and Block Operations)
; Purpose Copies the completed off-screen frame buffer to VGA video memory
;          (0xA0000000) in one burst using REP MOVSW for flicker-free display.
; Inputs buffer_seg frame buffer contents
; Outputs Updates VGA screen memory at 0xA0000000
; Registers Changed None (all preserved)
; 
flip_buffer
    push ax
    push cx
    push si
    push di
    push ds
    push es

    mov ax, 0xA000
    mov es, ax
    mov ds, [buffer_seg]
    xor si, si
    xor di, di
    mov cx, 32000
    cld
    rep movsw

    pop es
    pop ds
    pop di
    pop si
    pop cx
    pop ax
    ret

; 
; Procedure fill_rect
; Phase  Module Phase 1 - Module 2 (Video Mode and Colours)
; Purpose Draws a clipped solid color rectangle into the off-screen buffer.
; Inputs x=[bp+12], y=[bp+10], width=[bp+8], height=[bp+6], color=[bp+4]
; Outputs Draws clipped rectangle into buffer_seg
; Registers Changed None (all preserved)
; 
fill_rect
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es

    mov es, [buffer_seg]
    mov si, [bp+10]
    mov dx, [bp+6]
    cld

.row_loop
    cmp dx, 0
    jle .done
    cmp si, 0
    jl .next_row
    cmp si, SCREEN_H
    jge .done

    mov bx, [bp+12]
    mov cx, [bp+8]
    cmp bx, 0
    jge .chk_right_clip
    add cx, bx
    xor bx, bx
.chk_right_clip
    mov ax, bx
    add ax, cx
    cmp ax, SCREEN_W
    jle .draw_span
    mov cx, SCREEN_W
    sub cx, bx
.draw_span
    cmp cx, 0
    jle .next_row

    mov di, si
    shl di, 8
    mov ax, si
    shl ax, 6
    add di, ax
    add di, bx

    mov al, [bp+4]
    rep stosb

.next_row
    inc si
    dec dx
    jmp .row_loop

.done
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 10

; 
; Procedure draw_sprite
; Phase  Module Phase 2 - Module 4 (Sprites)
; Purpose Renders a 16-pixel-wide bitmap sprite with transparency (color 0),
;          4-edge screen clipping, and optional horizontal mirror flip.
; Inputs [bp+12]=x, [bp+10]=y, [bp+8]=height, [bp+6]=sprite_ptr, [bp+4]=flip
; Outputs Draws sprite pixels into buffer_seg
; Registers Changed None (all preserved)
; ------------------------------------------------------------------------------
draw_sprite
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es

    mov es, [buffer_seg]
    mov si, [bp+6]
    xor cx, cx

.spr_row
    cmp cx, [bp+8]
    jge .spr_done

    mov ax, [bp+10]
    add ax, cx
    cmp ax, 0
    jl .spr_next_row
    cmp ax, SCREEN_H
    jge .spr_done

    mov di, ax
    shl di, 8
    shl ax, 6
    add di, ax

    xor bx, bx
.spr_col
    cmp bx, 16
    jge .spr_next_row

    cmp byte [bp+4], 0
    je .no_flip
    mov ax, 15
    sub ax, bx
    push bx
    mov bx, ax
    mov al, [si + bx]
    pop bx
    jmp .check_trans

.no_flip
    mov al, [si + bx]

.check_trans
    cmp al, COL_TRANSPARENT
    je .spr_next_col

    mov dx, [bp+12]
    add dx, bx
    cmp dx, 0
    jl .spr_next_col
    cmp dx, SCREEN_W
    jge .spr_next_col

    push bx
    mov bx, dx
    mov [esdi + bx], al
    pop bx

.spr_next_col
    inc bx
    jmp .spr_col

.spr_next_row
    add si, 16
    inc cx
    jmp .spr_row

.spr_done
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 10

; 
; Procedure draw_char_8x8
; Phase  Module Phase 4 - Module 13 (Score, Health, Lives and HUD)
; Purpose Draws a single 8x8 ASCII character into buffer_seg using the BIOS
;          ROM font table at 0xF000FA6E.
; Inputs [bp+10]=x, [bp+8]=y, [bp+6]=ascii_char, [bp+4]=color
; Outputs Renders 8x8 glyph pixels into buffer_seg
; Registers Changed None (all preserved)
; 
draw_char_8x8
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

    xor ax, ax
    mov al, [bp+6]
    shl ax, 3
    mov si, 0xFA6E
    add si, ax

    mov es, [buffer_seg]
    mov ax, 0xF000
    mov ds, ax

    mov dx, [bp+8]
    mov cx, 8
.font_row
    cmp dx, 0
    jl .next_frow
    cmp dx, SCREEN_H
    jl .font_y_ok
    jmp .font_done
.font_y_ok

    mov di, dx
    shl di, 8
    mov ax, dx
    shl ax, 6
    add di, ax
    add di, [bp+10]

    lodsb
    mov ah, al
    mov bl, [ssbp+4]
    push cx
    mov cx, 8
.font_bit
    shl ah, 1
    jnc .skip_bit
    mov [esdi], bl
.skip_bit
    inc di
    dec cx
    jnz .font_bit
    pop cx
    jmp .adv_y

.next_frow
    inc si
.adv_y
    inc dx
    dec cx
    jz .font_done
    jmp .font_row

.font_done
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


; 
; Procedure draw_string
; Phase  Module Phase 4 - Module 13 (Score, Health, Lives and HUD)
; Purpose Draws a null-terminated ASCII string horizontally using 8x8 glyphs.
; Inputs [bp+10]=x, [bp+8]=y, [bp+6]=string_ptr, [bp+4]=color
; Outputs Renders text string into buffer_seg
; Registers Changed None (all preserved)
; 
draw_string
    push bp
    mov bp, sp
    push ax
    push bx
    push si

    mov bx, [bp+10]
    mov si, [bp+6]
.str_loop
    lodsb
    cmp al, 0
    je .str_done
    push bx
    push word [bp+8]
    xor ah, ah
    push ax
    push word [bp+4]
    call draw_char_8x8
    add bx, 8
    jmp .str_loop

.str_done
    pop si
    pop bx
    pop ax
    pop bp
    ret 8

draw_number_padded
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push si

    mov ax, [bp+4]
    mov dx, [bp+6]
    mov cx, [bp+8]
    mov bx, 10

.div_loop
    push ax
    mov ax, dx
    xor dx, dx
    div bx
    mov si, ax
    pop ax
    div bx
    add dl, '0'
    push dx
    mov dx, si
    dec cx
    jnz .div_loop

    mov cx, [bp+8]
    mov si, [bp+12]
.pop_loop
    pop ax
    push si
    push word [bp+10]
    xor ah, ah
    push ax
    push COL_WHITE
    call draw_char_8x8
    add si, 8
    dec cx
    jnz .pop_loop

    pop si 
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 10