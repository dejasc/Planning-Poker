#!/usr/bin/env bash
# Start the Planning Poker server in the background, then run the Flutter app.
# Usage:
#   ./start.sh                      # default flutter run (picks available device)
#   ./start.sh -d chrome            # run on Chrome
#   ./start.sh -d iphone            # run on iOS simulator

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Starting Planning Poker server..."
dart run "$SCRIPT_DIR/server/bin/server.dart" &
SERVER_PID=$!

# Give the server a moment to bind its port.
sleep 1

echo "Server running (PID $SERVER_PID). Starting Flutter app..."
flutter run "$@"

echo "Stopping server (PID $SERVER_PID)..."
kill "$SERVER_PID" 2>/dev/null || true
