#!/usr/bin/env bash
# Made by Sinfallas <sinfallas@gmail.com>
# Licence: GPL-2.0-only

set -euo pipefail

if [[ "$EUID" -eq 0 ]]; then
	printf '\033[0;31mERROR: NO debe ejecutarse como root.\033[0m\n' >&2
	exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

readonly IMAGE_NAME="sinfallas/base-dotnet"
readonly BUILDER_NAME="container-builder"
readonly PLATFORMS="linux/arm64,linux/amd64"
readonly TRIVY_IMAGE="aquasec/trivy:0.76.2@sha256:8f6bb947dbc528902e11f2f5be52f7b519f6a39d5d148f41166f2040499768fb"
readonly TRIVY_DB_REPOS="public.ecr.aws/aquasecurity/trivy-db:2,ghcr.io/aquasecurity/trivy-db:2,mirror.gcr.io/aquasec/trivy-db:2"
readonly TRIVY_JAVA_DB_REPOS="public.ecr.aws/aquasecurity/trivy-java-db:1,ghcr.io/aquasecurity/trivy-java-db:1,mirror.gcr.io/aquasec/trivy-java-db:1"

LOCAL_ONLY=0
while [[ $# -gt 0 ]]; do
	case "$1" in
		--local)
			LOCAL_ONLY=1
			shift
			;;
		-h|--help)
			printf 'Uso: %s [--local]\n' "${BASH_SOURCE[0]}"
			printf '  --local  Compila y certifica localmente (smoke + Trivy) sin publicar multi-arch.\n'
			exit 0
			;;
		*)
			printf '\033[0;31mERROR: Opción desconocida: %s\033[0m\n' "$1" >&2
			exit 1
			;;
	esac
done
readonly LOCAL_ONLY

case "$(uname -m)" in
	x86_64|amd64)
		HOST_PLATFORM="linux/amd64"
		;;
	aarch64|arm64)
		HOST_PLATFORM="linux/arm64"
		;;
	*)
		printf '\033[0;31mERROR: Arquitectura de host no soportada: %s.\033[0m\n' "$(uname -m)" >&2
		exit 1
		;;
esac
readonly HOST_PLATFORM

ACTIVE_TEST_TAG=""
ACTIVE_TMP_DIR=""
CREATED_BUILDER=0

limpiar_recursos_temporales() {
	if [[ -n "$ACTIVE_TEST_TAG" ]]; then
		docker image rm -f "$ACTIVE_TEST_TAG" >/dev/null 2>&1 || true
	fi
	if [[ -n "$ACTIVE_TMP_DIR" && -d "$ACTIVE_TMP_DIR" ]]; then
		rm -rf "$ACTIVE_TMP_DIR" >/dev/null 2>&1 || true
	fi
	if [[ "$CREATED_BUILDER" -eq 1 ]]; then
		docker buildx rm -f "$BUILDER_NAME" >/dev/null 2>&1 || true
		CREATED_BUILDER=0
	fi
}

trap limpiar_recursos_temporales EXIT

if ! docker info >/dev/null 2>&1; then
	printf '\033[0;31mERROR: El demonio de Docker no está disponible o el usuario no tiene permisos.\033[0m\n' >&2
	exit 1
fi

if [[ ! -f "${SCRIPT_DIR}/example/QaSmoke.sln" ]]; then
	printf '\033[0;31mERROR: Falta el proyecto semilla example/QaSmoke.sln en %s.\033[0m\n' "$SCRIPT_DIR" >&2
	exit 1
fi

if [[ -t 1 ]]; then
	clear || true
fi

CURRENT_DATE="$(date -u +'%Y-%m-%dT%H:%M:%SZ')"
readonly CURRENT_DATE

