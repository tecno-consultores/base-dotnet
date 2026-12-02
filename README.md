# sinfallas/base-dotnet

**Non-Root Ephemeral C# & ASP.NET Core QA / DevSecOps Docker Image for [`QA-11X`](https://github.com/tecno-consultores/qa-11x) (`Rule Zero` Compliant).**

[![License: GPL v2](https://img.shields.io/badge/License-GPL--2.0--only-blue.svg)](https://github.com/sinfallas/base-dotnet/blob/main/LICENSE)
[![Docker Pulls](https://img.shields.io/docker/pulls/sinfallas/base-dotnet)](https://hub.docker.com/r/sinfallas/base-dotnet)
[![Rule Zero: Ephemeral Docker](https://img.shields.io/badge/Rule%20Zero-Non--Root%20%7C%20Offline--Ready-0db7ed)](https://github.com/tecno-consultores/qa-11x)
[![Multi-Arch](https://img.shields.io/badge/Arch-linux%2Famd64%20%7C%20linux%2Farm64-informational)](https://hub.docker.com/r/sinfallas/base-dotnet)
[![Trivy Scan](https://img.shields.io/badge/Trivy-HIGH%2FCRITICAL%20%3D%200-brightgreen)](https://github.com/sinfallas/base-dotnet)

`sinfallas/base-dotnet` is the official zero-host-contamination C# & ASP.NET Core execution environment for the **QA-11X** standard. It packages the .NET SDK alongside strict Roslyn security/complexity analyzers, xUnit, native Cobertura XML coverage via Coverlet, Stryker.NET mutation testing, EF Core migration verification, and CycloneDX SBOM generation—engineered to run deterministically under arbitrary non-root UIDs (`-u "$(id -u):$(id -g)"`) and air-gapped networks (`--network none`).

---

## 📦 Pre-Baked Tooling Matrix

| Layer (QA-11X Pyramid) | Tool / Component | Purpose in `FULL_11X` / `standard` |
| :--- | :--- | :--- |
| **SDK & Compiler** | `.NET SDK` (`10`, `11`), `dotnet format` | Strict compilation (`<Nullable>enable</Nullable>`, `<TreatWarningsAsErrors>true</TreatWarningsAsErrors>`) and `--no-restore` offline runs |
| **L1–L2: SAST & Complexity** | SDK-native `Roslyn Analyzers` (`AnalysisLevel=latest-all`) | Enforces built-in OWASP/STIG rules (`CA2100`, `CA3001`, `SYSLIB0011`, `CA5350`, `CA5351`, `CA5394`) and code quality gates via `Directory.Build.props` + `.editorconfig` (zero abandoned third-party analyzer packages) |
| **L3: Coverage (`>= 95%`)** | `xUnit` + `Coverlet` (`coverlet.collector`) | Emits native `coverage.cobertura.xml` directly compatible with QA-11X differential gates (`>= 95%`) |
| **L4: DB Parity (Optional)** | `dotnet-ef` (EF Core CLI) | Offline model parity (`HasPendingModelChanges`) & PostgreSQL 17 RLS migration verification |
| **L5: SCA & Supply Chain** | `dotnet-CycloneDX`, `dotnet restore --locked-mode`, `dotnet list package --vulnerable` | Deterministic `packages.lock.json` lockfile auditing and CycloneDX `bom.json` generation |
| **L8: Mutation (`MSI >= 80%`)** | `dotnet-stryker` (Stryker.NET) | Full or diff-scoped (`--since`) C# AST mutation testing (`stryker-config.json`) |

---

## 🏷️ Supported Tags & Architectures

Built for **`linux/amd64`** and **`linux/arm64`** with continuous vulnerability gating (`Trivy HIGH/CRITICAL = 0`) from a single parameterized `Dockerfile` orchestrated by `docker-bake.hcl` (with `DOTNET_ROLL_FORWARD=Major` unified across both releases):

| Tag | .NET SDK / Base OS | Architectures | Notes / Channel |
| :--- | :--- | :--- | :--- |
| `latest`, `11` | .NET `11` STS (`mcr.microsoft.com/dotnet/sdk:11.0`) | `linux/amd64`, `linux/arm64` | Current QA-11X default + global QA CLI tools |
| `10` | .NET `10` LTS (`mcr.microsoft.com/dotnet/sdk:10.0-noble`) | `linux/amd64`, `linux/arm64` | Long-Term Support + global QA CLI tools |

---

## ⚡ Quickstart (`Rule Zero` Ephemeral Execution)

Nothing is installed on your workstation. Mount your workspace, map your host UID/GID so `bin/` and `obj/` artifacts never pollute permissions, and execute hermetically:

### 1. Pre-Restore NuGet Packages (Online Warm-Up)

Populate a local NuGet cache once before switching to `--network none`:

```bash
docker run --rm --restart=no \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e DOTNET_CLI_HOME=/tmp \
  -e DOTNET_CLI_TELEMETRY_OPTOUT=1 \
  -e NUGET_PACKAGES=/nuget/packages \
  -v "$(pwd):/workspace" \
  -v "${HOME}/.cache/qa-11x-nuget:/nuget/packages" \
  -w /workspace \
  sinfallas/base-dotnet:latest \
  dotnet restore --locked-mode
```

### 2. Air-Gapped Format, Strict Build & Roslyn SAST (`--network none`)

```bash
docker run --rm --restart=no --network none --read-only \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e DOTNET_CLI_HOME=/tmp \
  -e DOTNET_CLI_TELEMETRY_OPTOUT=1 \
  -e NUGET_PACKAGES=/nuget/packages \
  -v "$(pwd):/workspace" \
  -v "${HOME}/.cache/qa-11x-nuget:/nuget/packages:ro" \
  -w /workspace \
  sinfallas/base-dotnet:latest \
  sh -c "dotnet format --verify-no-changes --no-restore && dotnet build --no-restore -warnaserror -p:Nullable=enable"
```

### 3. Unit Tests & Cobertura XML Coverage (`>= 95%` Gate)

```bash
docker run --rm --restart=no --network none --read-only \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e DOTNET_CLI_HOME=/tmp \
  -e DOTNET_CLI_TELEMETRY_OPTOUT=1 \
  -e NUGET_PACKAGES=/nuget/packages \
  -v "$(pwd):/workspace" \
  -v "${HOME}/.cache/qa-11x-nuget:/nuget/packages:ro" \
  -w /workspace \
  sinfallas/base-dotnet:latest \
  dotnet test --no-restore \
    --collect:"XPlat Code Coverage" \
    --results-directory /tmp/testresults \
    -- DataCollectionRunSettings.DataCollectors.DataCollector.Configuration.Format=cobertura
```

### 4. Incremental Mutation Testing (`Stryker.NET`)

Enforce `MSI >= 80%` across modified C# files without mutating untouched assemblies:

```bash
docker run --rm --restart=no --network none --read-only \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e DOTNET_CLI_HOME=/tmp \
  -e DOTNET_CLI_TELEMETRY_OPTOUT=1 \
  -e NUGET_PACKAGES=/nuget/packages \
  -v "$(pwd):/workspace" \
  -v "${HOME}/.cache/qa-11x-nuget:/nuget/packages:ro" \
  -w /workspace \
  sinfallas/base-dotnet:latest \
  dotnet stryker --since:origin/main --break-at 80
```

### 5. Supply-Chain Audit & CycloneDX SBOM

```bash
docker run --rm --restart=no --network none --read-only \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -e DOTNET_CLI_HOME=/tmp \
  -e DOTNET_CLI_TELEMETRY_OPTOUT=1 \
  -e NUGET_PACKAGES=/nuget/packages \
  -v "$(pwd):/workspace" \
  -v "${HOME}/.cache/qa-11x-nuget:/nuget/packages:ro" \
  -w /workspace \
  sinfallas/base-dotnet:latest \
  dotnet CycloneDX *.sln -F Json -u /nuget/packages -o . -fn bom.json --disable-package-restore
```

---

## 🔧 Critical Environment Variables for Offline & Non-Root Mode

To guarantee smooth execution under `-u "$(id -u):$(id -g)"` with `--network none --read-only` and workstation anti-freeze constraints (`QA_MAX_CONCURRENT_CONTAINERS=1`), the image pre-sets:

| Variable | Recommended Value | Rationale |
| :--- | :--- | :--- |
| `HOME` / `DOTNET_CLI_HOME` | `/tmp` | Prevents first-run certificate/workload metadata crashes when running under arbitrary unprivileged host UIDs. |
| `NUGET_PACKAGES` | `/nuget/packages` | Decouples global NuGet cache from `$HOME` so pre-restored packages mount cleanly as `:ro` with `--no-restore`. |
| `NUGET_SCRATCH` / `NUGET_HTTP_CACHE_PATH` / `NUGET_PLUGINS_CACHE_PATH` | `/tmp/nuget-*` | Routes all ephemeral NuGet temp files into writable `/tmp`. |
| `DOTNET_CLI_TELEMETRY_OPTOUT` / `DOTNET_EnableDiagnostics` | `1` / `0` | Disables background telemetry sockets and diagnostic pipes inside `--network none --read-only` containers. |
| `DOTNET_NOLOGO` / `MSBUILDDISABLENODEREUSE` | `1` | Keeps CLI output deterministic for MCP parsers and prevents lingering MSBuild worker processes. |

---

## 🛡️ Security & Rule Zero Guarantees

* **Zero Host Pollution:** No local `.NET SDK`, workloads, lingering MSBuild build-servers, or global `~/.dotnet/tools` installed on developer workstations.
* **Non-Root by Design:** Default `UID 10001:10001` (`appuser`) and world-executable `/opt/dotnet-tools` (`dotnet-stryker`, `dotnet-ef`, `dotnet-CycloneDX`) run cleanly under any UID/GID.
* **Anti-Evasion & STIG Ready:** Built to complement QA-11X gates blocking `[ExcludeFromCodeCoverage]` evasion, `BinaryFormatter` deserialization, and raw SQL interpolation (`FromSqlRaw`).
* **Zero High/Critical CVEs:** Continuously scanned with Aqua Trivy (`0.76.2`, `HIGH,CRITICAL = 0` blocking gate before image publication).

---

## 🛠️ Local Build, `docker-bake.hcl` & Trivy Certification

The embedded `example/` solution enforces `RestorePackagesWithLockFile=true` (`--locked-mode`), SDK-native Roslyn analyzers (`AnalysisLevel=latest-all`), xUnit + Coverlet, Stryker.NET, CycloneDX, and includes a negative security fixture (`negative_fixtures/BadSecurity.cs`, triggering `CA5350`):

```bash
# Preview resolved Bake plan and audit Dockerfile IaC
./build.sh --print
./build.sh --check

# Build, run offline/read-only positive + negative validation and Trivy gate locally without pushing
./build.sh --local
./build.sh --local 11

# Verify linux/arm64 execution explicitly
./build.sh --arm64-check

# Certify zero HIGH/CRITICAL vulnerabilities (Rule Zero gate)
docker run --rm --restart=no \
  -v /var/run/docker.sock:/var/run/docker.sock:ro \
  -v qa11x_trivy_cache:/root/.cache/trivy \
  aquasec/trivy:0.76.2@sha256:8f6bb947dbc528902e11f2f5be52f7b519f6a39d5d148f41166f2040499768fb image \
  --severity HIGH,CRITICAL \
  --ignore-unfixed \
  --exit-code 1 \
  sinfallas/base-dotnet:latest
```

---

## 📄 Source Code, Author, Copyright & License

* **GitHub Repository:** [https://github.com/sinfallas/base-dotnet](https://github.com/sinfallas/base-dotnet)
* **Docker Hub:** [https://hub.docker.com/r/sinfallas/base-dotnet](https://hub.docker.com/r/sinfallas/base-dotnet)
* **Author:** Jesus Palencia (`<sinfallas@gmail.com>`)
* **Copyright:** `Copyright (C) 2026 Jesus Palencia <sinfallas@gmail.com> (Creado en Tecno Consultores)`
* **License:** Distributed under the [GNU General Public License v2.0 only (`GPL-2.0-only`)](https://github.com/sinfallas/base-dotnet/blob/main/LICENSE).
