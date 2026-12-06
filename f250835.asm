.car_done:
    pop dx
    pop bx
    pop ax
    ret

update_enemies:
    push ax
    push bx
    push cx
    push dx
    push si

    mov si, enemy_table
    mov cx, MAX_ENEMIES
 ; array contain enemy records 
.en_loop:
    cmp byte [si], ENEMY_NONE
    jne .en_exists
    jmp .next_enemy
    ; actice enimies 
.en_exists:

    mov bx, [si+2]

    cmp byte [si+1], ESTATE_INACTIVE
    jne .en_active
    mov ax, [camera_x]
    add ax, 336
    cmp bx, ax
    jle .activate_en
    jmp .next_enemy
.activate_en:
    mov byte [si+1], ESTATE_ACTIVE
  ; handle defeated enemies 
.en_active:
    cmp byte [si+1], ESTATE_FLAT
    jne .en_move
    dec word [si+12]
    jnz .flat_keep
    mov byte [si], ENEMY_NONE
.flat_keep:
    jmp .next_enemy

.en_move:
    cmp word [si+12], 0
    je .do_move
    dec word [si+12]
 ; move enemies 
.do_move:
    mov bx, [si+8]
    add [si+4], bl
    mov al, bh
    cbw
    adc [si+2], ax

    mov bx, [si+2]
    mov dx, [si+5]

    ; check wall and pipes 
    mov ax, bx
    cmp word [si+8], 0
    jne .en_has_vx
    jmp .en_gravity
.en_has_vx:
    jl .en_chk_left_wall
    add ax, 15                  ; Right front edge
    jmp .en_do_wall_chk
.en_chk_left_wall:
    ; Left front edge = bx
.en_do_wall_chk:
    push ax
    mov ax, dx
    add ax, 8
    push ax
    call get_tile   ; check fron tof enemy is wall 
    call is_tile_solid
    jnc .en_chk_ditch_edge

    ; reverse if wall 
    neg word [si+8]
    mov bx, [si+2]
    cmp word [si+8], 0
    jl .en_snap_left
    and bx, 0xFFF0
    add bx, 16
    mov [si+2], bx
    jmp .en_gravity
.en_snap_left:
    add bx, 15
    and bx, 0xFFF0
    sub bx, 16
    mov [si+2], bx
    jmp .en_gravity

.en_chk_ditch_edge:
    ; check pit Normal walking enemies turn back before falling into pits!
    cmp byte [si+1], ESTATE_SLIDING
    jne .en_chk_gnd_ledge
    jmp .en_gravity             ; Sliding shells fly across or into pits
.en_chk_gnd_ledge:
    cmp word [si+10], 0
    je .en_do_ledge_chk
    jmp .en_gravity             ; Only check ledge when standing on ground
.en_do_ledge_chk:

    mov ax, [si+2]
    cmp word [si+8], 0
    jl .en_ditch_left
    add ax, 15                  ; Look ahead at right toe
    jmp .en_ditch_tile
.en_ditch_left:
    ; Look ahead at left toe (ax = [si+2])
.en_ditch_tile:
    push ax
    mov ax, [si+5]
    add ax, 16                  ; Tile directly beneath front toe
    push ax
    call get_tile
    call is_tile_solid
    jnc .en_turn_from_ditch
    jmp .en_gravity             ; Solid ground ahead -> keep walking

.en_turn_from_ditch:
    ; Ditch ahead! Turn around so enemy doesn't commit suicide in pit
    neg word [si+8]
    mov ax, [si+8]
    cmp ax, 0
    jl .en_step_back_left
    add word [si+2], 2
    jmp .en_gravity
.en_step_back_left:
    sub word [si+2], 2
 ; gravity for vertical velocity 
.en_gravity:
    mov bx, [si+10]
    add bx, GRAVITY
    mov [si+10], bx
    add [si+7], bl
    mov al, bh
    cbw
    adc [si+5], ax

    mov bx, [si+2]
    mov dx, [si+5]  ; check flooor to remove it fall ememy 
    cmp dx, 184
    jl .en_floor
    mov byte [si], ENEMY_NONE
    jmp .next_enemy

.en_floor:
    mov ax, bx
    add ax, 8
    push ax
    mov ax, dx
    add ax, 16
    push ax
    call get_tile
    call is_tile_solid
    jnc .en_shell_vs_enemy
    mov ax, dx
    add ax, 16
    and ax, 0xFFF0
    sub ax, 16
    mov [si+5], ax
    mov byte [si+7], 0
    mov word [si+10], 0

