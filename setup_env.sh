#!/usr/bin/env bash

# ==============================
# gem5docker.sh (SOURCE THIS)
# ==============================

IMAGE="gem5-env"
CONTAINER_WORKDIR="/GEM5"
CPUS=20
MEMORY=12g
CACHE_FILE=".gem5docker_cache"
CCACHE_DIR_HOST=".ccache-gem5"

# ------------------------------
# Colors
# ------------------------------
RED="\033[1;31m"
YELLOW="\033[1;33m"
GREEN="\033[1;32m"
NC="\033[0m"

# ------------------------------
# Compute Dockerfile hash
# ------------------------------
_gem5docker_hash() {
    [[ -f Dockerfile ]] && sha256sum Dockerfile | awk '{print $1}'
}

# ------------------------------
# Read cached hash
# ------------------------------
_gem5docker_read_cache() {
    if [[ -f "${CACHE_FILE}" ]]; then
        grep DOCKERFILE_HASH "${CACHE_FILE}" | cut -d '=' -f2
    fi
}

# ------------------------------
# Write cache
# ------------------------------
_gem5docker_write_cache() {
    local hash="$1"
    echo "DOCKERFILE_HASH=${hash}" > "${CACHE_FILE}"
}

# ------------------------------
# Build image
# ------------------------------
_gem5docker_build() {
    echo -e "${GREEN}Building Docker image '${IMAGE}'...${NC}"
    docker build -t "${IMAGE}" .

    local hash=$(_gem5docker_hash)
    _gem5docker_write_cache "${hash}"
}

# ------------------------------
# Check if rebuild needed
# ------------------------------
_gem5docker_check_hash() {
    [[ ! -f Dockerfile ]] && return

    local current_hash=$(_gem5docker_hash)
    local cached_hash=$(_gem5docker_read_cache)

    if [[ -z "${cached_hash}" ]]; then
        echo -e "${YELLOW}⚠ No cache found. Consider building:${NC}"
        echo "  gem5docker --build"
        return
    fi

    if [[ "${current_hash}" != "${cached_hash}" ]]; then
        echo -e "${YELLOW}⚠ Dockerfile has changed since last build.${NC}"
        echo -e "${YELLOW}  Run: gem5docker --build${NC}"
    fi
}

# ------------------------------
# Run command inside container
# ------------------------------
_gem5docker_exec() {
    local cmd="$1"

    if ! docker image inspect "${IMAGE}" &>/dev/null; then
        echo -e "${RED}Image '${IMAGE}' not found. Run:${NC}"
        echo "  gem5docker --build"
        return 1
    fi

    _gem5docker_check_hash

    mkdir -p "${CCACHE_DIR_HOST}"

    docker run --rm \
        -u "$(id -u):$(id -g)" \
        --cpus $CPUS \
        --memory $MEMORY \
        --device /dev/fuse \
        --cap-add SYS_ADMIN \
        --security-opt apparmor:unconfined \
        --volume "$(pwd):${CONTAINER_WORKDIR}" \
        --volume "$(pwd)/${CCACHE_DIR_HOST}:/ccache" \
        --volume /var/run/docker.sock:/var/run/docker.sock \
        --workdir "${CONTAINER_WORKDIR}" \
        -e FSMESI_ROOT="${CONTAINER_WORKDIR}" \
        -e CCACHE_DIR="/ccache" \
        -e CCACHE_BASEDIR="${CONTAINER_WORKDIR}" \
        -e CCACHE_COMPRESS="1" \
        -e CCACHE_MAXSIZE="20G" \
        "${IMAGE}" \
        bash -c "$cmd"
}

# ------------------------------
# CLI
# ------------------------------
gem5docker() {
    case "$1" in
        --build)
            _gem5docker_build
            ;;
        --exec)
            shift
            _gem5docker_exec "$*"
            ;;
        *)
            echo "Usage:"
            echo "  gem5docker --build"
            echo "  gem5docker --exec \"command\""
            ;;
    esac
}

export FSMESI_ROOT=$(dirname -- "$(readlink -f "${BASH_SOURCE}")")
