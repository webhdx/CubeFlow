# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

CubeBoot (FlippyBoot IPL) started as a patching framework for the GameCube IPL (BS2) to restore and customize the boot animation. The project has evolved significantly on the `custom-loader-menu` branch into a comprehensive game loading solution that modifies the original GameCube menu to support loading games from SD cards via FlippyDrive.

### Key Components:
- **IPL Patching Framework**: Customizes boot animation, colors, and logos
- **Custom Game Loader**: Replaces original IPL menu with game grid browser
- **FlippyDrive Integration**: Native support for FlippyDrive optical drive emulator
- **Multi-device Support**: Works with PicoBoot, FlippyBoot, and FlippyDrive

## Build System

This project uses devkitPPC/devkitPro for building GameCube homebrew. The repository contains multiple interconnected components:

- **entry/**: Entry point loader that decompresses and launches cubeboot
- **cubeboot/**: Main application handling SD card mounting and DOL chainloading
- **patches/**: IPL patching framework for boot animation customization
- **ipl/**: IPL image manipulation tools

### Environment Requirements

```bash
export DEVKITPRO=<path to devkitPro>
export DEVKITPPC=<path to devkitPPC>
```

### Common Build Commands

```bash
# Build main cubeboot DOL
cd cubeboot && make

# Build entry loader
cd entry && make

# Build patches
cd patches && make

# Build IPL tools
cd ipl && make

# Create dolphin IPL for testing
cd ipl && make dolphinipl.bin

# Clean build artifacts
make clean  # in respective directories

# Validate patches
cd cubeboot && make validate
```

## Architecture

### Component Flow
1. **Entry** (entry/source/main.c): Minimal loader that decompresses cubeboot.gz and launches it
2. **CubeBoot** (cubeboot/source/main.c): Main application that:
   - Loads patches.elf containing IPL modifications
   - Mounts SD cards (SDGecko A/B, SD2SP2) or FlippyDrive storage
   - Reads settings from cubeboot.ini
   - Patches the IPL for custom colors/logos
   - Chainloads to modified IPL or fallback DOL
3. **Patches** (patches/source/main.c): Contains the actual IPL modifications for:
   - Custom cube colors (including RTC-based random colors)
   - Custom Nintendo logo replacement
   - Progressive video mode forcing
   - Boot timing control
   - **Game Grid Menu** (custom-loader-menu branch):
     - Replaces original IPL menu with custom game browser
     - Renders game icons using original IPL functions
     - Loads games from FlippyDrive SD storage

### FlippyDrive Integration (custom-loader-menu branch)
- **Communication Layer** (cubeboot/source/flippy_sync.c): Custom DVD commands for FlippyDrive API
- **Game Loading** (patches/source/games.c): Multi-threaded game enumeration and loading
- **Grid Rendering** (patches/source/grid.c): Uses original IPL rendering functions for authentic look
- **File Operations**: Native FlippyDrive file API with flash memory support

### Key Memory Addresses
- BS2 Base: `0x81300000`
- Stub Address: `0x80001800`
- Arena1Hi limit: `0x81300000` (prevents libogc from overwriting BS2)

### Settings System
Configuration via `cubeboot.ini` on SD card:
- `cube_color`: Hex color code for GameCube logo
- `cube_logo`: Path to 352x40px PNG for custom logo
- `force_progressive`: Enable progressive scan modes
- `preboot_delay_ms`/`postboot_delay_ms`: Animation timing
- `force_swiss_boot`: Boot directly to Swiss homebrew launcher

### FlippyDrive Features (custom-loader-menu branch)
- **Game Browser**: Scans and displays ISO/GCM files from SD card
- **Banner Loading**: Extracts and displays game icons from disc images
- **Multi-disc Support**: Handles games spanning multiple discs
- **Swiss Integration**: Can chainload Swiss for additional functionality
- **Network Status**: Monitors FlippyDrive network connectivity

### IPL Compatibility
Supports all major IPL versions:
- NTSC 1.0, 1.1, 1.2 (DOL-001/101)
- PAL 1.0, 1.1, 1.2
- MPAL 1.1

The patches system uses version-specific linker scripts to ensure compatibility across different IPL revisions.

## Branch Information
- **main**: Original IPL patching framework for boot animation customization
- **custom-loader-menu**: Extended version with FlippyDrive game loading capabilities
- **sd_adapters**: Development branch tracking custom-loader-menu

The custom-loader-menu branch represents a major expansion of the project's scope, transforming it from a simple boot animation customizer into a full game loading solution that leverages the original IPL's rendering functions to maintain an authentic GameCube experience while adding modern convenience features.

## Additional Documentation
- See `docs/cubeboot-architecture.md` for detailed boot flow and patching mechanism