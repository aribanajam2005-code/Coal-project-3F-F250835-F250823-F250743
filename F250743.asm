 ;25F-0743

; PHASE 1 & 2 - MODULES 3, 6: LEVEL MAP, TILE DRAWING & CAMERA
;
; Procedure: reset_map
; Phase / Module: Phase 1 - Module 3 (Level Map Data)
; Purpose: Restores the working map by copying the original level map, allowing
;          blocks and coins to be reset for a new life or game.
; Inputs: original_map contents
; Outputs: Copies MAP_SIZE bytes into working_map
; Registers Changed: None (all preserved)
;
reset_map:
    push cx
    push si
    push di
    push ds
    push es

    push cs
    pop ds
    push cs
    pop es
    mov si, original_map
    mov di, working_map
    mov cx, MAP_SIZE
    cld
    rep movsb

    pop es
    pop ds
    pop di
    pop si
    pop cx
    ret

; Stack: [bp+6]=world_x, [bp+4]=world_y -> returns tile code in AX
;
; Procedure: get_tile
; Phase / Module: Phase 1 - Module 3 (Level Map Data) & Phase 4 - Module 10 (Collision Detection)
; Purpose: Converts world coordinates to map row and column, then returns the
;          tile code at that location. Out-of-range coordinates return sky.
; Inputs: [bp+6] = world_x, [bp+4] = world_y
; Outputs: AX = tile code (0 for out-of-bounds)
; Registers Changed: AX (return value; other registers preserved)
;

get_tile:
    push bp
    mov bp, sp
    push bx
    push dx

    mov ax, [bp+4]
    cmp ax, 0
    jl .out_bounds
    cmp ax, 192
    jge .out_bounds

    shr ax, 4
    shl ax, 6
    mov bx, ax

    mov dx, [bp+6]
    cmp dx, 0
    jl .out_bounds
    cmp dx, WORLD_W
    jge .out_bounds
    shr dx, 4
    add bx, dx

    mov al, [working_map + bx]
    xor ah, ah
    jmp .gt_done

.out_bounds:
    xor ax, ax

.gt_done:
    pop dx
    pop bx
    pop bp
    ret 4

; Stack: [bp+8]=world_x, [bp+6]=world_y, [bp+4]=tile_code
;
; Procedure: set_tile
; Phase / Module: Phase 1 - Module 3 (Level Map Data) & Phase 4 - Module 12 (Blocks, Coins and Power-ups)
; Purpose: Changes a tile in the working map at the given world coordinates.
; Inputs: [bp+8] = world_x, [bp+6] = world_y, [bp+4] = tile_code
; Outputs: Updates the selected working_map tile
; Registers Changed: None (all preserved)
;

set_tile:
    push bp
    mov bp, sp
    push ax
    push bx
    push dx

    mov ax, [bp+6]
    cmp ax, 0
    jl .st_done
    cmp ax, 192
    jge .st_done

    shr ax, 4
    shl ax, 6
    mov bx, ax

    mov dx, [bp+8]
    shr dx, 4
    add bx, dx

    mov al, [bp+4]
    mov [working_map + bx], al

.st_done:
    pop dx
    pop bx
    pop ax
    pop bp
    ret 6

;
; Procedure: draw_tile_at
; Phase / Module: Phase 1 - Module 3 (Level Map Data) & Phase 2 - Module 4 (Graphics and Sprites)
; Purpose: Draws the requested tile using its matching sprite or rectangle
;          colours, including ground, coins, flag, blocks, pipes and stairs.
; Inputs: [bp+4] = tile_code, [bp+6] = screen_y, [bp+8] = screen_x
; Outputs: Draws the tile into the off-screen frame buffer
; Registers Changed: None (all preserved)
;

draw_tile_at:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx

    mov al, [bp+4]
    cmp al, TILE_SKY
    jne .dt_not_sky
    jmp .dt_done
.dt_not_sky:

    mov bx, [bp+8]
    mov cx, [bp+6]

    cmp al, TILE_COIN
    jne .not_coin
    push bx
    push cx
    push 16
    push spr_coin
    push 0
    call draw_sprite
    jmp .dt_done

