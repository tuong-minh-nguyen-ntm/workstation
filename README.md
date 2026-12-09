# Workstation — Native iOS Telemetry & Task Companion

**Related Backend & Control Plane:** [tuong-minh-nguyen-ntm/ai-workroom-zerotrust](https://github.com/tuong-minh-nguyen-ntm/ai-workroom-zerotrust)

Workstation is a native SwiftUI / SwiftData iOS companion app that connects to **AI Workroom** over a private WireGuard/Tailscale network, providing cross-device task/reminder synchronization and live agent status updates.

---

## Problem & Solution

When running local AI agents on a macOS workstation, task updates, reminders, and certificate-renewal prompts often stay trapped on the desktop. **Workstation** solves this by polling the AI Workroom sync endpoint (`/api/v1/workstation/sync`), upserting projects, tasks, and subtasks into local SwiftData storage by deterministic UUIDv5 identifiers, and scheduling local iOS notifications.

---

## Sync Architecture

```mermaid
flowchart LR
  iOS["Workstation iOS App<br/>(SwiftUI + SwiftData)"] -->|"GET /api/v1/workstation/sync<br/>POST /api/v1/workstation/task-update<br/>(Tailscale / WireGuard Private Mesh)"| API["AI Workroom FastAPI (:4173)"]
  API -->|"Deterministic UUIDv5 DTOs<br/>(Projects, Tasks, Subtasks)"| Upsert["WorkstationSyncService<br/>(UUID Upsert + Offline Cache)"]
  Upsert --> DB[("SwiftData Local Store")]
  Upsert --> Notif["NotificationManager<br/>(Local iOS Reminders)"]
```

---

## Key Features

- **Deterministic UUIDv5 Upserts:** Matches incoming `WSSyncProjectDTO` and `WSSyncTaskDTO` records by server-generated UUIDv5 IDs to prevent duplicate tasks across repeated 15-second sync cycles.
- **Offline-First SwiftData Storage:** Persists projects, tasks, and subtasks locally via SwiftData (`WorkstationModels.swift`) so tasks remain accessible when the Mac host is offline.
- **Task Push-Back & Local Notifications:** Sends task status updates back to `/api/v1/workstation/task-update` and schedules local iOS reminders (`NotificationManager.swift`), including 7-day development certificate renewal alerts.
- **Private Network Transport:** Communicates over private Tailscale/WireGuard endpoints without exposing the local agent backend to the public internet. *(Note: Network isolation relies on the Tailscale/WireGuard tunnel; the iOS client itself does not enforce Zero-Trust cryptographic signing.)*

---

## Project Structure

- `Workstation/WorkstationApp.swift` — App entry point and SwiftData container configuration.
- `Workstation/Models/WorkstationModels.swift` — SwiftData models (`WSProject`, `WSTask`, `WSSubtask`).
- `Workstation/Services/WorkstationSyncService.swift` — Polling sync client, UUIDv5 upsert logic, and offline error handling.
- `Workstation/Services/NotificationManager.swift` — Local iOS notification queue management.
- `Workstation/Views/` — SwiftUI views (`OverviewView`, `TasksWorkspaceView`, `ProjectsView`, `RemindersTabView`, `ReportsView`, etc.).
- `WorkstationTests/WorkstationSyncServiceTests.swift` — Unit tests for DTO decoding, deterministic UUID parsing, and unreachable-host state handling.

---

## Requirements & Running

1. Open `Workstation.xcodeproj` in **Xcode 16+** (requires **iOS 17+** SDK).
2. Configure the AI Workroom server URL in the app settings (defaults to a private Tailscale IP on port `4173`).
3. Build and run on an iOS Simulator or physical iPhone.

---

## Current Limitations

- **iOS 17+ Only:** Relies on SwiftData (`@Model`, `ModelContext`), which requires iOS 17.0 or later.
- **Polling-Based Sync & Conflict Handling:** Polls every 15 seconds; server state takes precedence on conflicting task fields during upsert.
- **Initial Repository History:** This public repository was extracted and published from the internal development workspace as a clean snapshot.
- **Visual Assets:** Live Simulator/device screenshots will be added in a subsequent update.

---

## License

Licensed under the [MIT License](LICENSE).