.en_shell_vs_enemy:
    ; If this enemy is a Sliding Shell, knock out any other enemy it hits!
    cmp byte [si], ENEMY_SHELL
    jne .en_bunny_collide
    cmp byte [si+1], ESTATE_SLIDING
    jne .en_bunny_collide

    push cx
    push di
    mov di, enemy_table  ; point to another emeny 
    mov cx, MAX_ENEMIES
    ; cmp x y pos with other emeny pos (collied )
.shl_hit_loop:
    cmp di, si
    je .shl_next
    cmp byte [di], ENEMY_NONE ; overlap enemy remove 
    je .shl_next
    mov ax, [si+2]
    sub ax, [di+2]
    cmp ax, -14
    jl .shl_next
    cmp ax, 14
    jg .shl_next
    mov ax, [si+5]
    sub ax, [di+5]
    cmp ax, -14
    jl .shl_next
    cmp ax, 14
    jg .shl_next

    mov byte [di], ENEMY_NONE
    push 200
    call add_score
.shl_next:
    add di, ENEMY_REC_SIZE
    dec cx
    jnz .shl_hit_loop
    pop di
    pop cx
 ; cmp bunny and enemy position 
.en_bunny_collide:
    mov bx, [si+2]
    mov dx, [si+5]
    mov ax, [bunny_x]
    sub ax, bx
    cmp ax, -12
    jge .x_ov_ok1
    jmp .next_enemy
.x_ov_ok1:
    cmp ax, 12
    jle .x_ov_ok2
    jmp .next_enemy
.x_ov_ok2:

    mov ax, [bunny_y]
    cmp byte [bunny_form], 2
    jne .m_h16
    add ax, 16
.m_h16:
    sub ax, dx
    cmp ax, -14
    jge .y_ov_ok1
    jmp .next_enemy
.y_ov_ok1:
    cmp ax, 14
    jle .y_ov_ok2
    jmp .next_enemy
.y_ov_ok2:

    ; bunny kicks stationary shell 
    cmp byte [si], ENEMY_SHELL
    jne .test_stomp
    cmp byte [si+1], ESTATE_ACTIVE
    jne .test_stomp
    mov byte [si+1], ESTATE_SLIDING ; if enemy is stat shell 
    mov word [si+12], 8
    mov word [si+8], SHELL_SPD
    mov ax, [bunny_x]  ; which direction it shoould move 
    cmp ax, [si+2]
    jl .kick_ok
    neg word [si+8]
.kick_ok:
    push 400
    call add_score
    jmp .next_enemy
 ; bunny stomps enemy 
.test_stomp:
    cmp word [bunny_vy], 0
    jle .hurt_bunny
    mov ax, [bunny_y]
    cmp byte [bunny_form], 2
    jne .stomp_y_ok
    add ax, 16
.stomp_y_ok:
    cmp ax, dx
    jg .hurt_bunny
    ; if bunny is above enemy 
    mov word [bunny_vy], STOMP_BOUNCE
    call award_stomp_points

    cmp byte [si], ENEMY_HEDGEHOG
    jne .stomp_beetle
    mov byte [si+1], ESTATE_FLAT ; enemy type if flattened 
    mov word [si+8], 0
    mov word [si+12], 18
    jmp .next_enemy

.stomp_beetle:  ; turns into stationary shell 
    mov byte [si], ENEMY_SHELL
    mov byte [si+1], ESTATE_ACTIVE
    mov word [si+8], 0
    jmp .next_enemy

.hurt_bunny: ; bunny hurts 
    cmp word [bunny_invuln], 0
    je .chk_en_stun
    jmp .next_enemy
.chk_en_stun:
    cmp word [si+12], 0
    je .do_hurt_bunny
    jmp .next_enemy
.do_hurt_bunny:
    call damage_bunny

.next_enemy:
    add si, ENEMY_REC_SIZE
    dec cx
    jz .en_all_done
    jmp .en_loop
.en_all_done:

    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
    ; manages player consective stomp rewards 
award_stomp_points:
    push ax
    push bx

    xor bx, bx
    mov bl, [stomp_chain]
    cmp bl, 10
    jge .stomp_1up
    shl bx, 1 ; if below 10 
    push word [stomp_table + bx]
    call add_score
    inc byte [stomp_chain] ; if reach 10 extra life 
    jmp .asp_done

