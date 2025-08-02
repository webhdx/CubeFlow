# CubeBoot DevContainer Setup

This devcontainer provides a complete development environment for building CubeBoot using DevkitPPC and libogc2.

## Prerequisites

- Docker Desktop installed and running
- Visual Studio Code with the "Dev Containers" extension

## What's Included

- Base image: `webhdx/devkitppc-libogc2`
- libfat installed via `dkp-pacman`
- Zsh shell with Oh My Zsh
- Development tools: git, make, python3
- VS Code extensions for C/C++, Makefiles, Assembly

## Usage

1. Open VS Code
2. Open the CubeBoot project folder
3. VS Code should prompt "Reopen in Container" - click it
4. If not prompted, use Command Palette (Cmd/Ctrl+Shift+P) → "Dev Containers: Reopen in Container"
5. Wait for the container to build (first time only)

## Building the Project

Once inside the container, you can build the project using:

```bash
# Build all components
./build.sh

# Clean build
./build.sh clean

# Build all including IPL tools
./build.sh all

# Or build individual components
make -C entry
make -C cubeboot
make -C patches
make -C ipl

# Validate patches after building
make -C cubeboot validate
```

## Environment Variables

The container sets up the following environment variables:
- `DEVKITPRO=/opt/devkitpro`
- `DEVKITPPC=/opt/devkitpro/devkitPPC`

## VS Code Extensions

The devcontainer automatically installs:
- C/C++ extension for IntelliSense
- Makefile Tools
- Assembly support
- Linker Script support

## Troubleshooting

### Container fails to start
- Ensure Docker Desktop is running
- Check that the image `webhdx/devkitppc-libogc2:latest` can be pulled

### Build errors
- The container uses libogc2 (not original libogc)
- Ensure all environment variables are set correctly
- Check that all required source files are present

### Permission issues
- The container runs as the `vscode` user
- Files created in the container will be owned by your host user