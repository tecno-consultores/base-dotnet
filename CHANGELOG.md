# Changelog

All notable changes to `sinfallas/base-dotnet` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.1.0] - 2026-12-31

### Added
- Added standalone Docker Hub overview (`DOCKERHUB.md`).

### Security
- Built `dotnet-stryker` `5.2.0` from commit-pinned upstream source (`66294b6c`) with `YamlDotNet` upgraded from `18.1.0` to `18.1.2` in a `$BUILDPLATFORM` builder stage to resolve `CVE-2026-142212` (`HIGH`).

## [2026-12-18]

### Security
- Pruned unused Canonical `/usr/bin/pebble` binary embedded in the Ubuntu `26.04`-based `mcr.microsoft.com/dotnet/sdk:11.0` image to resolve 8 `HIGH` Go stdlib CVEs.

### Changed
- Bumped `DOTNET_EF_VERSION` to `10.0.16` (.NET 10) and `11.0.1` (.NET 11) in `Dockerfile` and `docker-bake.hcl`.
- Restored executable mode (`+x`) on `build.sh`.
- Migrated legacy `changelog` to Keep a Changelog format (`CHANGELOG.md`).

## [2026-12-13]

### Security
- Pruned unused `dotnet-user-jwts` SDK tool in `Dockerfile` to resolve `CVE-2026-128145`.

## [2026-12-02]

### Changed
- Unified `Dockerfile-10` and `Dockerfile-11` into a single parameterized `Dockerfile` + `docker-bake.hcl` matrix (`10`, `11`, `latest`).

### Added
- Added Roslyn `AnalysisLevel=latest-all`, `--locked-mode` validation, negative security fixture, and `linux/arm64` validation.

## [2026-12-01]

### Added
- Initial hardened non-root (`10001:10001`) .NET `10` LTS / `11` STS QA-11X v3.0 images with `dotnet-ef`, `dotnet-stryker`, and `dotnet-CycloneDX`.
- Added `build.sh` with `--local` mode, NuGet warm-up, offline read-only smoke test over `example/`, and Trivy `0.76.2` (`HIGH,CRITICAL = 0`) gate.