.stomp_1up:
    cmp byte [lives_count], 99
    jge .asp_done
    inc byte [lives_count]

.asp_done:
    pop bx
    pop ax
    ret
 ; big or small bunny 
damage_bunny:
    cmp byte [bunny_form], 2
    jne .kill_small
; if big bunny temporary damag 
    mov byte [bunny_form], 1
    mov byte [bunny_hp], 1
    add word [bunny_y], 16
    mov word [bunny_invuln], 36
    ret

.kill_small:
    mov byte [bunny_hp], 0
    mov byte [game_state], STATE_DYING
    mov word [state_timer], 28
    mov word [bunny_vy], 0xFA00
    ret

trigger_pit_death:
    mov byte [bunny_hp], 0
    mov byte [game_state], STATE_DYING
    mov word [state_timer], 20
    mov word [bunny_vy], 0x0300
    ret
 ; winning animation 
trigger_win_sequence:
    mov byte [game_state], STATE_WINSEQ
    mov word [state_timer], 36
    mov ax, [bunny_y] ; check unny vertical position 
    shr ax, 4
    cmp ax, 3
    jle .pts_5000
    cmp ax, 4
    je .pts_2000
    cmp ax, 5
    je .pts_800
    cmp ax, 7
    jle .pts_400
    push 100
    call add_score
    ret
.pts_5000:
    push 5000
    call add_score
    ret
.pts_2000:
    push 2000
    call add_score
    ret
.pts_800:
    push 800
    call add_score
    ret
.pts_400:
    push 400
    call add_score
    ret
 
; HUD & GAME STATE MACHINE (Modules 13, 14, 15)

draw_hud:
    push ax
 ; draws rectangle at top of screen 
    push 0
    push 0
    push SCREEN_W
    push 16
    push COL_BLACK
    call fill_rect

    push 8
    push 0
    push str_hud_lbl
    push COL_WHITE
    call draw_string

    push 8
    push 8
    push 6
    push word [score_high]
    push word [score_low]
    call draw_number_padded

    push 80
    push 8
    push 2
    push 0
    xor ax, ax
    mov al, [coins_count]
    push ax
    call draw_number_padded

    push 120
    push 8
    push str_world_val
    push COL_WHITE
    call draw_string

    push 168
    push 8
    push 3
    push 0
    push word [time_left]
    call draw_number_padded

    push 216
    push 8
    push 2
    push 0
    xor ax, ax
    mov al, [lives_count]
    push ax
    call draw_number_padded

    push 264
    push 8
    push 8
    push 7
    push COL_RED
    call fill_rect
  ; health bar 
    mov ax, COL_DARK_GRAY
    cmp byte [bunny_hp], 2
    jne .draw_h2
    mov ax, COL_RED
.draw_h2:
    push 276
    push 8
    push 8
    push 7
    push ax
    call fill_rect

    pop ax
    ret
 ; draw actual game 
render_gameplay_world:
    push ax
    push bx
    push cx
    push si

    push COL_BLUE_SKY
    call clear_buffer

    call draw_visible_map

    cmp byte [carrot_active], 1
    jne .draw_enemies
    mov ax, [carrot_x]
    sub ax, [camera_x] ; convert enmy x to screen x 
    cmp ax, -16
    jle .draw_enemies
    cmp ax, 320
    jge .draw_enemies
    push ax
    push word [carrot_y]
    push 16
    push spr_carrot
    push 0
    call draw_sprite

.draw_enemies:
    mov si, enemy_table
    mov cx, MAX_ENEMIES
.ren_en_loop:
    cmp byte [si], ENEMY_NONE
    je .ren_next_en

    mov ax, [si+2]
    sub ax, [camera_x]
    cmp ax, -16
    jle .ren_next_en
    cmp ax, 320
    jge .ren_next_en

    push ax
    push word [si+5]
    push 16

    mov bx, spr_hedgehog
    cmp byte [si], ENEMY_BEETLE
    jne .chk_shl
    mov bx, spr_beetle
    jmp .push_en_spr
.chk_shl:
    cmp byte [si], ENEMY_SHELL
    jne .push_en_spr
    mov bx, spr_shell
.push_en_spr:
    push bx
    push 0
    call draw_sprite

.ren_next_en:
    add si, ENEMY_REC_SIZE
    dec cx
    jz .ren_en_done
    jmp .ren_en_loop
