# VitalGuard - Codex Instructions

## Project
VitalGuard_Multimodal_EdgeAI

## Frontend Technology
- HTML5
- CSS3
- Vanilla JavaScript ES Modules
- Canvas API
- WebSocket
- REST API

Do not introduce React, Vue, Angular or Next.js.

## Design
Use installed skills:
- ui-ux-pro-max
- frontend-design

Design style:
Professional Medical Monitoring Command Center (Dark Mode, high contrast, 16:9 single-screen layout, `tabular-nums` for live telemetry metrics).

## Architecture
Frontend: `Web_Dashboard/Frontend/`
Backend: `Web_Dashboard/Backend/`

Communication (2-stage):
MQTT (1883) -> FastAPI + SQLite -> WebSocket/REST -> Browser

## Offline Requirements
- No CDN
- No external Google Fonts
- No cloud dependency
- Store required frontend assets locally

## Safety
- Never display raw camera footage.
- Display COCO-17 skeleton keypoints only.
- Clearly distinguish simulated and live data.
- Do not modify ESP32 or Luckfox firmware.
- Do not modify `Shared/mqtt_protocol.h`.
- Preserve all existing project files unless authorized.