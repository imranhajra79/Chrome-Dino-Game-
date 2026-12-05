[org 0x0100]
  
mov ax, 0xb800
mov es, ax
mov di, 0
	
jmp mainfunction

;-------------------------------------------
background:
mov word[es:di],0x03DB  ;dark blue:0x01DB
add di,2
cmp di,4000
jne background
ret 
;-------------------------------------------
printing_line:
mov word[es:di],0x07DF ;black and gray
add di,2
cmp di,3680
jne printing_line
ret
;-------------------------------------------
printing_character:
;Line 18: head row
mov di,2882 ;skipping first
mov al,0DBh
mov ah,0Eh ;yellow
mov [es:di],ax
add di,2
mov [es:di],ax
add di,2
mov al,0FEh ;dot character to make it look like eye+blinking
mov ah,8Fh 
mov [es:di],ax

;Line 19: body + beak
mov di,3042 ;skip first block (col 1)
mov al,0DBh
mov ah,0Eh ;yellow
mov [es:di],ax
add di,2
mov [es:di],ax
add di,2
mov [es:di],ax
add di,2
mov ah,06h ;orange beak
mov [es:di],ax

;Line 20: lower body
mov di,3200 ;start at col 0
mov al,0DBh
mov ah,0Eh ;yellow
mov [es:di],ax
add di,2
mov [es:di],ax
add di,2
mov [es:di],ax
add di,2
mov [es:di],ax

;Line 21: legs
mov di,3362 ;skipping first 2 blocks (col 2)
mov al,0DBh
mov ah,06h ;orange leg
mov [es:di],ax
add di,4
mov [es:di],ax
ret
;-------------------------------------------
printing_score:
mov di,460
mov cx,5
scoreloop:
mov word[es:di],0x3030
add di,2
loop scoreloop
ret
;-------------------------------------------
print_clouds:
push bp
mov bp,sp
mov cx,[bp+4]
mov di,[bp+6]
mov ax,0xDB ;white block
mov ah,0x3F
sub cx,2 ;the first line of the cloud is like 2 less then original length to make it prewtty

;first small line
cloud_l1:
mov word[es:di],ax
add di,2
sub cx,1
jnz cloud_l1

mov di, [bp + 6] ;going back to original starting offset
add di, 160 ;move down
sub di, 2 ;shift left by 1
mov cx, [bp + 4]
	
;second long line of cloud
cloud_l2:
mov word[es:di],ax
add di,2
sub cx,1
jnz cloud_l2

pop bp
ret 4
;-------------------------------------------

mainfunction:
call background
mov di,3520
call printing_line
call printing_character
call printing_score
;printing multiple clouds
;1
push 820 ;location
push 5 ;width
call print_clouds
;2
push 1010 ;location
push 7 ;width
call print_clouds
;3
push 888 ;location
push 5 ;width
call print_clouds
;4
push 1086 ;location
push 7 ;width
call print_clouds

; terminate program
mov ax, 0x4c00 
int 0x21
