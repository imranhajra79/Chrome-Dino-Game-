[org 0x0100]

jmp start

game_title_msg: db "CHROME DINO GAME", 0
student_info_msg: db "Name: HAJRA IMRAN | Roll No: 25L-0529", 0
semester_msg: db "Semester: 3rd", 0
intro_msg: db "PRESS S TO START", 0
pause_hint_msg: db "PRESS P TO PAUSE THE GAME", 0
replay_msg: db "PRESS S TO REPLAY", 0

score: dw 0
score_flag: dw 0

tick_counter: dw 0
dino_frame: dw 0 ;used to alternate running legs
dino_animation: dw 0
road_timer: dw 0

cloud1_pos   dw 816
cloud2_pos   dw 1016
cloud3_pos   dw 894
cloud4_pos   dw 1094
cloud_timer: dw 0

cactus_position: dw 3504
cactus_type: dw 1
cactus_delay: dw 0
cactus_timer: dw 0

seed: dw 0xA35F
flag: dw 0

dino_base: dw 2720 ;top-left offset of dino
jump_state: dw 0  ;0 = grounded, 1 = going up, 2 = going down
jump_height: dw 0 ;current upward shift in bytes
jump_timer: dw 0

old_functionality: dd 0
old_kbd: dd 0
esc_flag: dw 0
exit_confirm_msg: db "Are you sure you want to exit the game? (Y/N)", 0
pause_msg: db "If you want to resume press 'R' OR If you want to restart press 'S'", 0
final_score_msg: db "FINAL SCORE: ", 0

; --- BACKGROUND MUSIC (1st MP3: Chiptune Loop) ---
bg_music_index: dw 0
bg_music_timer: dw 0

; Frequency divisors = 1193180 / Hz (0 = rest, 0xFFFF = loop back to start)
; Melody transcribed from your 1st clip (C5=2280, D5=2031, E5=1809, F5=1708, G5=1521, A5=1355, C6=1140)
bg_music_notes:
    dw 1809, 1521, 1355, 1521, 1809, 2280, 2031, 1809, 0
    dw 1521, 1355, 1140, 1355, 1521, 1809, 2031, 2280, 0
    dw 1809, 1708, 1521, 1355, 1521, 1809, 2031, 1521, 0
    dw 1355, 1521, 1809, 2280, 2031, 2280, 0
    dw 0xFFFF

;duration in timer ticks
bg_music_durations:
    dw 2, 2, 2, 2, 2, 2, 2, 3, 1
    dw 2, 2, 2, 2, 2, 2, 2, 3, 1
    dw 2, 2, 2, 2, 2, 2, 2, 3, 1
    dw 2, 2, 2, 2, 2, 4, 2

;-----JUMP SOUND EFFECT-----
sfx_active: dw 0
sfx_index:  dw 0
sfx_notes:  dw 2400, 1400, 900, 0xFFFF  ;fast rising pitch sweep (1 tick each)
;=====================================================================
;=====================================================================
;=====================================================================
start:
mov ax, 0xb800
mov es, ax

call print_intro_screen

key_pressed:
mov ah, 00h
int 16h             ;wait for key press
cmp al, 's'
je real_starting
cmp al, 'S'
je real_starting
cmp al, 27  ;allow ESC to quit right from the menu
je real_starting
jmp key_pressed
	
real_starting:	
;--- SEED DYNAMICALLY ONCE AT STARTUP ---
mov ah, 00h ;timer interrupt,system timer
int 1Ah ;returns tick count in CX:DX
mov [seed], dx ;initialize unique seed once

;draw static screen oncqe
call static_printing
;hook Timer Interrupt (INT 1Ch)
call init_game
;=====================================================================
main_loop:
;1.check ESC flag set by INT 09h
cmp word [esc_flag], 1
je handle_esc_prompt

;2.check collision flag
cmp word [flag], 1
je handle_game_over

;3.non-blocking key check for Spacebar jump or 'P' pause
mov ah, 01h
int 16h
jz main_loop

mov ah, 00h
int 16h
cmp al, 'p'
je handle_pause
cmp al, 'P'
je handle_pause

cmp al, ' '
jne main_loop