.not_coin:
    cmp al, TILE_FLAG
    jne .not_flag
    add bx, 7
    push bx
    push cx
    push 2
    push 16
    push COL_WHITE
    call fill_rect
    add bx, 2
    push bx
    push cx
    push 6
    push 8
    push COL_ORANGE
    call fill_rect
    jmp .dt_done

.not_flag:
    cmp al, TILE_GROUND
    jne .not_ground
    push bx
    push cx
    push 16
    push 16
    push COL_BROWN
    call fill_rect

    push bx
    push cx
    push 16
    push 4
    push COL_GREEN_LIGHT
    call fill_rect
    jmp .dt_done

.not_ground:
    mov ah, COL_WOOD_DARK
    cmp al, TILE_Q_COIN
    je .set_yellow
    cmp al, TILE_Q_MUSH
    je .set_yellow
    cmp al, TILE_EMPTY
    je .set_gray
    cmp al, TILE_PIPE_TL
    je .set_green
    cmp al, TILE_PIPE_TR
    je .set_green
    cmp al, TILE_PIPE_BL
    je .set_green
    cmp al, TILE_PIPE_BR
    je .set_green
    cmp al, TILE_STAIR
    je .set_stair
    jmp .draw_block

.set_yellow:
    mov ah, COL_YELLOW
    jmp .draw_block
.set_gray:
    mov ah, COL_DARK_GRAY
    jmp .draw_block
.set_green:
    mov ah, COL_GREEN
    jmp .draw_block
.set_stair:
    mov ah, COL_GRAY

.draw_block:
    push bx
    push cx
    push 16
    push 16
    xor dx, dx
    mov dl, ah
    push dx
    call fill_rect

    push bx
    push cx
    push 16
    push 1
    push COL_BLACK
    call fill_rect

    mov al, [bp+4]
    cmp al, TILE_Q_COIN
    je .draw_q
    cmp al, TILE_Q_MUSH
    jne .dt_done
.draw_q:
    add bx, 4
    add cx, 4
    push bx
    push cx
    push '?'
    push COL_BLACK
    call draw_char_8x8

.dt_done:
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 6

;
; Procedure: draw_visible_map
; Phase / Module: Phase 1 - Module 3 (Level Map Data) & Phase 2 - Module 6 (Camera and Scrolling)
; Purpose: Finds the map columns visible through the camera and draws their
;          non-sky tiles at the correct screen positions.
; Inputs: working_map and camera_x
; Outputs: Draws visible level tiles into the off-screen frame buffer
; Registers Changed: None (all preserved)
;

draw_visible_map:
    push ax                     
    push bx
    push cx
    push dx
    push si
    push di

    mov ax, [camera_x]
    mov si, ax
    shr si, 4                   ; SI = first_col = camera_x / 16
    and ax, 0x000F
    neg ax
    mov di, ax                  ; DI = screen_x = -(camera_x % 16)

    xor cx, cx                  ; CX = screen column offset (0..20)
.col_loop:
    cmp cx, 21
    jge .map_done

    mov ax, si
    add ax, cx                  ; AX = map_col = first_col + CX
    cmp ax, MAP_COLS
    jge .map_done

    mov dx, 1                   ; DX = map_row (1..11)
.row_loop:
    cmp dx, MAP_ROWS
    jge .next_col

    mov bx, dx
    shl bx, 6                   ; row * 64
    add bx, ax                  ; + map_col
    mov bl, [working_map + bx]
    cmp bl, TILE_SKY
    je .next_row

    push ax                     ; Preserve map_col
    push dx                     ; Preserve map_row
    push di                     ; screen_x
    shl dx, 4                   ; screen_y = row * 16
    push dx
    xor bh, bh
    push bx                     ; tile_code
    call draw_tile_at
    pop dx                      ; Restore map_row
    pop ax                      ; Restore map_col

.next_row:
    inc dx
    jmp .row_loop

.next_col:
    add di, 16
    inc cx
    jmp .col_loop

.map_done:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

;
; Procedure: update_camera
; Phase / Module: Phase 2 - Module 6 (Camera and Scrolling)
; Purpose: Moves the camera when the bunny passes screen midpoint, clamps it
;          to the level end, prevents backward scrolling and handles the left edge.
; Inputs: bunny_x and current camera_x
; Outputs: Updates camera_x and corrects bunny position at the left edge
; Registers Changed: None (all preserved)
;

