# Multi-stage build: builder downloads Ghidra, final image is slim runtime
FROM openjdk:21-jdk-slim AS ghidra-builder

# Install only what's needed to fetch/unpack Ghidra
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    wget \
    unzip \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Arguments for Ghidra version - easy to update
ARG GHIDRA_VERSION=11.4.1
ARG GHIDRA_RELEASE_DATE=20250731
ARG GHIDRA_URL=https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_${GHIDRA_VERSION}_build/ghidra_${GHIDRA_VERSION}_PUBLIC_${GHIDRA_RELEASE_DATE}.zip
ENV GHIDRA_HOME=/opt/ghidra

# Download and unpack Ghidra in the builder stage
RUN wget --progress=dot:giga -O /tmp/ghidra.zip "${GHIDRA_URL}" && \
    unzip /tmp/ghidra.zip -d /opt/ && \
    rm -rf /opt/ghidra/docs && \
    mv /opt/ghidra_${GHIDRA_VERSION}_PUBLIC ${GHIDRA_HOME} && \
    rm /tmp/ghidra.zip

# Final slim runtime using JDK (JRE-only not available for 21 official)
FROM openjdk:21-jdk-slim
ENV GHIDRA_HOME=/opt/ghidra

# Install lightweight tools for helper scripts
RUN apt-get update && apt-get install -y --no-install-recommends \
    binutils \
 && rm -rf /var/lib/apt/lists/*

# Copy the Ghidra runtime from the builder
COPY --from=ghidra-builder ${GHIDRA_HOME} ${GHIDRA_HOME}

# Copy our custom scripts and entrypoint
COPY ./scripts/* /scripts/
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

# Working directory inside the container
WORKDIR /work

# Entrypoint and default command
ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["--help"]