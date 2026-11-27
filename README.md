# Super Mario Engine (16-bit x86 Assembly)

A 16-bit x86 Real Mode Super Mario platformer written in NASM assembly for VGA Mode 13h (`320x200`, 256 colors) and DOSBox.

## Controls
- **Left / Right Arrow:** Move
- **Left Shift:** Run
- **Spacebar:** Jump
- **P:** Pause
- **Enter:** Select
- **Esc:** Back / Exit

## Build & Run
```bash
nasm -f bin mario.asm -o mario.com