cmp word [jump_state], 0
jne main_loop
mov word [jump_state], 1
mov word [sfx_active], 1        ; Trigger 2nd clip (jump pop SFX)
mov word [sfx_index], 0
jmp main_loop

handle_pause:
call unhook_timer ;freeze timer & keyboard interrupts while paused

;display centered pause message on Row 12 (offset 1934 centers a 66-char string)
mov ah, 0x3F
mov di, 1934
mov si, pause_msg
call print_str_at

pause_wait_key:
mov ah, 00h
int 16h
cmp al, 'r'
je resume_game
cmp al, 'R'
je resume_game
cmp al, 's'
je restart_game_fully           ; Reuses your existing full reset routine!
cmp al, 'S'
je restart_game_fully
jmp pause_wait_key

resume_game:
; Erase the 66-character pause message with background cyan blocks (0x03DB)
mov di, 1934
mov cx, 66
clear_pause_msg:
mov word [es:di], 0x03DB
add di, 2
loop clear_pause_msg

;re-hook interrupts and continue from exact state
call init_game
jmp main_loop
	
handle_esc_prompt:
call unhook_timer  ;pause timer while asking
call background
mov di, 3520
call printing_line
push word[cactus_position]
call print_cactus_group
mov ah, 0x3F
mov di, 1958  ;row 12 centered-ish
mov si, exit_confirm_msg
call print_str_at

esc_wait_yn:
mov ah, 00h  ;software interrupt INT 16h for Y/N input
int 16h
cmp al, 'y'
je confirm_exit_with_score
cmp al, 'Y'
je confirm_exit_with_score

;resume game where it stopped
mov word [esc_flag], 0
call background
call static_printing
call init_game
jmp main_loop

confirm_exit_with_score:
call background
mov di, 3520
call printing_line
push word[cactus_position]
call print_cactus_group

mov ah, 0x3F
mov di, 1970
mov si, final_score_msg
call print_str_at
;print 5-digit score
push 1996
call print_final_score   ;or set di=1996 before your digit loop
jmp restore_and_exit
	
;1.check if collision occurred (checked continuously)
cmp word [flag], 1
je handle_game_over

;2.check if a key was pressed
mov ah, 01h
int 16h
jz main_loop  ;if no key is pressed

;3.key was pressed
mov ah, 00h
int 16h ;keyboard interrupt
cmp al, 27 ;ESC key
je exit_program
cmp al,' ' ;spacebar for jump
jne main_loop

;jump will only happen if dino is currewntly on ground
cmp word [jump_state], 0
jne main_loop
mov word [jump_state], 1
jmp main_loop

handle_game_over:
call unhook_timer
call print_game_over_screen

game_over_wait_key:
mov ah, 00h
int 16h
cmp al, 's'
je restart_game_fully
cmp al, 'S'
je restart_game_fully
cmp al, 27  ;allow ESC to quit
je restore_and_exit
jmp game_over_wait_key

restart_game_fully:
;reset variables
mov word [cactus_position], 3504
mov word [cactus_type], 1
mov word [cactus_delay], 0
mov word [tick_counter], 0
mov word [score],0
mov word[score_flag],0
mov word [flag], 0
mov word [dino_base], 2720
mov word [jump_state], 0
mov word [jump_height], 0
mov word [jump_timer], 0
    
;redraw and re-hook timer
call background
call static_printing
call init_game
jmp main_loop
    
restore_and_exit:
call unhook_timer
exit_program:
mov ax, 0x4C00
int 0x21	
;=====================================================================
;TIMER INTERRUPT HANDLER (runs automatically on every clock tick)

timer_handler:
push ax
push bx
push cx
push dx
push ds
push es

;make sure DS points to data segment if needed
push cs
pop ds

mov ax,0xb800
mov es,ax

;increment tick counter
inc word [tick_counter]

;------------------MULTITASKING AUDIO (SFX + BGM)-----------
call update_audio
;------------------CACTUS MOVEMENT-------------------------
inc word [cactus_timer]
cmp word [cactus_timer], 1 ;match road speed (move every 1 or 2 ticks)
jl skip_cactus_movement

