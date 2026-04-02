#!/bin/bash
# Run impute.me locally via Docker
# Prerequisites: docker installed, user in docker group (or use sudo)

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DATA_DIR="/tmp/23andme_impute"

echo "Building impute-me Docker image (this takes 10-20 minutes first time)..."
docker build -t impute-me "$SCRIPT_DIR"

echo ""
echo "Starting impute-me..."
echo "Open http://localhost:3838 in your browser"
echo "Upload your 23andMe file from: $DATA_DIR"
echo "Press Ctrl+C to stop"
echo ""

# First: test if R initialises correctly
echo "Testing R initialization..."
docker run --rm impute-me bash -c \
  'R -e "source(\"/imputeme/code/impute-me/functions.R\")" 2>&1 | tail -30; echo "---"; ls /imputeme/code/impute-me/*.R 2>/dev/null | head -10'

echo ""
echo "Stopping any previous impute-me container..."
docker stop impute-me-run 2>/dev/null || true
docker rm impute-me-run 2>/dev/null || true

echo "Starting impute-me with Shiny logging..."
docker run --rm --name impute-me-run -p 3838:3838 \
  -v "$DATA_DIR":/data \
  -e SHINY_LOG_STDERR=1 \
  impute-me
