#!/bin/sh
set -ex

# Check if a binary path is provided
if [ -z "$1" ] || [ "$1" = "--help" ]; then
  echo "Usage: docker run --rm -v \`pwd\`:/work <image_name> <binary_path_inside_container>"
  echo "  Example host binary: -v $(pwd):/work <image> /work/my_program"
  echo "  Example rootfs binary: -v <rootfs>:/rootfs <image> /rootfs/usr/bin/app"
  exit 1
fi

BIN_PATH="$1"
BINARY_NAME=$(basename "$BIN_PATH")
DEFAULT_PROJECT_DIR="/tmp/ghidra_project"
PROJECT_DIR="${PROJECT_DIR:-$DEFAULT_PROJECT_DIR}"
PROJECT_NAME="${PROJECT_NAME:-$BINARY_NAME-project}"
PERSIST_PROJECT="${PERSIST_PROJECT:-0}"
GHIDRA_HOME="/opt/ghidra"
SCRIPT_PATH="/scripts"

# Settings from host wrapper
OUT_DIR="${OUT_DIR:-/work}"
ANALYSIS="${ANALYSIS:-decompile}"
SCRIPT_NAME="${SCRIPT_NAME:-decompile.py}"

# Ensure the project directory is clean (when not persistent) and exists
if [ "$PERSIST_PROJECT" = "0" ]; then
  rm -rf "$PROJECT_DIR"
fi
mkdir -p "$PROJECT_DIR"

# Common flags depending on persistence
DELETE_FLAG=""
OVERWRITE_FLAG=""
if [ "$PERSIST_PROJECT" = "0" ]; then
  DELETE_FLAG="-deleteProject"
else
  OVERWRITE_FLAG="-overwrite"
fi

echo ">> Starting Ghidra Headless analysis for: $BIN_PATH" >&2

OUTPUT_FILE="$OUT_DIR/$BINARY_NAME.$ANALYSIS"
"$GHIDRA_HOME/support/analyzeHeadless" \
  "$PROJECT_DIR" "$PROJECT_NAME" \
  -import "$BIN_PATH" \
  -analysisTimeoutPerFile 300 \
  -scriptPath "$SCRIPT_PATH" \
  -postScript "$SCRIPT_NAME" "$OUTPUT_FILE" \
  $OVERWRITE_FLAG \
  $DELETE_FLAG

chmod 0666 "$OUTPUT_FILE"