mov word [cactus_timer], 0
call move_cactus
cmp word [score_flag], 1
jne no_score_update
mov word [score_flag], 0
call printing_score
no_score_update:
call check_collision

skip_cactus_movement:
;------------------CLOUD MOVEMENT-------------------------
inc word[cloud_timer]
cmp word [cloud_timer],6
jl skip_cloudmovement

mov word[cloud_timer],0
call move_clouds

skip_cloudmovement:
;------------------ROAD-------------------------
inc word [road_timer]
cmp word[road_timer],1
jl skip_roadmovement

mov word[road_timer],0
call move_road

skip_roadmovement:
;------------------JUMP MOVEMENT-------------------------
cmp word [jump_state], 0
je normal_leg_movement

inc word [jump_timer]
cmp word [jump_timer], 2  ;adjust jump speed (higher = slower)
jl skip_movement

mov word [jump_timer], 0
call update_jump
jmp skip_movement
;------------------LEG MOVEMENT-------------------------
normal_leg_movement:
inc word[dino_frame]
cmp word[dino_frame],2
jl skip_movement

mov word[dino_frame],0
mov ax,[dino_animation]
xor ax,1
mov [dino_animation],ax

cmp ax,0
je draw1

call printing_character
call leg_poseB
jmp skip_movement

draw1:
call printing_character
call leg_poseA

skip_movement:
pop es
pop ds
pop dx
pop cx
pop bx
pop ax

;chain to the old timer handler
jmp far [cs:old_functionality]

;chain to the old timer handler
jmp far [cs:old_functionality]
;=====================================================================
;KEYBOARD HARDWARE INTERRUPT HANDLER (INT 09h)

kbd_handler:
push ax
push ds
push cs
pop ds

in al, 0x60  ;read keyboard scancode
cmp al, 0x01  ;ESC press scancode?
jne chain_old_kbd
mov word [esc_flag], 1

chain_old_kbd:
pop ds
pop ax
jmp far [cs:old_kbd]
;=====================================================================
init_game:
push ax
push es

mov ax, 0
mov es, ax

cli
;save old INT 1Ch
mov ax, [es:1Ch*4]            
mov [old_functionality], ax
mov ax, [es:1Ch*4 + 2]        
mov [old_functionality + 2], ax  ;fixed offset storage!

;new timer handler
mov word [es:1Ch*4], timer_handler
mov word [es:1Ch*4 + 2], cs

mov ax, [es:09h*4]
mov [old_kbd], ax
mov ax, [es:09h*4 + 2]
mov [old_kbd + 2], ax

mov word [es:09h*4], kbd_handler
mov word [es:09h*4 + 2], cs

sti

pop es
pop ax
ret
; =====================================================================
background:
mov di,0
bg_loop:
mov word[es:di],0x03DB  ;dark blue:0x01DB (for night mode)
add di,2
cmp di,4000
jne bg_loop
ret 
; =====================================================================
sun:
;row 1
mov di,286
mov word[es:di],0x3EDB ;yellow block
add di,2
mov word[es:di],0x3EDB
add di,2
mov word[es:di],0x3EDB
add di,2
mov word[es:di],0x3EDB

;row 2
mov di,446
mov word[es:di],0x3EDB
add di,2
mov word[es:di],0x3EDB
add di,2
mov word[es:di],0x3EDB
add di,2
mov word[es:di],0x3EDB

ret
;=====================================================================
printing_line:
push cx
mov cx,0
linee1:
mov word[es:di],0x3F16
add di,2
cmp di,3680
jne linee1

linee2:
cmp cx,1
je linee201

mov cx,1
mov word[es:di],0x3F2A ;*
add di,4
cmp di,3840
je line_exit
mov word[es:di],0x3F27 ;'
add di,6
cmp di,3840
je line_exit
jne linee2

linee201:
mov cx,0
mov word[es:di],0x3F07 ;.
add di,4
cmp di,3840
je line_exit
mov word[es:di],0x3F22 ;"
add di,6
cmp di,3840
je line_exit
jne linee2

line_exit:
pop cx
ret
;=====================================================================
move_road:
push ax
push cx
push di
push si

