#!/bin/bash

# Build script for CubeBoot project
set -e

echo "Building CubeBoot components..."

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Function to build a component
build_component() {
    local component=$1
    echo -e "${GREEN}Building $component...${NC}"
    
    if make -C $component; then
        echo -e "${GREEN}✓ $component built successfully${NC}"
    else
        echo -e "${RED}✗ Failed to build $component${NC}"
        exit 1
    fi
}

# Clean build if requested
if [ "$1" == "clean" ]; then
    echo "Cleaning all components..."
    make -C entry clean
    make -C cubeboot clean  
    make -C patches clean
    make -C ipl clean
    echo "Clean complete."
    exit 0
fi

# Build all components in the correct order
build_component "patches"
build_component "cubeboot"
build_component "entry"

# Build IPL tools if requested
if [ "$1" == "all" ]; then
    build_component "ipl"
fi

echo -e "\n${GREEN}Build complete!${NC}"

# Validate patches if cubeboot was built
if [ -f "cubeboot/cubeboot.dol" ]; then
    echo -e "\n${GREEN}Validating patches...${NC}"
    make -C cubeboot validate
fi