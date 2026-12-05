[org 0x0100]

jmp start

intro_msg: db "PRESS S TO START",0
replay_msg: db "PRESS P TO REPLAY", 0

old_functionality: dd 0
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
cmp al, 27          ; Allow ESC to quit right from the menu
je real_starting
jmp key_pressed
	
real_starting:	
;--- SEED DYNAMICALLY ONCE AT STARTUP ---
mov ah, 00h
int 1Ah ;returns tick count in CX:DX
mov [seed], dx ;initialize unique seed once

;draw static screen oncqe
call static_printing
;hook Timer Interrupt (INT 1Ch)
call init_game
;=====================================================================
main_loop:
;1.check if collision occurred FIRST (checked continuously)
cmp word [flag], 1
je handle_game_over

;2.check if a key was pressed
mov ah, 01h
int 16h
jz main_loop  ;if no key is pressed

;3.key was pressed
mov ah, 00h
int 16h
cmp al, 27 ;ESC key
je exit_program
jmp main_loop

handle_game_over:
call unhook_timer
call print_game_over_screen

game_over_wait_key:
mov ah, 00h
int 16h
cmp al, 'p'
je restart_game_fully
cmp al, 'P'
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
mov word [flag], 0
    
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

;------------------CACTUS MOVEMENT-------------------------
inc word [cactus_timer]
cmp word [cactus_timer], 1 ;match road speed (move every 1 or 2 ticks)
jl skip_cactus_movement

mov word [cactus_timer], 0
call move_cactus
;call check_collision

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
;------------------LEG MOVEMENT-------------------------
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
mov word[es:di],0x3F27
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
mov di,2720
mov [es:di+8],ax
mov [es:di+10],cx
mov [es:di+12],ax
mov [es:di+14],ax

;Line 18: head + chin
mov di,2880
mov [es:di+8],ax
mov [es:di+10],ax
mov [es:di+12],ax
mov [es:di+14],bx

;Line 19: neck + upper body + tail
mov di,3040
mov [es:di+2],ax
mov [es:di+4],dx
mov [es:di+6],ax
mov [es:di+8],ax
mov [es:di+10],ax
mov [es:di+12],ax
mov [es:di+14],bx

;Line 20: lower body + tail
mov di,3200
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
mov di,3360
mov [es:di+6],ax
mov [es:di+8],dx
mov [es:di+10],ax
mov [es:di+12],dx

pop dx
pop bx
ret

;=====================================================================
leg_poseB:
push bx
push dx
mov ax,30DBh ;full block
mov bp,3020h ;upper half block
mov dx,30DCh ;lower half block

;Line 21: legs with feet
mov di,3360
mov [es:di+6],bp    ;clear old leg A
mov [es:di+8],ax
mov [es:di+10],dx
mov [es:di+12],bp  ;clear old leg A

pop dx
pop bx
ret
;=====================================================================
printing_score:
mov di,460
mov cx,5
scoreloop:
mov word[es:di],0x3030 ;0000
add di,2
loop scoreloop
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

mov word [cactus_position], 3504  ;reset to far right

;-----ROLL NEW RANDOM GAP & CLUSTER TYPE-----
mov word [cactus_position], 3504  ; Reset to far right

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
print_intro_screen:
call background ;clear screen with background
;call static_printing
mov di,3520
call printing_line
push word[cactus_position]
call print_cactus_group

mov di, 1980  ;center of row 12
mov si, intro_msg
mov ah, 0x3F  ;bright white on cyan background

print_intro_loop:
mov al, [si]
cmp al, 0
je print_intro_done
mov [es:di],ax
inc si
add di, 2  ;mve to next cell
jmp print_intro_loop

print_intro_done:
ret
;=====================================================================
check_collision:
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
;clear the screen fully
call background
    
mov di, 3520
call printing_line

;print message in the center
mov di, 1976  ;center of screen (row 12)
mov si, replay_msg
mov ah, 0x3C   ;bright red/yellow warning attribute on cyan background

print_replay_loop:
mov al, [si]
cmp al, 0
je print_replay_done
mov [es:di], ax
inc si
add di, 2
jmp print_replay_loop
	
print_replay_done:
ret
;=====================================================================
unhook_timer:
push ax
push bx
push es
xor ax,ax
mov es,ax
cli
mov ax,[old_functionality]
mov bx,[old_functionality+2]
mov [es:1Ch*4],ax
mov [es:1Ch*4+2],bx
sti
pop es
pop bx
pop ax
ret