;starting video memory offset for the road (row 22,column 0=3520)
mov di, 3680            
mov ax, [es:di] ;save the first character
;shift the entire road row one position to the left
mov cx, 79
mov si, di
add si, 2 ;si points to the second character

shift_road_loop:
mov dx, [es:si]         
mov [es:di], dx         
add di, 2
add si, 2
loop shift_road_loop

;put the wrapped character at the far right edge of the road
mov [es:di], ax

pop si
pop di
pop cx
pop ax
ret
;=====================================================================
printing_character:
;rows 17-21, road is on row 22
push bx
push cx
push dx
mov ax,30DBh ;full block
mov bx,30DFh ;upper half block
mov dx,30DCh ;lower half block
mov cx,0FDCh ;eye

;Line 17: top of head + eye
mov di,[dino_base]
mov [es:di+8],ax
mov [es:di+10],cx
mov [es:di+12],ax
mov [es:di+14],ax

;Line 18: head + chin
mov di,[dino_base]
add di,160
mov [es:di+8],ax
mov [es:di+10],ax
mov [es:di+12],ax
mov [es:di+14],bx

;Line 19: neck + upper body + tail
mov di,[dino_base]
add di,320
mov [es:di+2],ax
mov [es:di+4],dx
mov [es:di+6],ax
mov [es:di+8],ax
mov [es:di+10],ax
mov [es:di+12],ax
mov [es:di+14],bx

;Line 20: lower body + tail
mov di,[dino_base]
add di,480
mov [es:di+2],bx
mov [es:di+4],ax
mov [es:di+6],ax
mov [es:di+8],ax
mov [es:di+10],ax
mov [es:di+12],ax

pop dx
pop cx
pop bx
ret
;=====================================================================
leg_poseA:
push bx
push dx
mov ax,30DBh ;full block
mov bx,30DFh ;upper half block
mov dx,30DCh ;lower half block

;Line 21: legs with feet
mov di,[dino_base]
add di,640
mov [es:di+6],ax
mov [es:di+8],dx
mov [es:di+10],ax
mov [es:di+12],dx

pop dx
pop bx
ret
;=====================================================================
clear_dino:
push ax
push di
mov ax,0x03DB ;background color
mov di,[dino_base]
;line 17
mov [es:di],ax
mov [es:di+2],ax
mov [es:di+4],ax
mov [es:di+6],ax
mov [es:di+8],ax
mov [es:di+10],ax
mov [es:di+12],ax
mov [es:di+14],ax

;line 18
add di,160
mov [es:di+2],ax
mov [es:di+4],ax
mov [es:di+6],ax
mov [es:di+8],ax
mov [es:di+10],ax
mov [es:di+12],ax
mov [es:di+14],ax

;line 19
add di,160
mov [es:di+2],ax
mov [es:di+4],ax
mov [es:di+6],ax
mov [es:di+8],ax
mov [es:di+10],ax
mov [es:di+12],ax
mov [es:di+14],ax

;line 20
add di,160
mov [es:di+2],ax
mov [es:di+4],ax
mov [es:di+6],ax
mov [es:di+8],ax
mov [es:di+10],ax
mov [es:di+12],ax
mov [es:di+14],ax

;line 21
add di,160
mov [es:di+2],ax
mov [es:di+4],ax
mov [es:di+6],ax
mov [es:di+8],ax
mov [es:di+10],ax
mov [es:di+12],ax
mov [es:di+14],ax

pop di
pop ax
ret
;=====================================================================
leg_poseB:
push bx
push dx
mov ax,30DBh ;full block
mov bp,3020h ;upper half block
mov dx,30DCh ;lower half block

;Line 21: legs with feet
mov di,[dino_base]
add di,640
mov [es:di+6],bp    ;clear old leg A
mov [es:di+8],ax
mov [es:di+10],dx
mov [es:di+12],bp  ;clear old leg A

pop dx
pop bx
ret
;=====================================================================
printing_score:
push ax
push bx
push cx
push dx
push di

mov di, 460
mov ax, [score]
mov bx, 10
mov cx, 5

calc_score:
xor dx, dx
div bx  ;ax = quotient, dx = remainder (0..9)
push dx
loop calc_score

