# Planning Poker Server

This is the Dart WebSocket backend for the Planning Poker app.

## Local Run

```bash
dart pub get
dart run bin/server.dart
```

## Runtime Configuration

The server reads these environment variables:

- `PORT`: HTTP/WebSocket port. Default is `8080`.
- `SESSION_RETENTION_HOURS`: Session cleanup window in hours. Default is `24`.
- `PERSISTENCE_FILE`: Optional path to a JSON file used to persist sessions.

## Health Check

The server exposes a health endpoint:

- `GET /health` returns `ok`

## Render Deployment Notes

- Container build is defined in `server/Dockerfile`.
- Root WebSocket endpoint is the service root path.
- Use an HTTPS Render URL from clients and connect with `wss://...`.
- A Render blueprint file is available at `render.yaml` in the project root.