update_camera:
    push ax
    push bx

    mov ax, [bunny_x]           ; Step 1: whole-pixel world_x
    mov bx, ax
    sub bx, [camera_x]          ; BX = screen_x = bunny_x - camera_x
    cmp bx, 160                 ; Step 2: screen_x > 160?
    jle .check_left_wall

    mov bx, ax
    sub bx, 160                 ; new_camera = bunny_x - 160
    cmp bx, MAX_CAMERA_X        ; Step 3: clamp <= 704
    jle .check_monotonic
    mov bx, MAX_CAMERA_X

.check_monotonic:
    cmp bx, [camera_x]          ; Step 4: never decrease camera_x
    jle .check_left_wall
    mov [camera_x], bx

.check_left_wall:
    mov ax, [bunny_x]           ; Step 5: left edge wall
    cmp ax, [camera_x]
    jge .cam_done

    mov ax, [camera_x]
    mov [bunny_x], ax
    mov byte [bunny_sub_x], 0
    mov word [bunny_vx], 0

.cam_done:
    pop bx
    pop ax
    ret

; PHASE 4 - MODULES 9, 10, 12, 13: PHYSICS, COLLISION, BLOCKS & SCORING
;
; Procedure: add_score
; Phase / Module: Phase 4 - Module 13 (Score, Health, Lives and HUD)
; Purpose: Adds points to the 32-bit score and clamps it to the maximum allowed
;          score value.
; Inputs: [bp+4] = points to add
; Outputs: Updates score_low and score_high
; Registers Changed: None (all preserved)
;

add_score:
    push bp
    mov bp, sp
    push ax

    mov ax, [bp+4]
    add [score_low], ax
    adc word [score_high], 0

    cmp word [score_high], 0x000F
    jb .sc_done
    ja .clamp_max
    cmp word [score_low], 0x423F
    jbe .sc_done

.clamp_max:
    mov word [score_high], 0x000F
    mov word [score_low], 0x423F

.sc_done:
    pop ax
    pop bp
    ret 2

;
; Procedure: add_coin
; Phase / Module: Phase 4 - Module 13 (Score, Health, Lives and HUD)
; Purpose: Increments the coin count and grants an extra life when 100 coins
;          are collected, while keeping lives within the limit.
; Inputs: Current coins_count and lives_count
; Outputs: Updates coins_count and may increase lives_count
; Registers Changed: None
;

add_coin:
    inc byte [coins_count]
    cmp byte [coins_count], 100
    jb .coin_done
    mov byte [coins_count], 0
    cmp byte [lives_count], 99
    jge .coin_done
    inc byte [lives_count]
.coin_done:
    ret

; Input: AL = tile code -> Carry Flag set if solid (Ground, Bricks, ? blocks, Pipes, Stairs)
;
; Procedure: is_tile_solid
; Phase / Module: Phase 4 - Module 10 (Collision Detection)
; Purpose: Checks whether a tile code represents a solid tile that blocks
;          the bunny's movement.
; Inputs: AL = tile code
; Outputs: Carry set for solid tiles, clear for non-solid tiles
; Registers Changed: Flags (Carry Flag result)
;

is_tile_solid:
    cmp al, TILE_GROUND
    jb .not_solid
    cmp al, TILE_STAIR
    ja .not_solid
    stc
    ret
.not_solid:
    clc
    ret

;
; Procedure: update_bunny_physics
; Phase / Module: Phase 4 - Module 9 (Player Movement and Physics) & Module 10 (Collision Detection)
; Purpose: Applies horizontal movement, acceleration, friction, jumping and
;          gravity, then checks tile collisions, coins, the flag, pits and blocks.
; Inputs: key_states, bunny position, velocity, form and working_map
; Outputs: Updates bunny movement and state, handles collision outcomes
; Registers Changed: None (all preserved)
;

update_bunny_physics:
    push ax
    push bx
    push cx
    push dx

    mov cx, MAX_WALK_SPD
    cmp byte [key_states + KEY_LSHIFT], 1
    jne .check_lr
    mov cx, MAX_RUN_SPD