mov cx, 5
draw_score:
pop dx
add dl, '0' ;convert to ascii
mov dh, 0x3F
mov [es:di], dx
add di, 2
loop draw_score

pop di
pop dx
pop cx
pop bx
pop ax
ret
;=====================================================================
print_clouds:
push bp
mov bp,sp
mov cx,[bp+4]
mov di,[bp+6]
mov ax,0xDB ;white block
mov ah,0x3F
sub cx,2 ;the first line of the cloud is like 2 less then original length to make it prewtty

;first small line
cloud_line1:
mov word[es:di],ax
add di,2
sub cx,1
jnz cloud_line1

mov di, [bp + 6] ;going back to original starting offset
add di, 160 ;move down
sub di, 2 ;shift left by 1
mov cx, [bp + 4]
	
;second long line of cloud
cloud_line2:
mov word[es:di],ax
add di,2
sub cx,1
jnz cloud_line2

pop bp
ret 4
;=====================================================================
move_clouds:
push ax
push cx
push di
push si

;starting video memory offset for the road (Row 5)
mov di, 800            
mov ax, [es:di] ;save the first character falling off the left
;shift the entire road row one position to the left
mov cx, 79
mov si, di
add si, 2 ;si points to the second character

shift_cloud_loop1:
mov dx, [es:si]         
mov [es:di], dx         
add di, 2
add si, 2
loop shift_cloud_loop1

;put the wrapped character at the far right edge of the road
mov [es:di], ax

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;upper row
mov di, 960            
mov ax, [es:di]

mov cx, 79
mov si, di
add si, 2

shift_cloud_loop2:
mov dx, [es:si]         
mov [es:di], dx         
add di, 2
add si, 2
loop shift_cloud_loop2

mov [es:di], ax
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;lower row
mov di, 1120            
mov ax, [es:di]

mov cx, 79
mov si, di
add si, 2

shift_cloud_loop3:
mov dx, [es:si]         
mov [es:di], dx         
add di, 2
add si, 2
loop shift_cloud_loop3

mov [es:di], ax

pop si
pop di
pop cx
pop ax
ret
;=====================================================================
static_printing:
call background
call sun
mov di,3520
call printing_line
call printing_character
call leg_poseA
call printing_score
;printing multiple clouds
;1
push word[cloud1_pos] ;location
push 5 ;width
call print_clouds
;2
push word[cloud2_pos] ;location
push 7 ;width
call print_clouds
;3
push word[cloud3_pos] ;location
push 5 ;width
call print_clouds
;4
push word[cloud4_pos] ;location
push 7 ;width
call print_clouds
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

push word[cactus_position]
call print_cactus_group
; push word[cactus_position]
; call clear_cactus
; call clear_dino
ret
;=====================================================================
print_cactus_group:
push bp
mov bp, sp
mov di, [bp+4] ;base location offset
mov cx, [cactus_type] ;1,2 or 3 cacti in this group

print_loop:
push cx
push di

;draw flower on Row 20
sub di, 160
mov word [es:di], 0x340F
add di, 160          

;draw trunk on Row 21
mov word [es:di], 0x32DB 
    
;draw base on Row 22
add di, 158
mov word [es:di], 0x32C8
add di, 2
mov word [es:di], 0x32DB
add di, 2
mov word [es:di], 0x32BC

pop di
pop cx

add di,6 ;shift 4 columns to the right for the next cactus
dec cx
jnz print_loop

pop bp
ret 2
;=====================================================================
clear_cactus_group:
push bp
mov bp, sp
mov di, [bp+4]      
mov cx, [cactus_type]

clear_loop:
push cx
push di

;erase flower on Row 20
sub di, 160
mov word [es:di], 0x03DB 
add di, 160          

;erase trunk on Row 21
mov word [es:di], 0x03DB 

;erase base on Row 22
add di, 158
cmp di, 3520 ;is this cell really on the road row?
jb clear_wrapped
mov word [es:di], 0x3F16 ; normal case: put the road back
jmp clear_base_next

clear_wrapped:
mov word [es:di], 0x03DB ;wrapped onto the end of row 21: cyan

