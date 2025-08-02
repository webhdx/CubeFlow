# CubeBoot Architecture and Boot Flow

## Overview
CubeBoot is a multi-stage boot process that loads and patches the GameCube IPL (Initial Program Loader) to customize the boot animation and menu functionality.

## Boot Stages

### 1. Entry Point (`entry/source/main.c`)
- The Pico/modchip loads `entry.dol` - a small loader (~30KB)
- This loader decompresses `cubeboot.gz` (the main application) into memory
- Uses the `tinf` library for GZIP decompression
- Launches the decompressed `cubeboot.dol`

### 2. CubeBoot Main (`cubeboot/source/main.c`)
- Loads the `patches.elf` file containing IPL patching code
- Mounts SD card and loads settings from `cubeboot.ini`
- Calls `load_ipl()` to load the IPL

### 3. IPL Loading (`cubeboot/source/ipl.c`)

The IPL can be loaded in two ways:

**A) From ARAM Memory** (default):
```c
ARAMFetch((void*)BS2_BASE_ADDR, (void*)0xe00000, 0x200000);
```
- IPL is already in ARAM at address `0xe00000` (placed there by Pico/modchip)
- Copies 2MB of IPL data to `0x81300000` (BS2_BASE_ADDR)
- Verifies IPL metadata (magic: `0xC0DE`) to ensure validity

**B) From File** (when `FORCE_IPL_LOAD` or no IPL in ARAM):
```c
load_file_buffer(bios_path, bios_buffer);           // loads /ipl.bin
Descrambler(bios_buffer + DECRYPT_START, ...);      // decrypts
memcpy(bs2, bios_buffer + BS2_CODE_OFFSET, bs2_size); // copies BS2
```

### 4. IPL Version Identification
- Calculates CRC32 of loaded BS2 (IPL code)
- Checks SDA (Small Data Area) address
- Compares against table of known IPL versions:
```c
bios_table[] = {
    {IPL_NTSC_10, ..., CLEANCRC(0xbb05745c), DIRTYCRC(0x2487919c), SDA(0x81465320)},
    {IPL_NTSC_11, ..., CLEANCRC(0x6cd1acb5), DIRTYCRC(0x53faeffc), SDA(0x81489120)},
    // etc...
}
```

### 5. Applying Patches (`cubeboot/source/main.c`, lines 201-287)

Patches are applied through:

**A) Copying sections from patches.elf**:
- Iterates through ELF sections with `.patch.` prefix
- Checks if section matches detected IPL version (e.g., `.patch.ntsc11_func`)
- Copies patch code directly into IPL memory

**B) Setting variables**:
```c
set_patch_value(..., "cube_color", settings.cube_color);
set_patch_value(..., "start_passthrough_game", force_passthrough);
```

**C) Assembly patches** (`patches/source/patch.s`):
- Defines specific instructions to overwrite in IPL
- E.g., `patch_inst vNTSC_11(_reduce_aram_alloc) 0x81301204 lis r5, 0x10`
- Reduces ARAM allocation, forces language, patches memory card functions

### 6. Launching Patched IPL
```c
__lwp_thread_stopmultitasking(bs2entry); // bs2entry = 0x81300000
```
- Disables libogc multithreading
- Jumps to patched IPL at address `0x81300000`
- IPL takes control and runs its animation/menu

## Flow Summary

1. **Pico/modchip** → loads `entry.dol`
2. **Entry** → decompresses and runs `cubeboot.dol`
3. **CubeBoot** → loads `patches.elf` and IPL (from ARAM or file)
4. **Patches** → modify IPL in memory (colors, logo, menu functions)
5. **Jump** → jump to patched IPL at `0x81300000`

## Key Memory Addresses

- `0x81300000` - BS2_BASE_ADDR (where IPL is loaded)
- `0xe00000` - ARAM offset where Pico places IPL
- `0x80001800` - STUB_ADDR (used for communication)
- `0x81500000` - End of IPL space (metadata location)

## IPL Versions Supported

| Version | Type | CRC32 (dirty) | SDA Address |
|---------|------|---------------|-------------|
| NTSC 1.0 | NTSC | 0x2487919c | 0x81465320 |
| NTSC 1.1 | NTSC | 0x53faeffc | 0x81489120 |
| NTSC 1.2 (DOL-001) | NTSC | 0xdc527533 | 0x8148b1c0 |
| NTSC 1.2 (DOL-101) | NTSC | 0x84075b6d | 0x8148b640 |
| PAL 1.0 | PAL | 0xeadf6ce5 | 0x814b4fc0 |
| PAL 1.1 (MPAL) | PAL | 0x76b301de | 0x81483de0 |
| PAL 1.2 | PAL | 0x89f5a81a | 0x814b7280 |

## Patch System

The patching system uses:
- **ELF sections**: Code patches specific to each IPL version
- **Runtime variables**: Dynamic values like colors, settings
- **Assembly patches**: Direct instruction replacement at specific addresses
- **Version-specific linker scripts**: Ensure patches target correct addresses

## File Structure

- `entry/` - Initial loader that decompresses cubeboot
- `cubeboot/` - Main application that loads and applies patches
- `patches/` - Contains all IPL modifications
- `ipl/` - Tools for IPL manipulation and testing