# FlippyDrive Communication Protocol

## Overview

FlippyDrive is an optical drive emulator (ODE) for GameCube that replaces the DVD drive with SD card storage. CubeBoot communicates with FlippyDrive through the GameCube's DVD Interface (DI) registers, sending custom commands that FlippyDrive intercepts and processes.

## Hardware Interface

### DI Registers (Base: 0xCC006000)

FlippyDrive communication uses the GameCube's standard DVD Interface registers:

- **DI_SR** (0xCC006000) - Status Register
- **DI_CVR** (0xCC006004) - Cover Register  
- **DI_CMDBUF0** (0xCC006008) - Command Buffer 0 (main command)
- **DI_CMDBUF1** (0xCC00600C) - Command Buffer 1 (offset/parameter)
- **DI_CMDBUF2** (0xCC006010) - Command Buffer 2 (length/parameter)
- **DI_MAR** (0xCC006014) - DMA Memory Address Register
- **DI_LENGTH** (0xCC006018) - DMA Transfer Length Register
- **DI_CR** (0xCC00601C) - Control Register

### Command Structure

Commands are sent by writing to the DI registers in this sequence:
1. Clear status and cover interrupts
2. Set command in CMDBUF0 (with optional parameters)
3. Set DMA address in MAR (physical address & 0x1FFFFFFF)
4. Set transfer length in LENGTH
5. Start transfer by setting CR flags
6. Wait for transfer completion
7. Invalidate data cache for received data

## FlippyDrive Command Types

### Base Command Prefixes
- `0x12000000` - DVD_OEM_INQUIRY (standard DVD commands)
- `0xA8000000` - DVD_OEM_READ (standard read)
- `0xB4000000` - DVD_FLIPPY_BOOTLOADER_STATUS
- `0xB5000000` - DVD_FLIPPY_FILEAPI_BASE (file operations)

### File API Commands (0xB5 prefix)

The file API uses IPC (Inter-Process Communication) command codes:

```c
DVD_FLIPPY_FILEAPI_BASE | IPC_command | (fd << 16) | (other_params << 8)
```

#### File Operations
- `IPC_FILE_OPEN (0x0A)` - Open file/directory
- `IPC_FILE_CLOSE (0x0B)` - Close file descriptor
- `IPC_FILE_READ (0x08)` - Read file data
- `IPC_FILE_WRITE (0x09)` - Write file data
- `IPC_FILE_MKDIR (0x07)` - Create directory
- `IPC_FILE_UNLINK (0x0E)` - Delete file
- `IPC_FILE_READDIR (0x0F)` - Read directory entry

#### Status Operations
- `IPC_READ_STATUS (0x00)` - Get file status
- `IPC_FS_INFO (0x06)` - Get filesystem info
- `IPC_NET_STATUS (0x03)` - Get network status

#### Special Operations
- `IPC_FILE_OPEN_FLASH (0x11)` - Open file in flash storage
- `IPC_FILE_UNLINK_FLASH (0x12)` - Delete file from flash
- `IPC_SET_DEFAULT_FD (0x01)` - Set default file descriptors

## Data Structures

### File Entry (`file_entry_t`)
```c
typedef struct {
    char name[256];      // File/directory name
    uint8_t type;        // FILE_ENTRY_TYPE_FILE or FILE_ENTRY_TYPE_DIR
    uint8_t flags;       // Open flags (cache, fastseek, speedemu, write)
    uint64_t size;       // File size
    uint32_t date;       // Date stamp
    uint32_t time;       // Time stamp
    uint32_t last_status;
    uint8_t attrib;      // File attributes
    uint8_t pad[9];
} file_entry_t;  // Must be 32-byte aligned
```

### File Status (`file_status_t`)
```c
typedef struct {
    uint32_t result;     // Operation result
    uint64_t fsize;      // File size
    uint8_t fd;          // File descriptor (valid after open)
    uint8_t flags;       
    uint8_t pad[18];
} file_status_t;
```

### Open Flags
- `IPC_FILE_FLAG_DISABLECACHE (0x01)` - Disable caching
- `IPC_FILE_FLAG_DISABLEFASTSEEK (0x02)` - Disable fast seeking
- `IPC_FILE_FLAG_DISABLESPEEDEMU (0x04)` - Disable speed emulation
- `IPC_FILE_FLAG_WRITE (0x08)` - Open for writing

## Communication Flow Examples

### Opening a File
```c
// 1. Prepare file entry
file_entry_t entry;
strncpy(entry.name, "/path/to/file.txt", 256);
entry.type = FILE_ENTRY_TYPE_FILE;
entry.flags = IPC_FILE_FLAG_DISABLECACHE;

// 2. Flush cache
DCFlushRange(&entry, sizeof(file_entry_t));

// 3. Send command
_di_regs[DI_CMDBUF0] = DVD_FLIPPY_FILEAPI_BASE | IPC_FILE_OPEN;
_di_regs[DI_MAR] = (u32)&entry & 0x1FFFFFFF;
_di_regs[DI_LENGTH] = sizeof(file_entry_t);
_di_regs[DI_CR] = (DI_CR_RW | DI_CR_DMA | DI_CR_TSTART);

// 4. Wait for completion
while (_di_regs[DI_CR] & DI_CR_TSTART);

// 5. Get file descriptor from status
dvd_custom_status(&status);  // fd is in status.fd
```

### Reading File Data
```c
// Using file descriptor from open
_di_regs[DI_CMDBUF0] = DVD_OEM_READ | ((fd & 0xFF) << 16);
_di_regs[DI_CMDBUF1] = offset >> 2;  // Offset in 32-bit words
_di_regs[DI_CMDBUF2] = length;
_di_regs[DI_MAR] = (u32)buffer & 0x1FFFFFFF;
_di_regs[DI_LENGTH] = length;
_di_regs[DI_CR] = (DI_CR_DMA | DI_CR_TSTART);
```

## Important Considerations

### Memory Alignment
- All data structures must be 32-byte aligned for DMA
- Read buffers must be 32-byte aligned
- Transfer lengths are rounded up to 32-byte boundaries

### Cache Management
- `DCFlushRange()` before sending data to FlippyDrive
- `DCInvalidateRange()` after receiving data from FlippyDrive

### Error Handling
- Check `DI_SR & DI_SR_DEINT` for device errors
- Most functions return 0 on success, non-zero on error
- File operations set result in status structures

### Special Commands
Some commands use "magic" values for special operations:
- Bootloader boot: `CMDBUF1=0xabadbeef, CMDBUF2=0xcafe6969`
- Bootloader update: `CMDBUF1=0xabadbeef, CMDBUF2=0xdabfed69`
- Bootloader no update: `CMDBUF1=0xabadbeef, CMDBUF2=0xdecaf420`

## Usage in CubeBoot

CubeBoot uses FlippyDrive communication in two main ways:

1. **Through UFF abstraction** (`uff.c`):
   - `uf_open()` → `dvd_custom_open()`
   - `uf_read()` → `dvd_read_data()`
   - Used for loading settings, images, and IPL files

2. **Direct calls** (`sram.c`):
   - Creating Swiss directories
   - Managing Swiss configuration files
   - Direct file operations that bypass UFF

The FlippyDrive communication layer allows CubeBoot to treat the SD card as a filesystem while using the existing DVD interface hardware, making it transparent to the rest of the GameCube system.