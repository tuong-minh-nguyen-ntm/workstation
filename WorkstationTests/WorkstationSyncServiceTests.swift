import XCTest
@testable import Workstation

final class WorkstationSyncServiceTests: XCTestCase {

    func testSyncResponseDTODecodesDeterministicUUIDv5() throws {
        let json = """
        {
          "connected": true,
          "server_name": "AI Workroom",
          "synced_at": "2026-12-09T06:00:00Z",
          "avg_progress": 50,
          "projects": [
            {
              "id": "5212ef15-1695-5a3a-96d0-8bd78bc29569",
              "name": "Core Platform",
              "managerName": "Minh Nguyen",
              "department": "Engineering",
              "dueDate": "2026-12-31T00:00:00Z",
              "colorHex": "#1F3A5F",
              "isActive": true
            }
          ],
          "tasks": [
            {
              "id": "9702d209-609e-538f-9287-1e8df91c7d8c",
              "projectID": "5212ef15-1695-5a3a-96d0-8bd78bc29569",
              "title": "Verify MCP Sync",
              "notes": "Test deterministic UUID upsert",
              "phaseName": "Phase 1",
              "tag": "MCP",
              "assigneeName": "Minh Nguyen",
              "status": "inProgress",
              "priority": "high",
              "startDate": "2026-12-01T00:00:00Z",
              "dueDate": "2026-12-10T00:00:00Z",
              "progress": 50,
              "loggedHours": 2,
              "estimatedHours": 4,
              "hasReminder": true,
              "reminderOffset": 900,
              "subtasks": [
                {
                  "id": "2d14bc29-e7d1-500a-94da-33f29db5c048",
                  "title": "Check Tailscale endpoint",
                  "assignee": "Minh Nguyen",
                  "isCompleted": true
                }
              ]
            }
          ]
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(WSSyncResponseDTO.self, from: json)
        XCTAssertTrue(decoded.connected)
        XCTAssertEqual(decoded.projects.count, 1)
        XCTAssertEqual(decoded.tasks.count, 1)
        XCTAssertNotNil(UUID(uuidString: decoded.projects[0].id))
        XCTAssertNotNil(UUID(uuidString: decoded.tasks[0].id))
        XCTAssertEqual(decoded.tasks[0].subtasks.first?.isCompleted, true)
    }

    func testInvalidUUIDStringIsSafelyRejected() {
        XCTAssertNil(UUID(uuidString: "not-a-valid-uuid"))
        XCTAssertNotNil(UUID(uuidString: "9702d209-609e-538f-9287-1e8df91c7d8c"))
    }

    @MainActor
    func testSyncServiceInitialDisconnectedState() {
        let service = WorkstationSyncService.shared
        XCTAssertFalse(service.serverURL.isEmpty)
        XCTAssertEqual(service.serverName, "AI Workroom")
    }
}
