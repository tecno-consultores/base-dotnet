# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Jesus Palencia <sinfallas@gmail.com> (Creado en Tecno Consultores)

ARG DOTNET_BASE_TAG=11.0
ARG DOTNET_STRYKER_VERSION="5.2.0"
ARG DOTNET_STRYKER_COMMIT="66294b6cc0c2e924fa03e974d62c09b9ed82c6da"
ARG YAMLDOTNET_PATCH="18.1.2"

# Build dotnet-stryker from pinned source with YamlDotNet >= 18.1.2 (CVE-2026-142212)
FROM --platform=$BUILDPLATFORM mcr.microsoft.com/dotnet/sdk:10.0-noble AS stryker-builder

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

ARG DOTNET_STRYKER_VERSION
ARG DOTNET_STRYKER_COMMIT
ARG YAMLDOTNET_PATCH

ENV DOTNET_CLI_TELEMETRY_OPTOUT="1" \
    DOTNET_SKIP_FIRST_TIME_EXPERIENCE="1" \
    DOTNET_NOLOGO="1" \
    MSBUILDDISABLENODEREUSE="1"

RUN DEBIAN_FRONTEND=noninteractive apt-get update -qq \
    && DEBIAN_FRONTEND=noninteractive apt-get -y install --no-install-recommends --no-install-suggests \
        ca-certificates git \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /tmp/stryker-src /out/nupkg \
    && git init /tmp/stryker-src \
    && git -C /tmp/stryker-src remote add origin https://github.com/stryker-mutator/stryker-net.git \
    && git -C /tmp/stryker-src fetch --depth 1 origin "refs/tags/dotnet-stryker@${DOTNET_STRYKER_VERSION}" \
    && git -C /tmp/stryker-src checkout --detach FETCH_HEAD \
    && [[ "$(git -C /tmp/stryker-src rev-parse HEAD)" == "${DOTNET_STRYKER_COMMIT}" ]] \
    && sed -i "s|Include=\"YamlDotNet\" Version=\"[^\"]*\"|Include=\"YamlDotNet\" Version=\"${YAMLDOTNET_PATCH}\"|" \
        /tmp/stryker-src/src/Directory.Packages.props \
    && grep -q "Include=\"YamlDotNet\" Version=\"${YAMLDOTNET_PATCH}\"" /tmp/stryker-src/src/Directory.Packages.props \
    && find /tmp/stryker-src/src -name 'packages.lock.json' -delete \
    && HOME=/root DOTNET_CLI_HOME=/root dotnet pack \
        /tmp/stryker-src/src/Stryker.CLI/Stryker.CLI/Stryker.CLI.csproj \
        -c Release \
        -p:RestorePackagesWithLockFile=false \
        -p:ContinuousIntegrationBuild=false \
        -p:EnableSourceControlManagerQueries=false \
        -o /out/nupkg \
    && test -f "/out/nupkg/dotnet-stryker.${DOTNET_STRYKER_VERSION}.nupkg" \
    && rm -rf /tmp/stryker-src /root/.nuget /root/.dotnet /root/.cache

FROM mcr.microsoft.com/dotnet/sdk:${DOTNET_BASE_TAG}

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

ARG DOTNET_VERSION="11"
ARG DOTNET_CHANNEL="STS"
ARG DOTNET_EF_VERSION="11.0.1"
ARG DOTNET_STRYKER_VERSION="5.2.0"
ARG DOTNET_CYCLONEDX_VERSION="6.3.2"

ENV HOME="/tmp" \
    DOTNET_CLI_HOME="/tmp" \
    NUGET_PACKAGES="/nuget/packages" \
    NUGET_SCRATCH="/tmp/nuget-scratch" \
    NUGET_HTTP_CACHE_PATH="/tmp/nuget-http-cache" \
    NUGET_PLUGINS_CACHE_PATH="/tmp/nuget-plugins-cache" \
    DOTNET_CLI_TELEMETRY_OPTOUT="1" \
    DOTNET_SKIP_FIRST_TIME_EXPERIENCE="1" \
    DOTNET_NOLOGO="1" \
    MSBUILDDISABLENODEREUSE="1" \
    DOTNET_EnableDiagnostics="0" \
    DOTNET_ROLL_FORWARD="Major" \
    PATH="/opt/dotnet-tools:$PATH"

WORKDIR /workspace

RUN DEBIAN_FRONTEND=noninteractive apt-get update -qq \
    && DEBIAN_FRONTEND=noninteractive apt-get -y dist-upgrade \
    && DEBIAN_FRONTEND=noninteractive apt-get -y install --no-install-recommends --no-install-suggests \
        ca-certificates tzdata curl git bash \
    && apt-get clean \
    && DEBIAN_FRONTEND=noninteractive apt-get -y autoremove --purge \
    && rm -rf /usr/bin/pebble /var/lib/pebble /var/lib/apt/lists/* /var/cache/apt/archives/* /root/.cache /tmp/*

COPY --from=stryker-builder /out/nupkg /tmp/stryker-nupkg

# Prune unused local-dev dotnet-user-jwts SDK tool (.NET 10.0.405 bundles vulnerable Microsoft.Bcl.Cryptography 10.0.2 / CVE-2026-128145)
RUN mkdir -p /opt/dotnet-tools /nuget/packages /workspace \
    && HOME=/root DOTNET_CLI_HOME=/root dotnet tool install --tool-path /opt/dotnet-tools dotnet-ef --version "${DOTNET_EF_VERSION}" \
    && HOME=/root DOTNET_CLI_HOME=/root dotnet tool install --tool-path /opt/dotnet-tools dotnet-stryker --version "${DOTNET_STRYKER_VERSION}" --source /tmp/stryker-nupkg \
    && HOME=/root DOTNET_CLI_HOME=/root dotnet tool install --tool-path /opt/dotnet-tools CycloneDX --version "${DOTNET_CYCLONEDX_VERSION}" \
    && rm -rf /tmp/stryker-nupkg /usr/share/dotnet/sdk/*/DotnetTools/dotnet-user-jwts \
    && groupadd -g 10001 appgroup \
    && useradd -u 10001 -g appgroup -m -d /home/appuser -s /usr/sbin/nologin appuser \
    && chmod -R a+rX /opt/dotnet-tools /usr/share/dotnet /nuget \
    && chown -R 10001:10001 /workspace /nuget /home/appuser \
    && rm -rf /root/.dotnet /root/.nuget /root/.cache \
    && find /tmp -mindepth 1 -delete

HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD dotnet --version >/dev/null && dotnet-ef --version >/dev/null && dotnet-stryker --help >/dev/null || exit 1

ARG BUILD_DATE=""
LABEL org.opencontainers.image.authors="Jesus Palencia <sinfallas@gmail.com> (Creado en Tecno Consultores)" \
      org.opencontainers.image.title="sinfallas/base-dotnet" \
      org.opencontainers.image.description="Hardened non-root .NET ${DOTNET_VERSION} ${DOTNET_CHANNEL} QA-11X v3.0 runner with SDK Roslyn analyzers, dotnet-ef, dotnet-stryker and dotnet-CycloneDX" \
      org.opencontainers.image.source="https://github.com/sinfallas/base-dotnet" \
      org.opencontainers.image.url="https://hub.docker.com/r/sinfallas/base-dotnet" \
      org.opencontainers.image.licenses="GPL-2.0-only" \
      org.opencontainers.image.version="${DOTNET_VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}"

USER 10001:10001
CMD ["/bin/bash"]
