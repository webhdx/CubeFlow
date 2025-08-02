# SD Adapters Compatibility Plan

## Overview
This document outlines the implementation plan to modify CubeBoot to support loading games from standard SD adapters (SDGecko, SD2SP2) instead of FlippyDrive, using the UFF abstraction layer to maintain compatibility with both backends.

## Current State

### UFF (Unified File Functions) Architecture
The project uses UFF as an abstraction layer with multiple backends:
- **USE_FAT_LIBFAT**: libfat with stdio (partial implementation exists in `uff.c` lines 3-75)
- **USE_FAT_LIBFLIPPY**: FlippyDrive DVD interface (currently active)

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

### Phase 0: Make UFF Available to patches/

Since patches/ is compiled separately from cubeboot/, we need to share UFF code. Options:

**Option A: Create common/ directory** (Recommended)
```
cubeboot/
├── common/
│   ├── uff.c
│   └── uff.h
├── cubeboot/
│   └── Makefile (add ../common to SOURCES)
└── patches/
    └── Makefile (add ../common to SOURCES)
```

**Option B: Copy UFF to patches/**
- Duplicate uff.c/uff.h in patches/source/
- Maintain two copies (error-prone)

### Phase 1: Switch to libfat Backend

1. **Update config.h**:
   ```c
   // #define USE_FAT_LIBFLIPPY  // Comment out
   #define USE_FAT_LIBFAT        // Enable libfat
   ```

2. **Fix libfat implementation in uff.c**:
   - Current implementation opens/closes file for each operation
   - Implement proper file handle caching
   - Ensure `fatMountSimple()` works with SD device detection

### Phase 2: Extend UFF Interface

1. **Add to uff.h**:
   ```c
   FRESULT uf_mkdir(const char* path);
   FRESULT uf_unlink(const char* path);
   FRESULT uf_opendir(DIR* dp, const char* path);
   FRESULT uf_readdir(DIR* dp, FILINFO* fno);
   FRESULT uf_closedir(DIR* dp);
   FRESULT uf_stat(const char* path, FILINFO* fno);
   ```

2. **Implement in uff.c using libfat**:
   - Use POSIX functions: `mkdir()`, `unlink()`, `opendir()`, `readdir()`
   - Map errno to FRESULT codes
   - Fix `uf_write()` to use `fwrite()`

### Phase 3: Replace Direct DVD Calls

1. **Update cubeboot/source/sram.c**:
   - Replace `dvd_custom_mkdir()` with `uf_mkdir()`
   - Replace direct DVD operations with UFF equivalents

2. **Major patches/ directory changes**:

   **games.c** (~500 lines):
   - `gm_list_files()`: Change from `dvd_custom_readdir()` to `uf_opendir()`/`uf_readdir()`
   - `gm_load_banner()`: Change from `dvd_custom_open()` to `uf_open()`
   - Change from `dvd_threaded_read()` to `uf_read()`
   - Update all file operations to use UFF directly

   **boot.c**:
   - Change game loading from DVD commands to UFF operations
   - Use `uf_read()` for loading game data

   **dolphin_dvd.c**:
   - Update `get_game_info()` to use `uf_open()`/`uf_read()` instead of DVD operations
   - Parse GameCube disc headers using UFF

   **Remove/Deprecate**:
   - flippy_sync.c and dvd_threaded.c become obsolete in patches/
   - UFF handles the abstraction - if compiled with USE_FAT_LIBFLIPPY, UFF will call DVD functions internally

### Phase 4: SD Card Device Detection

1. **Verify sd.c**:
   - Current code already detects SDGecko A/B and SD2SP2
   - Device is passed to `fatMountSimple("sd", device)`

2. **Ensure mounting**:
   - `uf_mount()` must call `fatMountSimple()` with correct device
   - Verify device switching for multiple SD cards

### Phase 5: Conditional Compilation

- Use `#ifdef USE_FAT_LIBFLIPPY` guards
- Allow compile-time switching between implementations

### Phase 6: Testing

1. **Hardware**:
   - SDGecko A/B
   - SD2SP2

2. **Functionality**:
   - cubeboot.ini loading
   - PNG logo loading
   - Game detection and loading
   - Swiss config management

## Key Implementation Details

### Data Structure Mapping
- `file_entry_t`: 288-byte structure with name, type, size, timestamps
- `file_status_t`: Contains result, file size (big-endian), file descriptor
- UFF will handle conversion between FlippyDrive and libfat formats internally

### UFF Backend Notes
- libfat backend uses POSIX API internally but exposed through UFF interface
- Mount point handled by UFF layer
- File handle caching to be implemented in UFF libfat backend
- All patches/ code will use UFF functions, maintaining compatibility with both backends

## Summary

### Expected Effort

- **Phase 0**: Move UFF to common/ directory (~30 minutes)
- **Phase 1**: Change config.h and fix file handle management (~50 lines)
- **Phase 2**: Add directory operations to UFF (~200 lines)
- **Phase 3**: Major patches/ directory modifications:
  - games.c: ~500 lines to switch from DVD calls to UFF calls
  - boot.c: ~100 lines to use UFF for game loading
  - dolphin_dvd.c: ~100 lines for UFF operations
  - Remove dependency on flippy_sync.c/dvd_threaded.c in patches/
- **Phase 4-6**: Testing and verification

### Implementation Priorities

1. Create common/ directory and move UFF there
2. Update both Makefiles to include common/
3. Change `config.h` to use `USE_FAT_LIBFAT`
4. Fix file handle caching in UFF libfat backend
5. Add directory operations to UFF interface
6. Modify patches/ implementations to use UFF directly
7. Test on SDGecko A/B and SD2SP2

### Critical Notes

- UFF must be shared between cubeboot/ and patches/ via common/ directory
- Implementations in patches/ use UFF directly, not DVD functions
- UFF internally routes to appropriate backend (libflippy calls DVD, libfat calls POSIX)
- flippy_sync.c/dvd_threaded.c remain available for UFF's libflippy backend
- Single codebase works for both FlippyDrive and SD adapters