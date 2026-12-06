# SUPER MARIO ENGINE

A side-scrolling Mario platformer (World 1-1) written entirely in **16-bit x86 assembly (NASM)** for DOS.
It runs as a `.COM` program in real mode and draws directly to VGA Mode 13h (320x200, 256 colours).
Course: Computer Organization and Assembly Language (COAL) semester project.

---

## 1. Team Members

| Name | Roll Number | Work Description (modules built) |
|---|---|---|
| Abeerah Amin | 25F-3048 | Module 1 to 5 |
| Maaz Ahmad | 25F-3023 | Module 6 to 10 |
| Ahmad Hassan | 25F-3051 | Module 11 to 15 |

Module numbers follow the module comments in `mario.asm`:

| Module | Content |
|---|---|
| 1 | Data section and named constants |
| 2 | Video mode, palette, interrupt installation and frame-buffer primitives |
| 3 | Level map and tile access |
| 4 | Sprite and tile art |
| 5 | Sprite drawing and rendering engine |
| 6 | Camera scrolling |
| 7 | Keyboard interrupt handler (INT 09h) |
| 8 | Timer interrupt handler and frame timing (INT 08h) |
| 9 | Player movement and physics |
| 10 | Collision responses, block triggers and Mario state changes |
| 11 | Enemies and Koopa shells |
| 12 | Mushroom power-up and popping coin |
| 13 | Text output, numbers and scoring |
| 14 | Game state machine and screens |
| 15 | Reset and end-of-level sequences |

---

## 2. Build Steps and Run Steps

**Requirements:** NASM and DOSBox (v0.74-3 or later).

**Build** (Windows/Linux/macOS terminal, in the project folder):

```
nasm mario.asm -o mario.com
```

**Run in DOSBox:**

```
mount c C:\path\to\project
c:
mario.com
```

(Replace `C:\path\to\project` with the folder that contains `mario.com`.)

### Controls

| Key | Action |
|---|---|
| Up / Down arrow | Choose START GAME or EXIT on the title screen |
| Enter | Confirm menu choice / continue after Level Complete or Game Over |
| Left / Right arrow | Move Mario |
| Left Shift (hold) | Run |
| Space | Jump (hold for a higher jump) |
| P | Pause / resume |
| Esc | Return to the title screen (on the title screen: exit to DOS) |

---

## 3. Memory Choices

- The program is a single-segment `.COM` file: code, data and stack share one 64 KB segment (`DS = CS = SS`).
  The first instruction is `jmp Main` so execution skips over the data section.
- **The frame buffer lives in its own separate 64 KB segment** (stored in `buf_seg`), not inside the program's segment.
- **How it was reserved:** at start-up the program first shrinks its own memory block to 64 KB
  (`INT 21h, AH=4Ah`, 1000h paragraphs) and then asks DOS for a free 64 KB block (`INT 21h, AH=48h`, 1000h paragraphs).
  If DOS refuses the request, the program falls back to the free segment directly above the `.COM` segment (`CS + 1000h`).
- All drawing goes into this off-screen buffer. Once per frame `FlipBuffer` copies the whole buffer to video memory
  at segment `A000h` in one operation, which avoids flicker.
- The level map (60 x 12 tiles) is stored in `orig_map` and copied to `work_map`, so broken bricks and collected
  coins can be changed during play and restored on reset.
- Positions and speeds use fixed-point integers: 12.4 for horizontal and 8.8 for vertical values.

---

## 4. Game States and Debug Keys

The main loop reads `game_state` and calls the matching handler through a jump table.

| State | Description |
|---|---|
| Title | START GAME / EXIT menu |
| Playing | Normal gameplay: Mario, enemies, mushroom, timers, camera and drawing, once per frame |
| Paused | Game frozen; P resumes |
| Dying | Mario's death hop / fall for about 1.5 seconds, then one life is removed |
| Life Lost | Shows the remaining lives, then the level restarts |
| Win Sequence | Mario slides down the flag pole and walks to the castle; time bonus is added |
| Level Done | Level Complete screen with score, coins, time and bonus; Enter returns to the title |
| Game Over | Shown when the last life is lost; Enter returns to the title |
| Exit | Restores timer, keyboard and text mode, then returns to DOS |

**Debug keys:** none. The game has no debug or cheat keys.

---

## 5. Deviations, Bonus Features and Known Limitations

**Deviations from the manual:** none known. [Edit this line if your group changed anything from the manual.]

**Bonus features:**

- Variable-height jump (releasing Space early shortens the jump) and run speed with Left Shift
- Stomp-chain scoring (100, 200, 400, 500, 800, 1000, 2000, 4000, 5000, 8000, then an extra life)
- Koopa shell kicking, with sliding shells that kill other enemies
- Parallax clouds that scroll at half the camera speed
- Extra life every 100 coins
- Hurry warning: the clock turns red below 100 seconds
- Flag-pole points depend on the height touched, and a time bonus of 50 points per remaining second

**Known limitations:**

1. Only one hard-coded level (World 1-1); the map and enemy list are stored inside the `.COM` file.
2. No sound.
3. Keyboard handling is simple: the extended-key prefix E0h is ignored, and only the left Shift key makes Mario run.
4. Text uses the 8 x 8 BIOS ROM font at `F000:FA6Eh`, so it depends on the BIOS exposing that table.
5. Fixed object limits (8 enemy slots, one mushroom, one popping coin) and an 8-bit whole part for the vertical
   position. The frame rate is fixed at 30 Hz, so the game slows down if the emulator is too slow.

---

## Repository Contents

| File | Description |
|---|---|
| `mario.asm` | Complete source code of the game |
| `README.md` | This file |