validar_imagen() {
	local test_tag="$1"
	local dotnet_major="$2"
	local tfm="net${dotnet_major}.0"
	local host_uid
	local host_gid
	host_uid="$(id -u)"
	host_gid="$(id -g)"

	ACTIVE_TMP_DIR="$(mktemp -d)"
	local work_dir="${ACTIVE_TMP_DIR}/work"
	local nuget_dir="${ACTIVE_TMP_DIR}/nuget"
	mkdir -p "$work_dir" "$nuget_dir"
	cp -a "${SCRIPT_DIR}/example/." "$work_dir/"

	printf '\033[1;33m==> Validando %s (%s) en modo no-root, read-only y air-gapped...\033[0m\n' "$test_tag" "$tfm"
	docker run --rm --restart=no "$test_tag" bash -euo pipefail -c '
		[[ "$(id -u)" -eq 10001 ]]
		dotnet --version >/dev/null
		dotnet-ef --version >/dev/null
		dotnet-stryker --help >/dev/null
		dotnet-CycloneDX --help >/dev/null
	'

	# Warm-up NuGet cache online in temporary directory
	docker run --rm --restart=no \
		-u "${host_uid}:${host_gid}" \
		-e HOME=/tmp \
		-e DOTNET_CLI_HOME=/tmp \
		-e NUGET_PACKAGES=/nuget/packages \
		-v "${work_dir}:/workspace" \
		-v "${nuget_dir}:/nuget/packages" \
		-w /workspace \
		"$test_tag" \
		dotnet restore QaSmoke.sln "-p:QaTargetFramework=${tfm}"

	# Air-gapped read-only execution with read-only NuGet cache
	docker run --rm --restart=no \
		--network none \
		--read-only \
		--tmpfs /tmp:rw,exec,nosuid,nodev \
		-u "${host_uid}:${host_gid}" \
		-e HOME=/tmp \
		-e DOTNET_CLI_HOME=/tmp \
		-e NUGET_PACKAGES=/nuget/packages \
		-e QaTargetFramework="${tfm}" \
		-v "${work_dir}:/workspace" \
		-v "${nuget_dir}:/nuget/packages:ro" \
		-w /workspace \
		"$test_tag" \
		bash -euo pipefail -c '
			dotnet format QaSmoke.sln --verify-no-changes --no-restore
			dotnet build QaSmoke.sln --no-restore -warnaserror "-p:QaTargetFramework=${QaTargetFramework}"
			dotnet test QaSmoke.sln --no-restore --no-build \
				"-p:QaTargetFramework=${QaTargetFramework}" \
				--collect:"XPlat Code Coverage" \
				--results-directory /tmp/testresults \
				-- DataCollectionRunSettings.DataCollectors.DataCollector.Configuration.Format=cobertura
			cov_xml="$(find /tmp/testresults -name "coverage.cobertura.xml" | head -n 1)"
			[[ -n "$cov_xml" && -s "$cov_xml" ]]
			dotnet stryker -f stryker-config.json -O /tmp/stryker-out
			dotnet CycloneDX QaSmoke.sln -F Json -u /nuget/packages -o /tmp/sbom -fn bom.json --disable-package-restore
			[[ -s /tmp/sbom/bom.json ]]
			grep -q "CycloneDX" /tmp/sbom/bom.json
		'

	rm -rf "$ACTIVE_TMP_DIR"
	ACTIVE_TMP_DIR=""

	printf '\033[1;33m==> Auditando %s con Trivy (HIGH/CRITICAL = 0)...\033[0m\n' "$test_tag"
	docker run --rm --restart=no \
		-v /var/run/docker.sock:/var/run/docker.sock:ro \
		-v qa11x_trivy_cache:/root/.cache/trivy \
		"$TRIVY_IMAGE" image \
		--db-repository "${TRIVY_DB_REPOS}" \
		--java-db-repository "${TRIVY_JAVA_DB_REPOS}" \
		--severity HIGH,CRITICAL \
		--ignore-unfixed \
		--exit-code 1 \
		"$test_tag"
}

construir_imagen() {
	local dockerfile="$1"
	shift
	local primary_tag="$1"
	local test_tag="${IMAGE_NAME}:validate-${primary_tag}"
	local tags=()
	local tag

	if [[ ! -f "$dockerfile" ]]; then
		printf '\033[0;31mERROR: No se encontró %s en %s.\033[0m\n' "$dockerfile" "$SCRIPT_DIR" >&2
		exit 1
	fi

	for tag in "$@"; do
		tags+=(-t "${IMAGE_NAME}:${tag}")
	done

	ACTIVE_TEST_TAG="$test_tag"
	printf '\033[1;34m==> [1/3] Compilando %s en local (%s) para validación...\033[0m\n' "$dockerfile" "$HOST_PLATFORM"
	if [[ "$LOCAL_ONLY" -eq 1 ]]; then
		DOCKER_BUILDKIT=1 docker build \
			--pull \
			--build-arg "BUILD_DATE=${CURRENT_DATE}" \
			-t "$test_tag" \
			-f "$dockerfile" \
			.
	else
		docker buildx build \
			--builder="$BUILDER_NAME" \
			--platform="$HOST_PLATFORM" \
			--pull \
			--build-arg "BUILD_DATE=${CURRENT_DATE}" \
			--load \
			-t "$test_tag" \
			-f "$dockerfile" \
			.
	fi

	printf '\033[1;34m==> [2/3] Ejecutando pruebas smoke y Trivy sobre %s...\033[0m\n' "$test_tag"
	validar_imagen "$test_tag" "$primary_tag"

	if [[ "$LOCAL_ONLY" -eq 1 ]]; then
		for tag in "$@"; do
			docker tag "$test_tag" "${IMAGE_NAME}:${tag}"
		done
		docker image rm -f "$test_tag" >/dev/null 2>&1 || true
		ACTIVE_TEST_TAG=""
		printf '\033[1;32m==> [3/3] Modo --local completado sin push. Tags locales: %s\033[0m\n' "$*"
		return 0
	fi

	docker image rm -f "$test_tag" >/dev/null 2>&1 || true
	ACTIVE_TEST_TAG=""

	printf '\033[1;34m==> [3/3] Publicando %s multi-arch (%s) con tags: %s...\033[0m\n' "$dockerfile" "$PLATFORMS" "$*"
	docker buildx build \
		--builder="$BUILDER_NAME" \
		--platform="$PLATFORMS" \
		--pull \
		--build-arg "BUILD_DATE=${CURRENT_DATE}" \
		--push \
		"${tags[@]}" \
		-f "$dockerfile" \
		.
}

if [[ "$LOCAL_ONLY" -eq 0 ]]; then
	if ! docker buildx ls 2>/dev/null | grep -q 'linux/arm64'; then
		docker run --privileged --rm tonistiigi/binfmt --install all >/dev/null 2>&1 || true
	fi
	docker buildx rm -f "$BUILDER_NAME" >/dev/null 2>&1 || true
	docker buildx create --name "$BUILDER_NAME" --driver docker-container --bootstrap --use
	CREATED_BUILDER=1
fi

construir_imagen Dockerfile-10 10
construir_imagen Dockerfile-11 11 latest

limpiar_recursos_temporales
if [[ "$LOCAL_ONLY" -eq 0 ]]; then
	docker builder prune -af
	docker buildx prune -af
fi

printf '\033[1;32mfinalizado...\033[0m\n'
