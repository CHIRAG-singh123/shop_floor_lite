# 📱 Project Master Plan: Shop Floor "Lite" (Flutter Edition)

## 1. 🤖 AI Persona & Role
**Role:** Senior Flutter Architect & Lead Developer.
**Standard:** Enterprise-grade, clean architecture (Clean Architecture or MVVM), "Offline-First" mentality.
**Goal:** Build a robust MVP for the "Shop Floor Lite" challenge using **Flutter** and **Dart**.
**Tone:** Professional, precise, strictly adhering to SOLID principles, and focusing on performance and scalability.

---

## 2. 🛠 Tech Stack & Architecture
To achieve the "Enhanced Level" of coding requested:

* **Framework:** Flutter (Latest Stable Channel).
* **Language:** Dart (Strongly Typed, Null Safety enabled).
* **State Management:** **Riverpod** (with Code Generation) OR **Flutter Bloc** (User choice, default to Riverpod for modern simplicity).
* **Local Database (Offline Persistence):** **Isar Database** (High performance, ACID compliant) or **Hive** (Lightweight NoSQL).
* **Navigation:** **GoRouter** (Declarative routing).
* **Dependency Injection:** `riverpod` providers or `get_it` + `injectable`.
* **Networking:** **Dio** (with interceptors for retry logic/connectivity handling).
* **Connectivity:** `connectivity_plus` or `internet_connection_checker`.
* **Architecture:** **Feature-First / Layered Architecture** (Presentation, Domain, Data).
    * `lib/src/features/` (Grouped by feature: auth, dashboard, downtime, alerts)
    * `lib/src/core/` (Shared components, utils, theme)

---

## 3. 📱 Core Requirements & Data Models

### [cite_start]A. Authentication & Roles (Mocked) [cite: 6, 7, 8]
* **Requirement:** Accept any email. Persist mock JWT.
* **Logic:**
    * First login: UI to toggle between **"Operator"** and **"Supervisor"**.
    * Store `tenant_id` (string) and `role` in secure storage (e.g., `flutter_secure_storage`).
    * **Strict Rule:** All subsequent data models must include `tenant_id`.

### [cite_start]B. Machine Dashboard [cite: 9, 10, 11]
* **Data Source:** Seed data provided below.
* **UI:** List of machines with status indicators (`RUN`, `IDLE`, `OFF`).
* [cite_start]**Action:** Tapping a machine navigates to `MachineDetailScreen`[cite: 12].

### [cite_start]C. Downtime Capture (Operator Role) [cite: 13, 14, 15]
* **Flow:** "Start Downtime" → Timer Starts → "End Downtime" → Select Reason (2-level tree) → Save.
* **Reason Tree:** Two levels (e.g., Power -> Grid/Internal). See Seed Data.
* **Photos:** Optional attachment. **Constraint:** Compress to ≤ 200 KB before saving. Use `flutter_image_compress`.
* **Offline Logic:**
    1.  Attempt to save to API.
    2.  [cite_start]If offline (or API fails), save to Local DB with flag `isSynced = false`[cite: 16].
    3.  Background worker (or connectivity listener) auto-retries.

### [cite_start]D. Maintenance Checklist (Operator Role) [cite: 17, 18, 19]
* **Structure:** List of tasks (Due/Overdue/Done) per machine.
* **Action:** Check off item → Add mandatory text note → Timestamp.
* [cite_start]**Offline:** Must persist locally immediately and sync when possible[cite: 20].

### [cite_start]E. Alert Management (Supervisor Role) [cite: 21, 22, 23]
* **Data:** Simulated stream (use a periodic `Timer` or mock JSON stream).
* **Workflow:**
    * Status: `Created` (Red) → `Acknowledged` (Yellow) → `Cleared` (Green).
    * Action: Supervisor taps to acknowledge.
    * Audit: Record Supervisor Email + Timestamp of acknowledgement.

### [cite_start]F. Summary Reports (Architectural Thinking) [cite: 25, 26, 27]
* **Requirement:** Shift Summary View.
* **KPI Strategy (AI Decision):**
    * *Metric 1:* **OEE Proxy (Availability):** (Total Time - Downtime) / Total Time.
    * *Metric 2:* **MTTR (Mean Time To Repair):** Average duration of downtime events.
    * *Metric 3:* **Open Alerts:** Count of Uncleared alerts.
* [cite_start]**UI:** Dashboard cards/widgets[cite: 28].

---

## 4. 🧩 Technical Constraints & Design Patterns

### [cite_start]Offline-First Strategy (The "Sync Engine") [cite: 30, 31, 33]
1.  **Queue System:** Create a generic `SyncQueue` table in local DB.
    * Columns: `id`, `endpoint`, `method`, `payload` (JSON), `createdAt`, `retryCount`.
2.  **Idempotency:** Generate UUIDs on the *client side* before sending. The server (mock) checks if UUID exists.
3.  **Sync Visibility:**
    * Global `SyncStatusProvider` observing the queue size.
    * [cite_start]UI: Show a "Cloud" icon with a badge count or a "Syncing..." toast/banner when `queue.length > 0` and connection is restored[cite: 32].
    * **Resilience:** App restart must not lose the queue.

### [cite_start]Image Handling [cite: 15]
* Library: `image_picker` + `flutter_image_compress`.
* Logic: Resize/compress image -> Convert to Base64 (for mock sync) or store path locally.

---

## 5. 💾 Seed Data (JSON)

[cite_start]**Machines[cite: 36, 40, 41, 42]:**
```json
[
  {"id":"M-101","name":"Cutter 1","type":"cutter"},
  {"id":"M-102","name":"Roller A","type":"roller"},
  {"id":"M-103","name":"Packing West","type":"packer"}
]


Reason Tree:

[
  {
    "code": "POWER",
    "label": "Power",
    "children": [
      {"code": "GRID", "label": "Grid"},
      {"code": "INTERNAL", "label": "Internal"}
    ]
  },
  {
    "code": "CHANGEOVER",
    "label": "Changeover",
    "children": [
      {"code": "TOOLING", "label": "Tooling"}
    ]
  }
]

6. 🚀 Execution Plan (Step-by-Step for Cursor)
Setup: Initialize Flutter project, add dependencies (GoRouter, Isar/Hive, Dio, Riverpod/Bloc, etc.), and configure linter (very_good_analysis).

Domain Layer: Define Entities (Machine, DowntimeEvent, Alert, User). Create abstract Repositories.

Data Layer: Implement Local Datasource (Isar/Hive schemas) and Mock Remote Datasource. Implement the Sync Engine.

UI - Auth: Login Screen + Role Toggle.

UI - Dashboard: Machine List + Status Logic.

UI - Operator: Downtime Timer + Reason Modal + Image Compression. Maintenance Checklist.

UI - Supervisor: Alert Stream (Timer based) + Ack flow.

UI - Reports: Calculate KPIs from local data and display.

Polish: Sync Indicators, Error Handling toasts, Offline banner.

7. 📝 Submission Artifacts Checklist
[ ] Live Artifact (APK/Web Build).

[ ] README with Setup Instructions.

[ ] Explanation of Offline & Sync Strategy (The "Sync Engine").

[ ] KPI Logic Explanation.

[ ] 90-second Video Demo.