.ren_en_done:  ; bunny bink in damage 

    cmp word [bunny_invuln], 0
    je .draw_bunny
    test word [tick_counter], 1
    jnz .skip_bunny_draw

.draw_bunny:
    mov ax, [bunny_x]
    sub ax, [camera_x]
    push ax
    push word [bunny_y]

    cmp byte [bunny_form], 2
    je .draw_big_form

    push 16
    push spr_small_bunny
    jmp .finish_bunny_draw

.draw_big_form:
    push 32
    push spr_big_bunny

.finish_bunny_draw:
    xor cx, cx
    mov cl, [bunny_dir]
    push cx
    call draw_sprite

.skip_bunny_draw:
    call draw_hud

    pop si
    pop cx
    pop bx
    pop ax
    ret

; State Handlers (Module 14 & 15)
 
state_title_proc:
    push COL_BLUE_SKY
    call clear_buffer

    push 0
    push 168
    push 320
    push 32
    push COL_GREEN
    call fill_rect

    push 140
    push 152
    push 16
    push spr_small_bunny
    push 0
    call draw_sprite

    push 168
    push 136
    push 32
    push spr_big_bunny
    push 1
    call draw_sprite

    push 88
    push 40
    push str_title1
    push COL_WHITE
    call draw_string

    push 120
    push 85
    push str_start
    push COL_YELLOW
    call draw_string

    push 120
    push 105
    push str_exit
    push COL_WHITE
    call draw_string

    push 56
    push 180
    push str_team
    push COL_WHITE
    call draw_string

    mov ax, 85
    cmp byte [menu_choice], 1
    jne .draw_cursor
    mov ax, 105
.draw_cursor:
    push 104
    push ax
    push '>'
    push COL_RED
    call draw_char_8x8

    cmp byte [key_states + KEY_UP], 1
    jne .chk_dn
    mov byte [menu_choice], 0
.chk_dn:
    cmp byte [key_states + KEY_DOWN], 1
    jne .chk_ent
    mov byte [menu_choice], 1
.chk_ent:
    cmp byte [key_states + KEY_ENTER], 1
    jne .chk_esc
    cmp byte [menu_choice], 0
    jne .do_exit
    call new_game
    mov byte [game_state], STATE_PLAYING
    ret
.chk_esc:
    cmp byte [key_states + KEY_ESC], 1
    jne .title_ret
.do_exit:
    mov byte [game_state], STATE_EXIT
.title_ret:
    ret
; gameplay update procedure.
state_playing_proc:
    cmp byte [key_states + KEY_F1], 1
    jne .chk_f2
    mov word [time_left], 5
.chk_f2:
    cmp byte [key_states + KEY_F2], 1
    jne .chk_pause
    mov byte [coins_count], 99

.chk_pause:
    cmp byte [key_states + KEY_P], 1
    jne .p_unlocked
    cmp byte [p_key_locked], 1
    je .chk_esc_play
    mov byte [p_key_locked], 1
    mov byte [game_state], STATE_PAUSED
    ret
.p_unlocked:
    mov byte [p_key_locked], 0

.chk_esc_play:
    cmp byte [key_states + KEY_ESC], 1
    jne .step_frame
    mov byte [game_state], STATE_TITLE
    ret

.step_frame:
    call update_bunny_physics
    call update_enemies
    call update_carrot

    cmp word [bunny_invuln], 0
    je .chk_sec
    dec word [bunny_invuln]

.chk_sec:
    cmp byte [sec_ticks], 18
    jb .do_cam
    mov byte [sec_ticks], 0
    cmp word [time_left], 0
    je .time_zero
    dec word [time_left]
    jmp .do_cam
.time_zero:
    call damage_bunny

.do_cam:
    call update_camera
    call render_gameplay_world
    ret

state_paused_proc:
    call render_gameplay_world
    push 56
    push 96
    push str_paused
    push COL_YELLOW
    call draw_string

    cmp byte [key_states + KEY_P], 1
    jne .p_rel
    cmp byte [p_key_locked], 1
    je .pause_ret
    mov byte [p_key_locked], 1
    mov byte [game_state], STATE_PLAYING
    ret
.p_rel:
    mov byte [p_key_locked], 0
.pause_ret:
    ret