.check_lr:
    mov al, [key_states + KEY_LEFT]
    mov ah, [key_states + KEY_RIGHT]
    cmp al, ah
    je .apply_friction

    cmp ah, 1
    je .move_right

    mov byte [bunny_dir], 1
    mov ax, [bunny_vx]
    sub ax, WALK_ACCEL
    neg cx
    cmp ax, cx
    jge .store_vx
    mov ax, cx
    jmp .store_vx

.move_right:
    mov byte [bunny_dir], 0
    mov ax, [bunny_vx]
    add ax, WALK_ACCEL
    cmp ax, cx
    jle .store_vx
    mov ax, cx
    jmp .store_vx

.apply_friction:
    mov ax, [bunny_vx]
    cmp ax, 0
    je .jump_check
    jg .fric_pos
    add ax, FRICTION
    cmp ax, 0
    jle .store_vx
    xor ax, ax
    jmp .store_vx
.fric_pos:
    sub ax, FRICTION
    cmp ax, 0
    jge .store_vx
    xor ax, ax

.store_vx:
    mov [bunny_vx], ax

.jump_check:
    cmp byte [key_states + KEY_SPACE], 1
    jne .space_released

    cmp byte [bunny_on_gnd], 1
    jne .apply_gravity
    cmp byte [space_locked], 1
    je .apply_gravity

    mov word [bunny_vy], JUMP_VEL
    mov byte [bunny_on_gnd], 0
    mov byte [space_locked], 1
    jmp .apply_gravity

.space_released:
    mov byte [space_locked], 0
    mov ax, [bunny_vy]
    cmp ax, JUMP_CUTOFF
    jge .apply_gravity
    mov word [bunny_vy], JUMP_CUTOFF

.apply_gravity:
    mov ax, [bunny_vy]
    add ax, GRAVITY
    cmp ax, MAX_FALL_SPD
    jle .store_vy
    mov ax, MAX_FALL_SPD
.store_vy:
    mov [bunny_vy], ax

    ; AXIS 1: HORIZONTAL MOVEMENT & COLLISION
    mov bx, [bunny_vx]
    add [bunny_sub_x], bl
    mov al, bh
    cbw
    adc [bunny_x], ax

    cmp word [bunny_x], (WORLD_W - 16)
    jle .horiz_tile_check
    mov word [bunny_x], (WORLD_W - 16)
    mov byte [bunny_sub_x], 0
    mov word [bunny_vx], 0

.horiz_tile_check:
    mov bx, [bunny_x]
    mov dx, [bunny_y]

    ; Check Upper Body (X + 8, Y + 8) for Flag & Coins
    mov ax, bx
    add ax, 8
    push ax
    mov ax, dx
    add ax, 8
    push ax
    call get_tile
    cmp al, TILE_FLAG
    jne .chk_coin_top
    call trigger_win_sequence
    jmp .phys_done

.chk_coin_top:
    cmp al, TILE_COIN
    jne .chk_lower_body
    mov ax, bx
    add ax, 8
    push ax
    mov ax, dx
    add ax, 8
    push ax
    push TILE_SKY
    call set_tile
    push 200
    call add_score
    call add_coin

.chk_lower_body:
    cmp byte [bunny_form], 2
    jne .check_walls

    mov ax, bx
    add ax, 8
    push ax
    mov ax, dx
    add ax, 24
    push ax
    call get_tile
    cmp al, TILE_FLAG
    jne .chk_coin_bot
    call trigger_win_sequence
    jmp .phys_done

.chk_coin_bot:
    cmp al, TILE_COIN
    jne .check_walls
    mov ax, bx
    add ax, 8
    push ax
    mov ax, dx
    add ax, 24
    push ax
    push TILE_SKY
    call set_tile
    push 200
    call add_score
    call add_coin

.check_walls:
    cmp word [bunny_vx], 0
    jne .has_vx
    jmp .vert_move
.has_vx:
    jl .check_left_wall_tile

    ; Moving Right: check top & bottom edges against solid tiles (including Pipes!)
    mov ax, bx
    add ax, 13
    push ax
    mov ax, dx
    add ax, 4
    push ax
    call get_tile
    call is_tile_solid
    jc .snap_left_of_wall

    mov ax, bx
    add ax, 13
    push ax
    mov ax, dx
    add ax, 14
    cmp byte [bunny_form], 2
    jne .r_bot_ok
    add ax, 16
