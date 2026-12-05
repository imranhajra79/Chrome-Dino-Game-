# Chrome-Dino-Game-

A classic Chrome Dino clone implemented in x86 Assembly for DOSBox text mode, complete with chiptune audio, live score updates, an animated backdrop, and full pause, restart, and exit support.

## Detailed Explanation

### 1. `project1.asm`: Static Screen Rendering

- **Screen & Memory Setup:** Sets `ES = 0xB800` for direct text-mode video memory access (4000 bytes = 2000 character/attribute pairs).
- **Visual Routines:**
  - `background`: Fills video memory up to offset 4000 with cyan block cells (`0x03DB`, with a comment noting `0x01DB` for dark blue).
  - `printing_line`: Draws a ground strip up to offset 3680 using `0x07DF`.
  - `printing_character`: Draws a multi-row block sprite (head with blinking-style eye `0x0FEh` at attribute `8Fh`, body/beak, lower body, and legs) at fixed offsets (2882, 3042, 3200, 3362).
  - `printing_score`: Prints five `'0'` characters (`0x3030`) starting at offset 460.
  - `print_clouds`: Uses stack frame (`BP`) parameters for width and starting offset to draw a two-row white cloud (`0x3FDB`), called four times for clouds of widths 5 and 7.

### 2. `project2.asm`: Real-Time Movement & Interrupt Hooking

- **Start & Game Loop Flow:** Displays `PRESS S TO START` (`print_intro_screen`), waits for `'s'`, `'S'`, or `ESC` (`INT 16h`, `AH = 00h`), seeds a pseudo-random generator (`seed`) from the system clock (`INT 1Ah`, `AH = 00h`), draws the initial scene (`static_printing` with sun), and hooks `INT 1Ch` (`init_game`).
- **Timer Interrupt (`INT 1Ch` -> `timer_handler`):** Saves registers on the stack, sets `DS = CS` and `ES = 0xB800`, increments `tick_counter`, and runs independent tick dividers (`cactus_timer`, `cloud_timer`, `road_timer`, `dino_frame`) before chaining to `[cs:old_functionality]`.
- **Dynamic Elements:**
  - `move_cactus` & `clear_cactus_group`: Erases the previous cactus group, shifts left by 2 bytes (1 column), and upon reaching the left edge (3360), resets to 3504 and rolls a new `cactus_type` (1–3) and `cactus_delay` (20–64 ticks) using `get_random`.
  - `move_clouds` & `move_road`: Shifts rows left by one cell (79 iterations) and wraps the first cell to the end of the row.
  - `leg_poseA` & `leg_poseB`: Alternates leg rendering on every animation toggle.
- **Game Over & Replay:** `handle_game_over` calls `unhook_timer`, shows `PRESS P TO REPLAY` (`print_game_over_screen`), and either resets state variables (`restart_game_fully`) on `P`/`p` or unhooks and exits (`INT 21h`, `AH = 4Ch`) on `ESC`.

### 3. `project3.asm`: Full Game Mechanics, UI Prompts & Audio Engine

- **Jumping & Collision (`update_jump`, `check_collision`):** Spacebar (`' '`) triggers `jump_state = 1` when grounded (`jump_state == 0`), moving `dino_base` upward by 160 bytes (one row) up to 640 bytes (four rows), then descending back to 2720. `check_collision` skips collision when `jump_height != 0` and sets `flag = 1` when a grounded cactus overlaps offsets 3360–3374.
- **Score Calculation & Display (`move_cactus`, `printing_score`, `print_final_score`):** Passing a cactus group adds `cactus_type * 10` to `[score]`, sets `score_flag = 1` so `timer_handler` updates the 5-digit display at offset 460, and `print_final_score` prints the 5-digit score when exiting.
- **Pause & ESC Confirmation:**
  - Pressing `P`/`p` in `main_loop` enters `handle_pause`, calls `unhook_timer`, displays `pause_msg` at offset 1934, and lets the player resume (`R`/`r`, clearing the message and re-hooking interrupts) or restart (`S`/`s`).
  - Hooking `INT 09h` (`kbd_handler`) sets `esc_flag = 1` on scan code `0x01` (`ESC`); `handle_esc_prompt` pauses interrupts, asks `exit_confirm_msg` (`Y`/`N`), and either resumes or shows `FINAL SCORE:` (`confirm_exit_with_score`) before unhooking and exiting.
- **Tick-Driven Audio (`update_audio`, `play_divisor`, `speaker_off`):** Called every timer tick inside `timer_handler`, prioritizing active jump sound effects (`sfx_notes`: 2400, 1400, 900 up to `0xFFFF`) over the looping background melody (`bg_music_notes` and `bg_music_durations` with 0 rests and `0xFFFF` loop marker) by programming PIT channel 2 (`0x43 = 0xB6`, divisors to `0x42`) and toggling speaker gate bits on port `0x61` (and turning the speaker off in `unhook_timer`).
