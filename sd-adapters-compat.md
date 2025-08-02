# SD Adapters Compatibility Plan

## Overview
This document outlines the plan to modify CubeBoot to support loading games from standard SD adapters (SDGecko, SD2SP2) instead of FlippyDrive, by leveraging the existing FatFs implementation instead of creating new stdio-based code.

## Current State Analysis

### UFF (Unified File Functions) Architecture
The project uses UFF as an abstraction layer that supports multiple backends:
- **USE_FAT_PFF**: Petit FatFs (minimal implementation)
- **USE_FAT_FATFS**: Full FatFs implementation (already exists!)
- **USE_FAT_LIBFAT**: libfat with stdio (partial implementation)
- **USE_FAT_LIBFLIPPY**: FlippyDrive DVD interface (currently active)

### Key Discovery
The project **already has a working FatFs implementation** in `uff.c` (lines 77-116) that:
- Uses standard FatFs functions (`f_mount`, `f_open`, `f_read`, etc.)
- Maintains file state properly (unlike the libfat version)
- Is more efficient than the stdio implementation

### DVD Operations Currently Used
1. **File Operations** (via UFF interface):
   - `dvd_custom_open()` → Already handled by `uf_open()`
   - `dvd_read_data()` → Already handled by `uf_read()`
   - `dvd_custom_close()` → Implicit in UFF design
   - `dvd_custom_status()` → Already handled by `uf_size()`

2. **Direct DVD Calls** (need UFF equivalents):
   - `dvd_custom_mkdir()` → Need `uf_mkdir()`
   - `dvd_custom_readdir()` → Need `uf_opendir()`/`uf_readdir()`
   - `dvd_custom_unlink()` → Need `uf_unlink()`
   - `dvd_custom_write()` → Need to fix `uf_write()`

## Implementation Plan

### Phase 1: Switch to FatFs Backend
**Goal**: Change the default filesystem backend from FlippyDrive to FatFs

1. **Update config.h**:
   ```c
   // #define USE_FAT_LIBFLIPPY  // Comment out
   #define USE_FAT_FATFS         // Enable FatFs
   ```

2. **Verify FatFs implementation works**:
   - Test basic file operations with existing code
   - Ensure SD card mounting works properly
   - Check that `cubeboot.ini` loads correctly

### Phase 2: Extend UFF Interface for Directory Operations
**Goal**: Add missing directory operations to the UFF abstraction

1. **Add new functions to uff.h**:
   ```c
   FRESULT uf_mkdir(const char* path);
   FRESULT uf_unlink(const char* path);
   FRESULT uf_opendir(DIR* dp, const char* path);
   FRESULT uf_readdir(DIR* dp, FILINFO* fno);
   FRESULT uf_closedir(DIR* dp);
   FRESULT uf_stat(const char* path, FILINFO* fno);
   ```

2. **Implement FatFs versions in uff.c**:
   - Map directly to FatFs functions: `f_mkdir`, `f_unlink`, `f_opendir`, etc.
   - Ensure proper error code mapping
   - Fix `uf_write()` to use `f_write()` instead of returning error

### Phase 3: Replace Direct DVD Calls
**Goal**: Remove all direct DVD function calls outside of UFF

1. **Update sram.c**:
   - Replace `dvd_custom_mkdir()` with `uf_mkdir()`
   - Replace direct DVD file operations with UFF equivalents
   - Update Swiss config management

2. **Search and replace all DVD calls**:
   - Find all instances of `dvd_custom_*` functions
   - Replace with appropriate `uf_*` equivalents
   - Update error handling to match FRESULT codes

### Phase 4: Handle SD Card Device Detection
**Goal**: Ensure proper SD adapter support

1. **Update sd.c device detection**:
   - FatFs needs proper disk I/O layer for different SD adapters
   - Verify SDGecko A/B and SD2SP2 detection works
   - Update `ffshim.c` if needed for device switching

2. **Test mounting process**:
   - Ensure `uf_mount()` properly initializes FatFs with correct device
   - Verify device switching works if multiple SD cards present

### Phase 5: Conditional Compilation
**Goal**: Maintain both implementations for compatibility

1. **Keep FlippyDrive code isolated**:
   - Use `#ifdef USE_FAT_LIBFLIPPY` guards
   - Allow switching between implementations at compile time

2. **Create build configurations**:
   - Default build uses FatFs for SD adapters
   - Special build for FlippyDrive support if needed

### Phase 6: Testing & Verification
**Goal**: Ensure everything works correctly

1. **Test on real hardware**:
   - SDGecko in slot A
   - SDGecko in slot B  
   - SD2SP2
   - Various SD card sizes and formats

2. **Verify functionality**:
   - Loading cubeboot.ini settings
   - Loading custom PNG logos
   - Game detection and loading (if applicable)
   - Swiss configuration management

## Technical Considerations

### Advantages of Using FatFs Over libfat:

1. **Already Implemented**: The FatFs backend already exists and just needs to be enabled
2. **Better Architecture**: FatFs maintains file state properly, unlike the libfat implementation that opens/closes on each operation
3. **Full Feature Set**: FatFs provides all needed directory operations out of the box
4. **Proven Solution**: FatFs is widely used in embedded systems and well-tested

### Key Implementation Details:

1. **Disk I/O Layer**: FatFs uses `ffshim.c` to interface with libogc's card functions
2. **Device Selection**: The `iface` variable in `ffshim.c` determines which SD adapter to use
3. **Memory Alignment**: FatFs handles alignment internally, no special handling needed
4. **Error Codes**: FatFs FRESULT codes already match the UFF interface

## Summary

### Why This Approach Works:

1. **Minimal Code Changes**: We're leveraging existing FatFs implementation instead of writing new code
2. **Proven Solution**: FatFs backend has been in the codebase but just not actively used
3. **Clean Architecture**: UFF abstraction makes switching backends trivial
4. **Maintains Compatibility**: Can keep both FlippyDrive and FatFs implementations

### Expected Effort:

- **Phase 1**: Simply changing one #define in config.h
- **Phase 2**: ~200 lines of code to add directory operations to UFF
- **Phase 3**: Find and replace DVD function calls (mostly mechanical work)
- **Phase 4-6**: Testing and verification

### Risks and Mitigations:

1. **Risk**: FatFs implementation might have bitrotted
   - **Mitigation**: Test immediately after Phase 1

2. **Risk**: Missing directory operations might be complex
   - **Mitigation**: FatFs provides these functions, just need thin wrappers

3. **Risk**: Performance differences from FlippyDrive
   - **Mitigation**: FatFs is well-optimized for embedded systems

## Next Steps

1. Change `config.h` to use `USE_FAT_FATFS`
2. Test basic functionality (loading cubeboot.ini)
3. Add directory operations to UFF interface
4. Replace direct DVD calls with UFF calls
5. Test on all SD adapter types

This approach is much simpler than originally anticipated because we're building on existing infrastructure rather than creating new implementations.