clear_base_next:
add di, 2
mov word [es:di], 0x3F16
add di, 2
mov word [es:di], 0x3F16
	
pop di
pop cx

add di,6 ;shift to match the cluster width
dec cx
jnz clear_loop

pop bp
ret 2
;=====================================================================
move_cactus:
;1
;check if we are currently waiting in a random gap delay
cmp word [cactus_delay], 0
jle cactus_is_moving
dec word [cactus_delay]
ret

cactus_is_moving:
;2
;erase at current position
push word [cactus_position]
call clear_cactus_group

;3
;move left by 1 column (2 bytes)
sub word [cactus_position], 2

;4
;check if the group went past the left edge (Row 21 start = 3360)
cmp word [cactus_position], 3360
jge draw_group_now
;cactus passed the dino soo score will be incremented
mov ax, [cactus_type]
mov bx, 10
mul bx    ;ax = cactus_type * 10
add [score], ax
mov word [score_flag], 1


;mov word [cactus_position], 3504  ;reset to far right

;-----ROLL NEW RANDOM GAP & CLUSTER TYPE-----
mov word [cactus_position], 3504  ;reset to far right

;random generation of cactus group i.e. 1/2/3
mov bx, 3 ;range limit (0 to 2)
call get_random ;0,1,or 2 in AX
inc ax ;make it 1,2,or 3
mov [cactus_type], ax

;---RANDOM GAP DELAY (20 to 64 ticks)---
mov bx, 45  ;range limit (0 to 44)
call get_random  ;returns 0 to 44 in AX
add ax, 20    ;minimum delay of 20 ticks
mov [cactus_delay], ax
ret

draw_group_now:
;5
;redraw group at new position
push word [cactus_position]
call print_cactus_group
ret
;=====================================================================
update_jump:
push ax
;erase dino at its current position
call clear_dino

cmp word [jump_state], 1
je going_up
cmp word [jump_state], 2
je going_down
jmp jump_done

going_up:
add word [jump_height], 160  ;move up 1 row (80 cols * 2 bytes)
cmp word [jump_height], 640  ;peak height (4 rows up)
jl set_dino_pos
mov word [jump_state], 2  ;start falling
jmp set_dino_pos

going_down:
sub word [jump_height], 160  ;move down 1 row
cmp word [jump_height], 0
jg set_dino_pos
mov word [jump_height], 0
mov word [jump_state], 0  ;back on ground

set_dino_pos:
mov ax, 2720
sub ax, [jump_height]
mov [dino_base], ax

call printing_character
call leg_poseA

jump_done:
pop ax
ret	
;=====================================================================
;returns in ax a random number from 0 to 255

get_random:
push dx
mov ax,[seed]
mov dx,25173
mul dx ;seed = seed*25173 + 13849
add ax,13849
mov [seed],ax
mov al,ah  ;the high byte is the most random part
xor ah,ah
xor dx,dx
div bx
mov ax,dx ;remainder will be from 0 to 255
pop dx
ret
;=====================================================================
;helper: prints null-terminated string at ES:DI with attribute ah

print_str_at:
push ax
push si
push di
print_str_loop:
mov al, [si]
cmp al, 0
je print_str_done
mov [es:di], ax
inc si
add di, 2
jmp print_str_loop
print_str_done:
pop di
pop si
pop ax
ret
;=====================================================================
print_intro_screen:
call background
mov di, 3520
call printing_line
push word [cactus_position]
call print_cactus_group

mov ah, 0x3F
mov di, 1504  ;row 9 centered
mov si, game_title_msg
call print_str_at

mov di, 1646  ;row 10 centered
mov si, student_info_msg
call print_str_at

mov di, 1828  ;row 11 centered
mov si, semester_msg
call print_str_at

mov di, 1984   ;row 12 centered
mov si, intro_msg
call print_str_at
	
mov di, 2136   ;row 13 centered
mov si, pause_hint_msg
call print_str_at

ret
;=====================================================================
check_collision:
;if dino is off the ground (jumping), it passes above the cactus
cmp word [jump_height], 0
jne no_collision
	
