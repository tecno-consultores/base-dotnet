# sinfallas/base-dotnet

[![Docker Pulls](https://img.shields.io/docker/pulls/sinfallas/base-dotnet?style=flat&logo=docker&color=blue)](https://hub.docker.com/r/sinfallas/base-dotnet)
[![Multi-Arch](https://img.shields.io/badge/Arch-linux%2Famd64%20%7C%20linux%2Farm64-informational)](https://hub.docker.com/r/sinfallas/base-dotnet)
[![Non-Root](https://img.shields.io/badge/User-10001%3A10001%20non--root-brightgreen)](https://hub.docker.com/r/sinfallas/base-dotnet)
[![License: GPL-2.0-only](https://img.shields.io/badge/License-GPL--2.0--only-blue.svg)](https://github.com/sinfallas/base-dotnet/blob/main/LICENSE)
[![Docs](https://img.shields.io/badge/Docs-EN%20%7C%20ES-0db7ed)](https://docs-11x.tecnoconsultores.net/qa-11x/docker-images/)

A ready-to-use, non-root, multi-architecture **.NET SDK** container image preloaded with **Stryker.NET** (mutation testing), **EF Core CLI (`dotnet-ef`)**, **CycloneDX SBOM generator**, and SDK-native **Roslyn security analyzers** — so you can build, format, test, and audit C# / ASP.NET Core projects without installing the .NET SDK on your host.

**Works 100% standalone** in any local project or CI/CD pipeline. It is also used as an official execution image by the [QA-11X](https://docs-11x.tecnoconsultores.net/qa-11x/) ecosystem, though **no QA-11X setup is required**.

---

## Quick Start (Standalone Usage)

### 1. Restore, build, and test your .NET solution

```bash
docker run --rm \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e NUGET_PACKAGES=/nuget/packages \
  -v "$(pwd):/workspace" \
  -v "${HOME}/.cache/nuget:/nuget/packages" \
  -w /workspace \
  sinfallas/base-dotnet:latest \
  bash -euo pipefail -c "dotnet restore && dotnet build --no-restore && dotnet test --no-restore"
```

### 2. Optional: Air-gapped offline build, test & Cobertura coverage (`--network none`)

After warming up `${HOME}/.cache/nuget` once, run fully offline with a read-only root filesystem:

```bash
docker run --rm --restart=no --network none --read-only \
  --cap-drop=ALL --security-opt=no-new-privileges:true \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e NUGET_PACKAGES=/nuget/packages \
  -v "$(pwd):/workspace" \
  -v "${HOME}/.cache/nuget:/nuget/packages:ro" \
  -w /workspace \
  sinfallas/base-dotnet:latest \
  bash -euo pipefail -c '
    dotnet format --verify-no-changes --no-restore
    dotnet test --no-restore --collect:"XPlat Code Coverage" --results-directory /tmp/testresults
  '
```

---

## Supported Tags & Architectures

| Tag | .NET SDK / Base Image | Architectures | Channel |
| :--- | :--- | :--- | :--- |
| `latest`, `11` | .NET `11` STS (`mcr.microsoft.com/dotnet/sdk:11.0`) | `linux/amd64`, `linux/arm64` | Current default |
| `10` | .NET `10` LTS (`mcr.microsoft.com/dotnet/sdk:10.0-noble`) | `linux/amd64`, `linux/arm64` | Long-Term Support |

---

## What's Included

- **SDK & Formatting:** .NET SDK (`10` LTS / `11` STS), `dotnet format`, SDK-native Roslyn analyzers (`AnalysisLevel=latest-all`).
- **Testing & Mutation:** Compatible with xUnit + Coverlet Cobertura coverage, plus preinstalled **`dotnet-stryker`** (`Stryker.NET` `5.2.0`).
- **Database & Supply Chain:** Preinstalled **`dotnet-ef`** (`11.0.1`) for EF Core migrations and **`dotnet-CycloneDX`** (`6.3.2`) for SBOM generation.
- **Container Defaults:** `USER 10001:10001` (`appuser`), `WORKDIR /workspace`, `HOME=/tmp`, `DOTNET_CLI_HOME=/tmp`, `NUGET_PACKAGES=/nuget/packages`, `DOTNET_CLI_TELEMETRY_OPTOUT=1`, `DOTNET_ROLL_FORWARD=Major`, `MSBUILDDISABLENODEREUSE=1`.

---

## Documentation, Source & Support

- **Full Standalone Guide, CI/CD & Mutation Recipes:** [English](https://docs-11x.tecnoconsultores.net/qa-11x/docker-images/) · [Español](https://docs-11x.tecnoconsultores.net/es/qa-11x/docker-images/)
- **Docker Troubleshooting (UID/GID, caches & read-only tips):** [docs-11x.tecnoconsultores.net/qa-11x/docker-troubleshooting/](https://docs-11x.tecnoconsultores.net/qa-11x/docker-troubleshooting/)
- **Source Code, Dockerfile & Local Build Guide:** [github.com/sinfallas/base-dotnet](https://github.com/sinfallas/base-dotnet)
- **License:** [GPL-2.0-only](https://github.com/sinfallas/base-dotnet/blob/main/LICENSE) — Copyright (C) 2026 Jesus Palencia (Tecno Consultores)
