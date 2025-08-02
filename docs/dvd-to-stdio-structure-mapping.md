# DVD to stdio Data Structure Mapping Guide

## Overview

When migrating from FlippyDrive DVD interface to stdio/libfat, the main challenge is converting between custom DVD structures (32-byte aligned for DMA) and standard POSIX structures. This document outlines the necessary mappings and conversions.

## Structure Mappings

### 1. File Status: `file_status_t` → Standard FILE operations

**DVD Structure:**
```c
typedef struct {
    uint32_t result;    // Operation result
    uint64_t fsize;     // File size (big-endian!)
    uint8_t fd;         // File descriptor
    uint8_t flags;      
    uint8_t pad[18];    // 32-byte alignment
} file_status_t;
```

**stdio Equivalent:**
```c
// For uf_open()
FILE *fp = fopen(path, "r");
// fd → FILE* pointer (store in static variable)

// For uf_size()
fseek(fp, 0, SEEK_END);
long size = ftell(fp);
fseek(fp, 0, SEEK_SET);
// fsize → size (handle endianness!)

// For error handling
// result → check fp == NULL and errno
```

### 2. File Entry: `file_entry_t` → `struct stat` + `struct dirent`

**DVD Structure:**
```c
typedef struct {
    char name[256];         // Filename
    uint8_t type;           // 0=file, 1=dir
    uint8_t flags;          
    uint64_t size;          
    uint32_t date;          
    uint32_t time;          
    uint32_t last_status;   
    uint8_t attrib;         // RDO, HID, SYS, DIR, ARC
    uint8_t pad[9];         
} file_entry_t;
```

**stdio Mapping:**
```c
// For directory reading
struct dirent *entry = readdir(dir);
// entry->d_name → file_entry_t.name

// For file info
struct stat st;
stat(path, &st);
// st.st_mode → file_entry_t.type (S_ISDIR/S_ISREG)
// st.st_size → file_entry_t.size
// st.st_mtime → file_entry_t.date/time

// Attribute mapping
// S_ISDIR(st.st_mode) → type = FILE_ENTRY_TYPE_DIR
// S_ISREG(st.st_mode) → type = FILE_ENTRY_TYPE_FILE
// st.st_mode & S_IWUSR → attrib & FILE_ATTRIB_FLAG_RDO
```

### 3. Filesystem Info: `fs_info_t` → `struct statvfs`

**DVD Structure:**
```c
typedef struct {
    uint32_t result;    
    uint64_t free;      // Free space
    uint64_t total;     // Total space
    uint8_t pad[12];    
} fs_info_t;
```

**stdio Mapping:**
```c
struct statvfs vfs;
statvfs("sd:/", &vfs);
// vfs.f_bavail * vfs.f_bsize → fs_info_t.free
// vfs.f_blocks * vfs.f_bsize → fs_info_t.total
```

## Key Conversion Issues

### 1. Endianness
```c
// DVD uses big-endian for file sizes
uint64_t dvd_size = __builtin_bswap64(file_status.fsize);

// stdio uses native endianness
size_t stdio_size = ftell(fp);
```

### 2. File Descriptors
```c
// DVD: uint8_t fd (0-255)
// stdio: FILE* pointer

// Need a mapping table or static storage:
static FILE* open_files[256];  // Simple approach
// OR
static FILE* current_file;      // Single file (current implementation)
```

### 3. Error Codes
```c
// DVD: Custom result codes in structures
// stdio: errno values

// Create mapping function:
FRESULT errno_to_fresult(int err) {
    switch(err) {
        case ENOENT: return FR_NO_FILE;
        case EACCES: return FR_DENIED;
        case ENOMEM: return FR_NOT_ENOUGH_CORE;
        default: return FR_DISK_ERR;
    }
}
```

### 4. Directory Iteration
```c
// DVD: Single entry per call
int dvd_custom_readdir(file_entry_t* dst, uint32_t fd);

// stdio: Iterator pattern
DIR* dir = opendir(path);
struct dirent* ent;
while ((ent = readdir(dir)) != NULL) {
    // Process entry
}
```

## Implementation Strategy

### Phase 1: Extend UFF Interface
```c
// Add to uff.h
typedef struct {
    char name[256];
    uint8_t type;
    uint64_t size;
    // Minimal compatible structure
} uf_fileinfo_t;

FRESULT uf_stat(const char* path, uf_fileinfo_t* info);
FRESULT uf_opendir(uf_dir_t* dir, const char* path);
FRESULT uf_readdir(uf_dir_t* dir, uf_fileinfo_t* info);
```

### Phase 2: Implement Conversions
```c
// In uff.c under USE_FAT_LIBFAT
FRESULT uf_stat(const char* path, uf_fileinfo_t* info) {
    struct stat st;
    char full_path[512];
    sprintf(full_path, "sd:/%s", path);
    
    if (stat(full_path, &st) != 0) {
        return errno_to_fresult(errno);
    }
    
    strncpy(info->name, path, 255);
    info->type = S_ISDIR(st.st_mode) ? FILE_ENTRY_TYPE_DIR : FILE_ENTRY_TYPE_FILE;
    info->size = st.st_size;
    
    return FR_OK;
}
```

### Phase 3: Update Direct DVD Calls
```c
// Before:
file_entry_t entry;
dvd_custom_readdir(&entry, fd);

// After:
uf_fileinfo_t info;
uf_readdir(&dir, &info);
// Map info fields to entry if needed
```

## Critical Considerations

1. **Memory Alignment**: stdio doesn't require 32-byte alignment, but keep it for compatibility
2. **Path Handling**: libfat uses "sd:/" prefix, DVD uses absolute paths
3. **File Handle Limits**: stdio has system limits, DVD had 256 fd limit
4. **Performance**: stdio open/close is expensive - implement caching
5. **Thread Safety**: Neither implementation is thread-safe

## Testing Requirements

1. Verify endianness conversion for multi-byte fields
2. Test error code mappings match expected behavior
3. Ensure directory traversal works identically
4. Check file size reporting for large files (>4GB)
5. Validate attribute mappings preserve functionality