;dinosaur is around 3360-3374. 
;if cactus_position matches or is within 2-4 bytes of the dino.
mov ax, [cactus_position]
    
;if cactus has passed the dino (< 3360) no collision
cmp ax, 3360
jl no_collision
    
;if cactus is right where the dino is standing (<= 3374)
cmp ax, 3374
jle trigger_game_over

no_collision:
ret

trigger_game_over:
mov word [flag], 1 ;just flag it and safely return from interrupt
ret
;=====================================================================
print_game_over_screen:
call background

mov di, 3520
call printing_line

;"PRESS P TO REPLAY" centered on Row 12
mov ah, 0x3C
mov di, 1984
mov si, replay_msg
call print_str_at

;"FINAL SCORE: " centered on Row 13 (below replay message)
mov ah, 0x3F
mov di, 2142
mov si, final_score_msg
call print_str_at

;5-digit score right after "FINAL SCORE: " on row 13
push 2168
call print_final_score
ret
;=====================================================================
unhook_timer:
push ax
push bx
push es
call speaker_off
xor ax, ax
mov es, ax
cli
mov ax, [old_functionality]
mov bx, [old_functionality+2]
mov [es:1Ch*4], ax
mov [es:1Ch*4+2], bx
mov ax, [old_kbd]
mov bx, [old_kbd+2]
mov [es:09h*4], ax
mov [es:09h*4+2], bx
sti
pop es
pop bx
pop ax
ret
;=====================================================================
print_final_score:
;prints 5-digit [score] starting at offset passed on stack ([bp+14])
push ax
push bx
push cx
push dx
push di
push bp
mov bp, sp

mov di, [bp+14]
mov ax, [score]
mov bx, 10
mov cx, 5

calc_score_1996:
xor dx, dx
div bx
push dx
loop calc_score_1996

mov cx, 5
draw_score_1996:
pop dx
add dl, '0'  ;convert digit to ASCII ('0'-'9')
mov dh, 0x3F  ;bright white on cyan
mov [es:di], dx
add di, 2
loop draw_score_1996

pop bp
pop di
pop dx
pop cx
pop bx
pop ax
ret 2

;=====================================================================
; MULTITASKING AUDIO ENGINE (Priority: Jump SFX -> Background Melody)
update_audio:
push ax
push bx
push si

;1.check if the 2nd clip (Jump SFX) is currently playing
cmp word [sfx_active], 1
jne advance_bg_music

mov si, [sfx_index]
mov ax, [sfx_notes + si]
cmp ax, 0xFFFF
je end_sfx

add word [sfx_index], 2
call play_divisor ;play rising pop tone
jmp audio_done

end_sfx:
mov word [sfx_active], 0
call speaker_off

;2.advance 1st clip (Background Chiptune Loop)
advance_bg_music:
cmp word [bg_music_timer], 0
jle load_next_bg_note
dec word [bg_music_timer]
jmp audio_done

load_next_bg_note:
mov si, [bg_music_index]
mov ax, [bg_music_notes + si]

cmp ax, 0xFFFF
jne set_bg_note
mov word [bg_music_index], 0
xor si, si
mov ax, [bg_music_notes]

set_bg_note:
mov bx, [bg_music_durations + si]
mov [bg_music_timer], bx
add word [bg_music_index], 2

;only output to speaker if SFX isn't currently occupying it
cmp word [sfx_active], 1
je audio_done

cmp ax, 0
je mute_bg_note
call play_divisor
jmp audio_done

mute_bg_note:
call speaker_off

audio_done:
pop si
pop bx
pop ax
ret
;=====================================================================
; Sends PIT frequency divisor in AX to PC Speaker (Ports 42h/43h/61h)
play_divisor:
push ax
mov al, 0xB6 ;channel 2, lobyte/hibyte, square wave
out 0x43, al
pop ax
out 0x42, al  ;low byte
mov al, ah
out 0x42, al  ;high byte

in al, 0x61
or al, 0x03  ;enable speaker gate
out 0x61, al
ret
;=====================================================================
speaker_off:
push ax
in al, 0x61
and al, 0xFC  ;disable speaker gate
out 0x61, al
pop ax
ret