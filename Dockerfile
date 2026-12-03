FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_BREAK_SYSTEM_PACKAGES=1

RUN apt-get update && apt-get install -y --no-install-recommends \
    bash \
    build-essential \
    ca-certificates \
    clang \
    cmake \
    git \
    llvm \
    python3 \
    python3-pip \
    python3-venv \
    && rm -rf /var/lib/apt/lists/*

# Dependencias Python do Fuzz4All (PyTorch CPU-only para manter a imagem enxuta)
RUN pip3 install --no-cache-dir \
    --extra-index-url https://download.pytorch.org/whl/cpu \
    torch \
    transformers \
    openai \
    rich \
    click \
    PyYAML \
    python-dotenv \
    tiktoken \
    requests

# Runtime dos sanitizers (ASan, UBSan, LibFuzzer e llvm-cov profile) para clang-18
RUN apt-get update && apt-get install -y --no-install-recommends \
    libclang-rt-18-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /workspace

CMD ["/bin/bash"]
