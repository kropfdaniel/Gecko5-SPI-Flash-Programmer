# Bare-Metal RISC-V C Example

This example builds a bare-metal RISC-V firmware image from `start.S` and `main.c`. The linker script places the program in RAM starting at address `0x00000000`.

## Requirements

Install GNU Make and a RISC-V bare-metal toolchain that provides:

- `riscv64-unknown-elf-gcc`
- `riscv64-unknown-elf-objcopy`

## Build

From this directory, run:

```sh
make
```

The ELF, binary, and text-formatted firmware outputs are written to `build/`:

- `build/firmware.elf`
- `build/firmware.bin`
- `build/firmware.txt`

Use `make elf`, `make bin`, or `make text` to build an individual output. Run
`make clean` to remove the build directory.
