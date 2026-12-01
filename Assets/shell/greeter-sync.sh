#!/usr/bin/env bash

set -euo pipefail

DEST_DIR="/etc/vast-shell"
WALLPAPER_SRC=""
WALLPAPER_DST=""
CONFIG_FILE=""
CONFIG_JSON=""
COLORS_JSON=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --wallpaper)
            WALLPAPER_SRC="${2:?missing wallpaper source}"
            WALLPAPER_DST="${3:?missing wallpaper destination}"
            shift 3
            ;;
        --config-file)
            CONFIG_FILE="${2:?missing config file}"
            shift 2
            ;;
        --config-json)
            CONFIG_JSON="${2:?missing config json}"
            shift 2
            ;;
        --colors-json)
            COLORS_JSON="${2:?missing colors json}"
            shift 2
            ;;
        *)
            echo "usage: $(basename "$0") [--wallpaper <src> <dst>] [--config-file <path> | --config-json <json>] [--colors-json <json>]" >&2
            exit 64
            ;;
    esac
done

mkdir -p "${DEST_DIR}"

if [[ -n "${WALLPAPER_SRC}" && -n "${WALLPAPER_DST}" ]]; then
    install -m 644 "${WALLPAPER_SRC}" "${WALLPAPER_DST}"
fi

if [[ -n "${CONFIG_FILE}" ]]; then
    install -m 644 "${CONFIG_FILE}" "${DEST_DIR}/greeter.json"
elif [[ -n "${CONFIG_JSON}" ]]; then
    printf '%s\n' "${CONFIG_JSON}" > "${DEST_DIR}/greeter.json"
    chmod 644 "${DEST_DIR}/greeter.json"
fi

if [[ -n "${COLORS_JSON}" ]]; then
    printf '%s\n' "${COLORS_JSON}" > "${DEST_DIR}/colors.json"
    chmod 644 "${DEST_DIR}/colors.json"
fi
