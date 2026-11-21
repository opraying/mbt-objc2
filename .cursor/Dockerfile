# Cloud Agent image. Do not COPY the repo — Cursor checks out the commit.
# Native Foundation / runtime.m linking is macOS-only; this image is Linux.

FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    bash \
    ca-certificates \
    curl \
    git \
    sudo \
    build-essential \
    clang \
    llvm \
    libclang-dev \
    pkg-config \
    python3 \
    && rm -rf /var/lib/apt/lists/*

RUN id -u ubuntu >/dev/null 2>&1 || useradd -m -s /bin/bash ubuntu \
    && echo 'ubuntu ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/ubuntu \
    && chmod 0440 /etc/sudoers.d/ubuntu

USER ubuntu
WORKDIR /home/ubuntu
ENV HOME=/home/ubuntu
ENV PATH="/home/ubuntu/.moon/bin:${PATH}"
# Ubuntu 24.04 clang/llvm 18; translator and FFI stubs look this up.
ENV LIBCLANG_PATH=/usr/lib/llvm-18/lib

RUN curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash \
    && echo 'export PATH="$HOME/.moon/bin:$PATH"' >> /home/ubuntu/.bashrc \
    && echo 'export LIBCLANG_PATH="${LIBCLANG_PATH:-/usr/lib/llvm-18/lib}"' >> /home/ubuntu/.bashrc
