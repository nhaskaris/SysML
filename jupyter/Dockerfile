# Two stages: the first builds the conda environment (it needs conda, git and node); the second is a plain
# Debian that receives only the finished environment, so the conda install, package caches, the cloned
# release repository and node never reach the final image (about half the size of a single-stage build).

# ---------------------------------------------------------------- build stage
FROM continuumio/miniconda3 AS builder

ARG RELEASE_TAG=2026-08

RUN apt-get -o Acquire::Retries=5 update && apt-get -o Acquire::Retries=5 install -y --no-install-recommends git ca-certificates \
    && rm -rf /var/lib/apt/lists/*

SHELL ["/bin/bash", "-c"]

# Python env + Java 21 (kernel runs with whatever `java` is on PATH)
# `conda clean` must be in the same RUN, otherwise the package cache stays in an earlier image layer.
RUN conda create -n sysml -y -c conda-forge python=3.11 openjdk=21 && conda clean -afy
ENV PATH=/opt/conda/envs/sysml/bin:$PATH CONDA_DEFAULT_ENV=sysml CONDA_PREFIX=/opt/conda/envs/sysml

# Shallow clone of just the tagged release (the full history is ~2 GB), and an emptied conda cache after
# the kernel install.
RUN git clone --depth 1 --branch ${RELEASE_TAG} https://github.com/Systems-Modeling/SysML-v2-Release.git /opt/SysML-v2-Release \
    && cd /opt/SysML-v2-Release/install/jupyter && chmod +x install.sh \
    && source /opt/conda/etc/profile.d/conda.sh && conda activate sysml && ./install.sh \
    && conda clean -afy

# Point %publish at the local API (overridable via ISYSML_API_BASE_PATH env)
COPY patch_kernel.py /patch_kernel.py
RUN python /patch_kernel.py http://api:9000

# ---------------------------------------------------------------- final image
# The environment is copied to the same path, because conda environments contain absolute paths.
FROM debian:trixie-slim

COPY --from=builder /opt/conda/envs/sysml /opt/conda/envs/sysml
ENV PATH=/opt/conda/envs/sysml/bin:$PATH CONDA_DEFAULT_ENV=sysml CONDA_PREFIX=/opt/conda/envs/sysml

RUN mkdir -p /home/jovyan/notebooks
WORKDIR /home/jovyan/notebooks
EXPOSE 8888
CMD ["jupyter", "lab", "--ip=0.0.0.0", "--port=8888", "--no-browser", "--allow-root", \
     "--ServerApp.token=", "--ServerApp.password="]
