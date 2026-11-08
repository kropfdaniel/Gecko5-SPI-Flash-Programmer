# Gecko5 SPI Flash Programmer

This repository contains the VHDL design for loading a binary firmware image
into the Gecko5 board's SPI flash.

## Requirements

OSS CAD Suite is required.

## 1. Generate the firmware package

Convert your firmware binary (`.bin`) into the VHDL package used by the design:

```sh
python3 bin_to_vhdl.py /path/to/firmware.bin vhdl/firmware_pkg.vhdl
```

Run this again whenever the binary changes. The generated package is consumed
by the synthesis Makefile and should not be edited by hand.

Alternatively, replace `vhdl/firmware_pkg.vhdl` with your own firmware package.
It must provide the `firmware_pkg` package, including `FIRMWARE_LENGTH` and
`FIRMWARE_DATA`.

## 2. Build and load the FPGA design

From the repository root, run:

```sh
make prog
```

This builds the FPGA bitstream in `build/` and loads it onto the Gecko5 board.
To build the bitstream without loading it, run `make bit`.

## 3. Program the SPI flash

After loading the FPGA design:

1. Reset the Gecko5 board using its reset button.
2. Press **Button 1** to start programming the SPI flash.
3. When programming succeeds, two green LEDs should light up.

## 4. Run the firmware

Once the SPI flash has been programmed, use your system that is intended to
execute the firmware.
