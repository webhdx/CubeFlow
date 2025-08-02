FROM webhdx/devkitppc-libogc2:latest

# Install pip for Python and Go for validation scripts
RUN apt-get update && apt-get install -y python3-pip golang && rm -rf /var/lib/apt/lists/*

# Remove conflicting package and install libfat using dkp-pacman
RUN dkp-pacman -Syu --noconfirm && \
    dkp-pacman -R --noconfirm libogc2-libdvm-git || true && \
    dkp-pacman -S --noconfirm libogc2-libfat-git && \
    dkp-pacman -Scc --noconfirm

# Set working directory
WORKDIR /workspace

# Install Python dependencies from requirements.txt
COPY patches/scripts/requirements.txt /tmp/requirements.txt
RUN pip3 install --break-system-packages -r /tmp/requirements.txt

# Ensure devkitPro environment variables are set
ENV DEVKITPRO=/opt/devkitpro
ENV DEVKITPPC=/opt/devkitpro/devkitPPC
ENV PATH="/opt/devkitpro/devkitPPC/bin:/opt/devkitpro/tools/bin:${PATH}"