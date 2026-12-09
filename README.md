# Workstation — Native iOS Telemetry & Task Companion

A native SwiftUI / SwiftData iOS companion app designed to connect directly with **AI Workroom** over a private WireGuard/Tailscale mesh network, providing cross-device task/reminder synchronization and live agent telemetry.

## Key Features
- **AI Workroom Integration:** Syncs projects, tasks, subtasks, and reminders with the AI Workroom backend using deterministic UUIDv5 identifiers and periodic background polling.
- **Native SwiftUI & SwiftData:** Built with Swift 6 / SwiftUI and local SwiftData persistence (`WorkstationModels.swift`) for offline-first task and reminder access.
- **Local Notifications & Lifecycle Reminders:** Automatically schedules local iOS notifications (`NotificationManager.swift`) for upcoming tasks and 7-day development certificate renewal reminders.
- **Zero-Trust / Tailscale Ready:** Designed to communicate over private Tailscale/WireGuard endpoints rather than exposing local agent services to the public internet.

## Project Structure
- `Workstation/WorkstationApp.swift` — App entry point and SwiftData container setup.
- `Workstation/Models/WorkstationModels.swift` — Core data models (`WSProject`, `WSTask`, `WSSubtask`).
- `Workstation/Services/WorkstationSyncService.swift` — Sync client for AI Workroom endpoints.
- `Workstation/Services/NotificationManager.swift` — Local iOS notification scheduling.
- `Workstation/Views/` — SwiftUI views (`OverviewView`, `TasksWorkspaceView`, `ProjectsView`, `RemindersTabView`, `ReportsView`, etc.).

## Requirements & Running
1. Open `Workstation.xcodeproj` in **Xcode 16+** (iOS 17+ / 18+ SDK).
2. Update the AI Workroom server URL in app settings (default points to a private Tailscale address).
3. Build and run on an iOS Simulator or physical iPhone.

## Related Repository
- **AI Workroom (Backend & Zero-Trust Control Plane):** https://github.com/tuong-minh-nguyen-ntm/ai-workroom-zerotrust