; gravity to the bunny and displays the death animation
state_dying_proc:
    mov bx, [bunny_vy]
    add bx, GRAVITY
    mov [bunny_vy], bx
    add [bunny_sub_y], bl
    mov al, bh
    cbw
    adc [bunny_y], ax

    call render_gameplay_world
    dec word [state_timer]
    jnz .dying_ret

    dec byte [lives_count]
    cmp byte [lives_count], 0
    jg .go_lifelost
    mov byte [game_state], STATE_GAMEOVER
    ret
.go_lifelost:
    mov byte [game_state], STATE_LIFELOST
    mov word [state_timer], 36
.dying_ret:
    ret
; displays the remaining lives 
state_lifelost_proc:
    push COL_BLACK
    call clear_buffer
    push 56
    push 90
    push str_lifelost
    push COL_WHITE
    call draw_string

    push 248
    push 90
    push 2
    push 0
    xor ax, ax
    mov al, [lives_count]
    push ax
    call draw_number_padded

    dec word [state_timer]
    jnz .ll_ret
    call reset_level
    mov byte [game_state], STATE_PLAYING
.ll_ret:
    ret
; bunny toward the goal 
state_winseq_proc:
    cmp word [bunny_y], 144
    jge .slide_done
    add word [bunny_y], 2
.slide_done:
    call render_gameplay_world
    dec word [state_timer]
    jnz .win_ret

    mov ax, [time_left]
    mov bx, 50
    mul bx
    push ax
    call add_score
    mov byte [game_state], STATE_COMPLETE
.win_ret:
    ret
; final completion or game-over screen 
state_complete_proc:
    push COL_BLACK
    call clear_buffer
    push 52
    push 80
    push str_complete
    push COL_YELLOW
    call draw_string

    push 88
    push 100
    push str_timebonus
    push COL_WHITE
    call draw_string

    push 136
    push 120
    push 6
    push word [score_high]
    push word [score_low]
    call draw_number_padded

    cmp byte [key_states + KEY_ENTER], 1
    jne .comp_ret
    mov byte [game_state], STATE_TITLE
.comp_ret:
    ret

state_gameover_proc:
    push COL_BLACK
    call clear_buffer
    push 68
    push 88
    push str_gameover
    push COL_RED
    call draw_string

    push 136
    push 110
    push 6
    push word [score_high]
    push word [score_low]
    call draw_number_padded

    cmp byte [key_states + KEY_ENTER], 1
    jne .go_ret
    mov byte [game_state], STATE_TITLE
.go_ret:
    ret
; initial enemy information into enemy_table and sets their states to inactive.
reset_level:
    push ax
    push bx
    push cx
    push si
    push di
    push ds
    push es

    push cs
    pop ds
    push cs
    pop es

    call reset_map

    mov word [bunny_x], 32
    mov byte [bunny_sub_x], 0
    mov word [bunny_y], 144
    mov byte [bunny_sub_y], 0
    mov word [bunny_vx], 0
    mov word [bunny_vy], 0
    mov byte [bunny_on_gnd], 1
    mov byte [bunny_dir], 0
    mov byte [bunny_form], 1
    mov byte [bunny_hp], 1
    mov word [bunny_invuln], 0
    mov byte [stomp_chain], 0

    mov word [camera_x], 0
    mov word [time_left], 300
    mov byte [sec_ticks], 0
    mov byte [carrot_active], 0

    mov si, initial_enemies
    mov di, enemy_table
    mov cx, MAX_ENEMIES
.init_en_loop:
    mov al, [si]
    mov [di], al
    mov byte [di+1], ESTATE_INACTIVE

    xor ax, ax
    mov al, [si+1]
    shl ax, 4
    mov [di+2], ax
    mov byte [di+4], 0

    xor ax, ax
    mov al, [si+2]
    shl ax, 4
    mov [di+5], ax
    mov byte [di+7], 0

    mov word [di+8], -HEDGEHOG_SPD
    cmp byte [si], ENEMY_BEETLE
    jne .en_spd_ok
    mov word [di+8], -BEETLE_SPD
.en_spd_ok:
    mov word [di+10], 0
    mov word [di+12], 0

    add si, 3
    add di, ENEMY_REC_SIZE
    dec cx
    jnz .init_en_loop

    pop es
    pop ds
    pop di
    pop si
    pop cx
    pop bx
    pop ax
    ret
; starts a completely new game
new_game:
    mov word [score_low], 0
    mov word [score_high], 0
    mov byte [coins_count], 0
    mov byte [lives_count], 3
    call reset_level
    ret