.r_bot_ok:
    push ax
    call get_tile
    call is_tile_solid
    jc .snap_left_of_wall
    jmp .vert_move

.snap_left_of_wall:
    mov ax, bx
    add ax, 13
    and ax, 0xFFF0
    sub ax, 14
    mov [bunny_x], ax
    mov byte [bunny_sub_x], 0
    mov word [bunny_vx], 0
    jmp .vert_move

.check_left_wall_tile:
    mov ax, bx
    add ax, 2
    push ax
    mov ax, dx
    add ax, 4
    push ax
    call get_tile
    call is_tile_solid
    jc .snap_right_of_wall

    mov ax, bx
    add ax, 2
    push ax
    mov ax, dx
    add ax, 14
    cmp byte [bunny_form], 2
    jne .l_bot_ok
    add ax, 16
.l_bot_ok:
    push ax
    call get_tile
    call is_tile_solid
    jc .snap_right_of_wall
    jmp .vert_move

.snap_right_of_wall:
    mov ax, bx
    add ax, 2
    and ax, 0xFFF0
    add ax, 14
    mov [bunny_x], ax
    mov byte [bunny_sub_x], 0
    mov word [bunny_vx], 0

    ; AXIS 2: VERTICAL MOVEMENT & COLLISION 
.vert_move:
    mov bx, [bunny_vy]
    add [bunny_sub_y], bl
    mov al, bh
    cbw
    adc [bunny_y], ax

    mov bx, [bunny_x]
    mov dx, [bunny_y]

    cmp dx, 184
    jl .check_vert_tiles
    call trigger_pit_death
    jmp .phys_done

.check_vert_tiles:
    cmp word [bunny_vy], 0
    jge .falling_or_gnd
    jmp .check_head_hit
.falling_or_gnd:

    mov cx, 16
    cmp byte [bunny_form], 2
    jne .feet_y_set
    mov cx, 32
.feet_y_set:
    mov ax, bx
    add ax, 3
    push ax
    mov ax, dx
    add ax, cx
    push ax
    call get_tile
    call is_tile_solid
    jc .land_on_tile

    mov ax, bx
    add ax, 12
    push ax
    mov ax, dx
    add ax, cx
    push ax
    call get_tile
    call is_tile_solid
    jc .land_on_tile

    mov byte [bunny_on_gnd], 0
    jmp .phys_done

.land_on_tile:
    mov ax, dx
    add ax, cx
    and ax, 0xFFF0
    sub ax, cx
    mov [bunny_y], ax
    mov byte [bunny_sub_y], 0
    mov word [bunny_vy], 0
    mov byte [bunny_on_gnd], 1
    mov byte [stomp_chain], 0
    jmp .phys_done

.check_head_hit:
    mov ax, bx
    add ax, 8
    push ax
    push dx
    call get_tile
    call is_tile_solid
    jc .head_hit_solid
    jmp .phys_done
.head_hit_solid:

    mov cl, al
    mov ax, dx
    and ax, 0xFFF0
    add ax, 16
    mov [bunny_y], ax
    mov byte [bunny_sub_y], 0
    mov word [bunny_vy], 0

    mov ax, bx
    add ax, 8
    push ax
    push dx
    xor ch, ch
    push cx
    call trigger_block_hit

.phys_done:
    pop dx
    pop cx
    pop bx
    pop ax
    ret

;
; Procedure: trigger_block_hit
; Phase / Module: Phase 4 - Module 12 (Blocks, Coins and Power-ups)
; Purpose: Handles hits on bricks and question blocks, awards points or coins,
;          and activates the carrot power-up when its block is hit.
; Inputs: [bp+8] = world_x, [bp+6] = world_y, [bp+4] = tile_code
; Outputs: Updates working_map, score, coins or carrot entity data
; Registers Changed: None (all preserved)
;

trigger_block_hit:
    push bp
    mov bp, sp
    push ax

    mov al, [bp+4]
    cmp al, TILE_BRICK
    jne .check_q_coin

    cmp byte [bunny_form], 2
    jne .bh_done
    push word [bp+8]
    push word [bp+6]
    push TILE_SKY
    call set_tile
    push 50
    call add_score
    jmp .bh_done

.check_q_coin:
    cmp al, TILE_Q_COIN
    jne .check_q_mush
    push word [bp+8]
    push word [bp+6]
    push TILE_EMPTY
    call set_tile
    push 200
    call add_score
    call add_coin
    jmp .bh_done

.check_q_mush:
    cmp al, TILE_Q_MUSH
    jne .bh_done
    push word [bp+8]
    push word [bp+6]
    push TILE_EMPTY
    call set_tile

    mov byte [carrot_active], 1
    mov ax, [bp+8]
    and ax, 0xFFF0
    mov [carrot_x], ax
    mov byte [carrot_sub_x], 0

    mov ax, [bp+6]
    and ax, 0xFFF0
    sub ax, 16
    mov [carrot_y], ax
    mov byte [carrot_sub_y], 0
    mov word [carrot_vx], CARROT_SPD
    mov word [carrot_vy], 0

.bh_done:
    pop ax
    pop bp
    ret 6

; Golden Carrot Movement & Pipe/Wall Bounce
;
; Procedure: update_carrot
; Phase / Module: Phase 4 - Module 12 (Blocks, Coins and Power-ups)
; Purpose: Moves the carrot power-up, makes it bounce from solid walls, applies
;          gravity, handles floor contact and collects it when the bunny overlaps.
; Inputs: carrot entity data, bunny position and working_map
; Outputs: Updates carrot position/state and may power up the bunny and add score
; Registers Changed: None (all preserved)
;

update_carrot:
    push ax
    push bx
    push dx

    cmp byte [carrot_active], 1
    je .car_is_active
    jmp .car_done
.car_is_active:

    ; Horizontal move
    mov bx, [carrot_vx]
    add [carrot_sub_x], bl
    mov al, bh
    cbw
    adc [carrot_x], ax

    ; Check front edge against Pipes / Solid Walls -> bounce back!
    mov bx, [carrot_x]
    mov dx, [carrot_y]
    mov ax, bx
    cmp word [carrot_vx], 0
    jl .car_chk_left_wall
    add ax, 15                  ; Right leading edge
    jmp .car_do_wall_chk
.car_chk_left_wall:
    ; Left leading edge = carrot_x
.car_do_wall_chk:
    push ax
    mov ax, dx
    add ax, 8
    push ax
    call get_tile
    call is_tile_solid
    jnc .car_vert

    ; Hit a Pipe or Wall: snap outside tile & reverse direction!
    neg word [carrot_vx]
    mov bx, [carrot_x]
    cmp word [carrot_vx], 0
    jl .car_snap_left
    and bx, 0xFFF0
    add bx, 16
    mov [carrot_x], bx
    jmp .car_vert
.car_snap_left:
    add bx, 15
    and bx, 0xFFF0
    sub bx, 16
    mov [carrot_x], bx

.car_vert:
    mov bx, [carrot_vy]
    add bx, GRAVITY
    mov [carrot_vy], bx
    add [carrot_sub_y], bl
    mov al, bh
    cbw
    adc [carrot_y], ax

    mov bx, [carrot_x]
    mov dx, [carrot_y]

    cmp dx, 184
    jl .car_floor
    mov byte [carrot_active], 0
    jmp .car_done

.car_floor:
    mov ax, bx
    add ax, 8
    push ax
    mov ax, dx
    add ax, 16
    push ax
    call get_tile
    call is_tile_solid
    jnc .car_bunny_test
    mov ax, dx
    add ax, 16
    and ax, 0xFFF0
    sub ax, 16
    mov [carrot_y], ax
    mov byte [carrot_sub_y], 0
    mov word [carrot_vy], 0

.car_bunny_test:
    mov ax, [bunny_x]
    sub ax, bx
    cmp ax, -14
    jl .car_done
    cmp ax, 14
    jg .car_done

    mov ax, [bunny_y]
    cmp byte [bunny_form], 2
    jne .car_y_chk
    add ax, 16
.car_y_chk:
    sub ax, dx
    cmp ax, -16
    jl .car_done
    cmp ax, 16
    jg .car_done

    mov byte [carrot_active], 0
    push 1000
    call add_score
    cmp byte [bunny_form], 2
    je .car_done
    mov byte [bunny_form], 2
    mov byte [bunny_hp], 2
    sub word [bunny_y], 16