# Post-Booking Clickable Prototype — Development Plan

**Prepared:** 27 November 2026  
**Scope:** Frontend-only clickable prototype; preserve the existing pre-booking experience.

## 1. Project context and evidence

The current React/Vite application has a working Dashboard and Pre-Booking flow. It uses seeded client and booking records, a single in-memory `useBookingStore`, and local view state in `Workspace`; edits are lost on reload. The Sidebar shows Post-Booking, Accounts, Documents, HR and Administration, but only Post-Booking has a “built next” placeholder. No backend implementation or live API was verified. The frontend README also describes the other departments as message-only.

The post-booking entry point is an **Export** pre-booking. The database creates a `PostBookings` row in `PendingReview` and an intake-review task when an Export is created. The existing frontend similarly gives new Exports a case reference and `PendingReview` stage; its detail view also has a handover action for an older `NotHandedOver` record. Keep the existing experience intact and connect its Export case to the new Post-Booking queue rather than rebuilding Pre-Booking.

### Evidence hierarchy

1. **Implemented data behavior:** SQL in [`database/01_create_database_and_tables.sql`](../database/01_create_database_and_tables.sql), [`database/02_views.sql`](../database/02_views.sql), and [`database/03_procedures_and_triggers.sql`](../database/03_procedures_and_triggers.sql) is the authoritative description of the current schema, constraints, views and stored procedures.
2. **Screen intent:** [`URS-files/Dashboard_Wireframe.pdf`](<../URS-files/Dashboard_Wireframe.pdf>) provides a post-booking dashboard layout and explicitly fictional example data. [`URS-files/Sandypaws_CRM_Complete_18_Screen_Interactive_Concept%20(2).html`](<../URS-files/Sandypaws_CRM_Complete_18_Screen_Interactive_Concept%20(2).html>) is a front-end-only concept, not a production specification. [`URS-files/SandyPaws CRM – Clickable Prototype (Login, Dashboard, Pre-Booking).html`](<../URS-files/SandyPaws CRM %E2%80%93 Clickable Prototype (Login, Dashboard, Pre-Booking).html>) is an additional pre-booking visual reference; the running frontend remains the implementation source of truth.
3. **Proposed scope and operational examples:** [`references/SandyPaw_Deliverables.xlsx`](../references/SandyPaw_Deliverables.xlsx) proposes API operations and a 15-working-day Post-Booking estimate; it does not prove those APIs exist. The [`URS-files/SandyPaw_Deliverables.xlsx`](../URS-files/SandyPaw_Deliverables.xlsx) copy is byte-identical. [`references/Flight%20Sheet%20-%20Sandy%20Paws.xlsx`](<../references/Flight Sheet - Sandy Paws.xlsx>) contains historical schedules and country, airline, charge and document-reference sheets; the [`URS-files/Flight%20Sheet%20-%20Sandy%20Paws.xlsx`](<../URS-files/Flight Sheet - Sandy Paws.xlsx>) copy is byte-identical. Treat those entries as reference examples, not current legal or pricing rules.
4. **Interpretation:** [`URS-files/Meeting%2010th%20November%20Snadypaws%20Charts.docx`](<../URS-files/Meeting 10th November Snadypaws Charts.docx>) summarizes the charts and includes recommendations of its own. Mark those recommendations as proposals until the client confirms them. The five-page visual chart is present as [`references/Sandypaws%20Charts.pdf`](<../references/Sandypaws Charts.pdf>) and [`URS-files/Sandypaws%20Charts.pdf`](<../URS-files/Sandypaws Charts.pdf>); the copies are byte-identical.
5. **Current frontend patterns:** [`frontend/src/Workspace.jsx`](../frontend/src/Workspace.jsx), [`frontend/src/components/layout/Sidebar.jsx`](../frontend/src/components/layout/Sidebar.jsx), [`frontend/src/hooks/useBookingStore.js`](../frontend/src/hooks/useBookingStore.js), and the existing dashboard and pre-booking feature folders define the shell, state and interaction patterns to extend.

## 2. Scope boundary

### Include in the Post-Booking prototype

- Post-Booking dashboard and filtered case queue.
- Case overview and intake-review decision.
- Payment request/summary display and the Accounts-confirmation gate to Operations Active.
- Case tasks, team queues and staff assignment.
- Journey, flight legs/status history, route checks and AWB/ticket references.
- MOCCAE visits and per-pet approvals.
- Flight-day confirmation, airport assistance/taxi, cargo check-in and airport transfers.
- Land-transport schedule.
- Destination agent/receiver and pickup confirmation.
- Prototype document/approval checklist, notes/activity, calendar and case-outcome interactions.

Treat these as connected areas of the case experience. A clickable view, dialog or panel is sufficient where a separate department-wide module would exceed this task.

### Keep out of scope unless the client expands it

- Reworking Login, Pre-Booking, or the existing Dashboard’s pre-booking behavior.
- Building complete Accounts, Documents, HR or Administration departments.
- Backend/API implementation, database changes, durable storage or authentication/authorization.
- Real payment collection, file upload/storage, email/SMS/push delivery, flight-tracking integrations or staff-availability services.
- Treating the historical spreadsheet’s charges, airline rules or country requirements as verified current business rules.

All prototype interactions should use synthetic data and local state, with visible demo/prototype cues. Do not copy client, pet, agent or contact details from the historical flight workbook into fixtures.

## 3. Required screens and interactions

The screens below can be implemented as Post-Booking views/tabs within the existing shell; they do not all need separate top-level navigation entries.

### 3.1 Post-Booking dashboard

**Content:** Four summary tiles matching the wireframe—Pending Intake Review, Awaiting Down Payment, Active Exports, and Departures in the Next 7 Days. Add a Needs Attention queue, Today and Upcoming events, and Month Planned / Date TBD list. Show route, case reference, pets, owner/team and local event time where relevant.

**Actions:** Tiles open a queue filtered to that state; attention items open the relevant case section; “View queue” opens the full queue; schedule rows open the case/event. Provide date-range or “All Operations” filtering only if it can be made functional with the local fixtures.

**Behavior:** Use the wireframe’s sample labels and structure, not its fixed date/counts. The PDF’s sample records are fictional. Display time-zone context; the wireframe says event times are shown in their local zones.

### 3.2 Case queue

**Content:** Search by case reference/client; filter by workflow status, route/travel mode, assigned team/owner and upcoming travel; list case reference, client, pet count, route, departure/planned month, current workflow state, next open task and owner.

**Actions:** Select a row to open the case. Dashboard cards and attention actions should lead here with filters already applied. Provide a clear empty state and a reset-filters action.

**Behavior:** Show only records with a Post-Booking case. Do not make import pre-bookings appear as post-booking cases unless the client confirms that import cases belong in this lifecycle.

### 3.3 Case overview/workspace

**Content:** Persistent case header with reference, client, movement/travel mode, route, pets, workflow status and next action. Use tabs or anchored sections for Overview, Journey, Tasks, Documents/Approvals, Payments and Activity. Keep status distinct from task, document, approval and flight statuses.

**Actions:** Open each relevant detail view, assign/complete tasks, update the prototype-only checklist, add a note, and launch the intake, payment or case-outcome action where allowed.

**Behavior:** All sections must refer to the same case and update the queue/dashboard fixtures immediately. Keep case selection and navigation consistent with the existing selected-booking/detail pattern.

### 3.4 Intake review

**Content:** Read-only pre-booking summary, client and pet list, movement/travel mode, route/preferences and missing-information indicators. Show the intake-review task and reviewer.

**Actions:** Approve intake; optionally record a demo note. “Return for clarification” may be shown only as a clearly provisional prototype action until the client confirms its behavior and state.

**Behavior:** Approval moves `PendingReview` to `AwaitingDownPayment`, completes the intake task and creates/opens the Accounts payment-confirmation work item, matching `usp_ApproveIntake`. Do not skip the payment stage.

### 3.5 Payment request and activation panel

**Content:** Proposed payment fields from the deliverables workbook: payment type, amount, currency, payer, due date and description. Show summary totals, received/outstanding amounts and initial-versus-subsequent requests only as simulated values. Clearly identify the Accounts owner.

**Actions:** Create or edit a demo request; simulate Accounts receipt confirmation; return to the case.

**Behavior:** `OperationsActive` is reachable only after the Accounts confirmation step, matching `usp_ConfirmDownPayment`. The current SQL schema stores confirmation user/time on `PostBookings`, not a payment ledger. Show a “demo only—not a real payment” cue and do not imply that a real balance was calculated or collected.

### 3.6 Task and assignment view

**Content:** Case task list and optional team queue with task type, team, assigned staff member, status and assigned/start/completion times. Use database task states: `Queued`, `Assigned`, `InProgress`, `Completed`, `Reassigned`.

**Actions:** Assign/reassign an eligible task, start it, complete it, and navigate to the linked visit/transfer. Keep a previous assignment visible in demo history if reassignment is shown.

**Behavior:** A queued task has no assignee; assigned/in-progress/completed tasks require one. Completion time cannot precede start time. The schema has no task comments, due date, priority or full assignment history; any such fields from the proposed API must be visibly simulated.

### 3.7 Journey and flight monitoring

**Content:** Journey route, destination country/city/time zone, planned month/year, travel mode, passenger ticket/AWB/cargo type/vehicle type; flight-leg list with carrier, flight number, origin/destination airports, scheduled departure/arrival and latest status/event time.

**Actions:** Add/edit a demo leg, append a manual status event, inspect route continuity, and navigate to MOCCAE or flight-day tasks.

**Behavior:** Support multiple legs and connecting-leg continuity. Use the actual journey/leg fields and `FlightLegStatusEvents`; do not present updates as live tracking. Status values are not a closed database enum. The wireframe’s “Arrival time changed” issue has no previous-schedule field; the implemented attention view derives “Flight delayed” from the latest `Delayed` event. Use that wording unless the reschedule workflow is confirmed.

### 3.8 MOCCAE visit and per-pet approval

**Content:** Visit arrangement (`SandyPawsTaxi` or `ClientOfficeVisit`), scheduled time, client confirmation (`Pending`, `Confirmed`, `Declined`), pickup/return or office arrival/exit details, linked task/PRO, and a per-pet inspection/approval list (`Pending`, `Approved`, `NotApproved`).

**Actions:** Confirm/decline the client appointment, assign the field task, update visit times and record each pet’s decision/notes.

**Behavior:** Keep taxi pickup/return timestamps distinct from client office arrival/exit; enforce correct ordering and per-pet outcomes. Do not treat one pet’s approval as approval for the entire multi-pet case.

### 3.9 Flight-day check-in and airport transfers

**Content:** Client confirmation and timestamp; airport assistance and taxi answers with unanswered/No/Yes states; cargo check-in choice; transfer type, task/PRO, pickup time/address, drop-off airport/terminal, passenger/luggage counts and pet/crate links.

**Actions:** Record confirmation, choose the cargo check-in option, assign a transfer task, and open the affected pet or journey.

**Behavior:** Preserve `NULL` as unanswered, rather than displaying it as “No.” Keep cargo pickup separate from passenger taxi. Count zero is valid for luggage. Validate that linked pets belong to the same journey/case.

### 3.10 Land-transport details

**Content:** Vehicle type, departure/arrival locations and scheduled times.

**Actions:** Edit the demo schedule, inspect the case and return to the shared calendar.

**Behavior:** Show this branch for `LandTransport`; do not require flight legs/AWB for road journeys. The SQL has schedule details but no generalized transport milestone history.

### 3.11 Destination agent and receiver

**Content:** Receiver choice (`ClientPickup` or `AgentPickup`), client/agent contact, agent-pickup and departure-contact status, response timestamps and availability notes.

**Actions:** Select client or agent pickup, choose a seeded demo agent, record confirmation/unavailability and navigate to the arrival event.

**Behavior:** An agent assignment requires a reachable contact method (phone or email); the database trigger enforces this. The schema supports a destination agent linked to a journey receiver, but not separate export-agent/import-agent roles or a full agent-management directory.

### 3.12 Documents and approvals

**Content:** A per-case checklist grouped by movement, country, travel mode and pet; conditional items for health/travel documents, import permit, “OK to Forward,” blood tests and airport notification where appropriate. Show owner, status and remarks.

**Actions:** Mark a simulated item through the proposed `Requested` → `In preparation` → `Ready for review` → `Shared with agent` → `Confirmed` sequence, open an item’s note, and navigate to the linked pet/journey.

**Behavior:** The charts and workbooks indicate country/mode-dependent requirements, but the schema has no general document checklist/templates/files or generalized permit/approval table. Use a small, clearly labeled demo checklist; do not fabricate an upload or assert regulatory completeness. The proposed document-status sequence in the meeting notes is a recommendation, not an agreed status model.

### 3.13 Operational calendar

**Content:** List/week view of MOCCAE visits, airport transfers, flight departures/arrivals and land schedules, with case, event type, owner and local time.

**Actions:** Filter by date/event/user; open the source record. A create/edit action is limited to the supported visit/transfer/flight/land record types.

**Behavior:** There is no generic appointment table or staff-availability model in the schema. Do not imply availability/conflict checking. Destination holidays exist, but holiday-based scheduling rules need confirmation.

### 3.14 Activity, notes and case outcome

**Content:** Case notes and a chronological demo activity feed for intake, payment gate, task assignment, visit/approval, flight updates and outcome actions.

**Actions:** Add a note; open the source item; demonstrate Review/Successfully Closed/On Hold/Cancelled outcomes only as a separate, prototype-only action pending confirmation.

**Behavior:** The database has no case-note/activity log or final/hold/cancel workflow states. Keep these records in local demo state and visually distinguish them from persisted schema fields. Flight-leg status events are the only relevant operational event history represented in the current schema.

## 4. End-to-end user flows

### Flow A — Export intake to active operations

1. Create an Export through the existing Pre-Booking flow; preserve its current client/pet experience.
2. The case appears in Post-Booking as `PendingReview` with an intake-review task.
3. A reviewer opens the queue item, checks client/pet/route information, and approves intake.
4. The case becomes `AwaitingDownPayment`; the intake task completes and Accounts receives a payment-confirmation task.
5. The prototype shows payment request/summary details. An Accounts confirmation action is simulated and clearly labeled.
6. Only after that action does the case become `OperationsActive`; operational tasks can now be assigned and worked.

### Flow B — Air export to departure and destination pickup

1. From an active case, complete route/flight legs and review route continuity.
2. Assign a MOCCAE visit/PRO, confirm the client, and record approval per pet.
3. Complete flight-day confirmation, assistance/taxi answers, and cargo pickup choice if applicable.
4. Assign required airport transfer tasks and link the correct pets/crate sizes.
5. Review the calendar and attention items; append flight status events as manual demo updates.
6. Record destination agent or client pickup and confirm the receiver handoff.
7. Demonstrate a case outcome only through the explicitly provisional, simulated outcome action.

### Flow C — Land-transport branch

1. Open an active `LandTransport` case and enter departure/arrival locations, vehicle and schedule.
2. Show the journey in the operational calendar and case overview without flight-specific controls.
3. Complete linked tasks and demonstrate the same notes/outcome pattern as the air branch.

### Flow D — Resolve an attention item

1. Select an attention item from the dashboard (for example unassigned cargo pickup, pending MOCCAE approval, delayed flight, unconfirmed agent pickup, payment pending or new intake).
2. Navigate directly to the correct task/approval/flight/payment/intake section.
3. Perform the demo action and verify the queue, case header and dashboard update consistently.

## 5. Data mapping and constraints

| Workflow/UI | Implemented data source | Relevant fields/relationships | Prototype limitation |
|---|---|---|---|
| Client, pre-booking and pets | `Clients`, `PreBookings`, `Pets`, vaccination tables | Client ID/contact; direction, travel mode/preferences, pet count; pets belong to a pre-booking | Pet identity is basic; the proposed age, gender, weight, microchip and full vaccination details are not fully represented. |
| Case lifecycle | `PostBookings` → `PreBookings`/`Users` | `WorkflowStatus`, approval user/time, down-payment confirmer/time; one PostBooking per PreBooking; PostBookings are Export-only | Only `PendingReview`, `AwaitingDownPayment`, `OperationsActive` are valid. No hold/cancel/close values. |
| Tasks | `PostBookingTasks` | Case, type, team, assigned user, status and timestamps | No due date, priority, comments or audit/history table. |
| Journey/pets | `ExportJourneys`, `JourneyPets` | Planned month/year, route, country/city/time zone, ticket/AWB/cargo type/vehicle; journey-pet links | Table permits multiple journeys per case; schema documentation describes one overall journey. Confirm intended cardinality. |
| Flights | `FlightLegs`, `FlightLegStatusEvents` | Leg number, carrier/number, route, scheduled times, latest event/source/user | No live provider integration or old schedule snapshot; status string list is open-ended. |
| Receiver/agent | `DestinationAgents`, `JourneyReceivers` | Client/agent pickup choice, agent/client reference, pickup/departure contact statuses, response times/notes | No generalized agent assignment roles; do not assume agent directory CRUD is in the current schema. |
| MOCCAE | `MoccaeVisits`, `MoccaeVisitPets` | Arrangement, confirmation, schedule/addresses, linked task, per-pet inspection/decision/notes | Does not cover every permit/approval type shown in charts. |
| Flight day and transfer | `FlightDayCheckIns`, `AirportTransfers`, `AirportTransferPets` | Confirmation, nullable Yes/No answers, cargo choice, transfer type/task/time/address/airport/counts and pet/crate link | No general shipment/milestone or crate inventory/status entity. |
| Land transport | `LandTransportDetails`, journey vehicle type | Locations and scheduled departure/arrival | No general event/milestone history. |
| Calendar/holidays | Views plus `DestinationHolidays` | Derived local events, destination date/country/region | No generic appointment/availability/conflict model. |
| Dashboard | `vw_PostBookingPipeline`, `vw_DashboardMetrics`, `vw_NeedsAttention`, `vw_TodayAndUpcoming`, `vw_MonthPlannedDateTbd`, `vw_JourneyRouteChecks` | Status counts, six defined attention conditions, operational events, month-without-date and route checks | Use these as verified behavior references; recreate only with local fixtures in this frontend-only phase. |
| Payments, documents, notes, transitions | Deliverables workbook proposals; no equivalent full tables in current SQL | Proposed request, payment, checklist, template, note, activity and transition fields | Simulate locally and label clearly; do not present them as database-backed. |

### Important schema details

- The SQL creates 23 tables. The post-booking schema document lists 15 post-booking entities and the pre-booking schema document lists 8 entities.
- `02_views.sql` defines 11 views. The [database technical documentation](sandypaws_crm_database_technical_documentation.md) inventory says 9; use the SQL definitions as the source of truth and resolve the documentation mismatch before implementation relies on a complete view list.
- SQL procedures implement `usp_CreatePreBooking`, `usp_ApproveIntake`, `usp_ConfirmDownPayment`, `usp_AssignTask`, `usp_AddFlightLegStatus` and dashboard reads. Approval and payment confirmation are separate gates.
- Triggers/constraints enforce export-only post-bookings, travel-mode-specific fields, airport/route format and continuity, pet-to-case consistency, task assignment/time consistency, visit/transfer requirements, and land-only transport detail. Preserve these distinctions in validation and fixtures.
- Dates are stored with offsets for operational events. Keep timezone labels and local-time presentation in demo data; do not silently render all events as the browser’s local time.

## 6. Frontend implementation strategy

1. **Preserve the shell and existing flows.** Reuse `Workspace`, `Sidebar`/`MobileSidebar`, `Header`, `Toast`, `AnimatePresence` and the current responsive layout. Enable only the Post-Booking navigation item for this task; leave other departments’ existing placeholder behavior unchanged.
2. **Keep one source of truth for shared cases.** Extend the existing in-memory `useBookingStore` with focused post-booking state/actions so pre-booking Exports, clients, pets and case references are not duplicated. Keep the state clearly separated by concern and seed only synthetic records.
3. **Add a feature area, not another app shell.** Organize new views under `frontend/src/features/postbooking/` (dashboard, queue, case workspace and focused operational sections). Use the existing `view`/filter/selected-record pattern; avoid adding a router or state library for this prototype.
4. **Reuse the design system.** Follow the existing `PageHeader`, `Button`, `Field`, `Modal`, `PillTabs`, `Chip`, `Toast`, `Reveal` and animated metric patterns. Reuse/adapt the current dashboard’s `StatTiles`, `NeedsAttention`, `Schedule` and `MonthPlanned` layout where suitable. Keep the current ink/cream/brand palette, rounded cards, motion and mobile-sidebar behavior.
5. **Model the verified lifecycle explicitly.** Use only the three SQL workflow statuses in the case header. Store demo-only payments, general documents, notes, activity and outcomes in clearly named local fixture state; do not blend them into the verified SQL-shaped entities.
6. **Make every control meaningful.** Each enabled button should navigate, open a dialog, validate/save demo state, or be disabled with a reason. Show concise toast feedback, keep related panels/counts synchronized, and provide a reset/reload path for the demo.
7. **No frontend/database scope creep.** Do not add a backend client, persistence dependency, SQL changes or unrelated refactors as part of this planning scope.

## 7. Dependencies and recommended development sequence

Scope decisions in Section 10 are a prerequisite to finalizing fixture fields and the case-outcome/document flows. After that, implement in this order:

1. **Shared case fixture and navigation:** Represent Export cases with stable IDs and links to existing pre-bookings; enable Post-Booking navigation; preserve all current Pre-Booking actions.
2. **Queue, case workspace and intake:** These establish case selection, status, direct navigation and the verified entry gate.
3. **Payment simulation and task assignment:** They depend on the lifecycle and task model; enforce that Operations Active follows Accounts confirmation.
4. **Journey branches:** Implement flight legs/status/route checks, then MOCCAE, flight-day confirmation/transfers, receiver/agent and land transport. These depend on shared case/pet/task fixtures.
5. **Documents, notes, outcomes and calendar:** Add only the explicitly simulated features; derive calendar entries from the implemented event fixtures.
6. **Dashboard aggregation and hardening:** Bind cards/attention/schedule/month planning to the same state, then validate full journeys, responsive layout and pre-booking regression.

The Post-Booking workbook estimate is **15 working days (end of Week 5)**. It is a planning reference, not a commitment. The proposed endpoint list spans payment, documents, users, calendar and administrative work beyond the current schema; confirm whether the prototype scope is the case experience above or those full department modules before treating 15 days as a delivery estimate.

## 8. Suggested milestones

The estimates below use the workbook’s 15-day target as a planning envelope and assume client decisions are available before development.

| Milestone | Indicative effort | Deliverable / exit condition |
|---|---:|---|
| 1. Navigation and case foundation | 3 days | Post-Booking entry is reachable; seeded Export cases appear in a searchable/filterable queue; selecting a case opens the workspace; existing Pre-Booking remains unchanged. |
| 2. Intake, payment gate and tasks | 3 days | Intake approval changes state and creates the Accounts step; simulated payment confirmation alone activates operations; task assignment/completion updates the case and queue. |
| 3. Journey operations | 4 days | Flight and land branches work; route/leg history, MOCCAE per-pet approval, flight-day confirmation and airport transfers can be clicked through with valid demo data. |
| 4. Shared operational panels | 3 days | Agent/receiver, demo document/approval checklist, notes/activity, provisional outcome action and event calendar are connected to the same case state. |
| 5. Dashboard, regression and demo QA | 2 days | Dashboard counts/attention/events update from actions; responsive/keyboard checks pass; all required flows have no dead ends; pre-booking regression is clean. |

## 9. Testing and validation plan

- **Pre-booking regression:** Create an Import and Export, edit/check a pet vaccination, open/close a booking detail, and verify existing client/booking behavior and toasts are unchanged. Confirm an Export still arrives at the intended post-booking entry point.
- **Lifecycle:** Exercise `PendingReview` → `AwaitingDownPayment` → `OperationsActive`; verify no shortcut activates operations before simulated Accounts confirmation. Verify status labels stay within the implemented SQL enum.
- **Task rules:** Test queued/unassigned, assigned, started, completed and reassigned states; reject invalid assignment/timestamp combinations.
- **Multi-pet and route edges:** Test one and multiple pets; independent MOCCAE approval per pet; multi-leg route continuity and a deliberate mismatch; no-leg planned-month journeys; nullable unanswered check-in answers.
- **Mode branches:** Test in-cabin/excess baggage, manifest cargo, private jet and land transport fixtures. Hide or disable irrelevant fields per mode; never require flight/AWB data for a land journey.
- **Attention and calendar:** Each attention row should open the correcting section. Resolve an item and verify queue/dashboard consistency. Verify date-TBD journeys, local event times and zero luggage counts render correctly.
- **Prototype-only data disclosure:** Confirm payment, documents, notes, outcomes and manually entered flight updates are labeled simulated; refresh behavior is explained because local state is not persistent.
- **UI and accessibility:** Check desktop, tablet and narrow mobile widths; keyboard operation/focus in dialogs; visible validation; semantic labels; reduced-motion behavior; empty/error states; no horizontal overflow.
- **Completion sweep:** Walk every end-to-end flow in Section 4 using a clean seeded dataset and verify all visible actions have an outcome.

## 10. Risks, assumptions and client clarifications

Resolve or explicitly accept these before implementation:

1. **Handover semantics:** Should an Export automatically enter `PendingReview` on creation (current SQL and current new-Export behavior), or should there be a separate handover approval/notes/assignee action (proposed endpoint and concept screen)? Define the intended path for the existing legacy `NotHandedOver` records.
2. **Import scope:** The charts and deliverables mention Import operations, but the implemented `PostBookings` workflow is Export-only. Should Import cases receive a post-booking lifecycle in this prototype, or remain in Pre-Booking?
3. **Case outcomes:** Confirm the authoritative values and transitions for Review, Successfully Closed, On Hold and Cancelled, who can invoke them, and whether they are terminal. They are present in client concepts/proposed APIs but absent from the SQL status constraint.
4. **Payments and department boundary:** Should the prototype include only a case-level request/summary/Accounts confirmation simulation, or also a separate Accounts queue, receipt history and collection follow-up? The SQL has no payment ledger.
5. **Documents and approvals:** Confirm required checklist items by movement direction, destination, travel mode, pet and commercial status; define statuses, ownership, file/upload expectation and permit/“OK to Forward” rules. Current spreadsheets contain operational examples, not a validated template or document store.
6. **Journey cardinality:** Confirm one journey per case or multiple journeys/shipments per case. The documentation describes one overall journey, but the SQL relationship permits multiple journeys and the proposed API uses shipments.
7. **Task/role permissions:** Confirm departments, role-to-department mapping, assignment rights, approval authority and whether staff can belong to multiple teams. Charts explicitly leave role/department relationships unclear; current user schema is not a full permissions system.
8. **Operational source of truth:** Confirm whether “Arrival time changed” is distinct from “Flight delayed,” how reschedules are represented, the accepted flight-status vocabulary, and whether any tracking-provider connection is expected. No tracking integration or old schedule is present in the current project.
9. **Calendar rules:** Confirm which events and time zones are shown, holiday/weekend rules, and whether staff availability/conflict checking is required. The database only supplies operational events and destination holidays.
10. **Prototype fidelity:** Confirm whether the 18-screen concept’s login, staff, permissions, reports, notifications, Accounts and Documents screens are outside this Post-Booking increment. This plan assumes they are, except for contextual case panels.
11. **Demo data:** Use synthetic names, contact details, amounts and flight routes. Do not use historical workbook PII or treat its listed prices/regulatory rules as current.

### Assumptions used for this plan

- Post-Booking begins at the Export intake-review queue.
- The three SQL workflow states and stored-procedure gates are authoritative for the core case lifecycle.
- All interactions remain local, in-memory and non-persistent; the prototype demonstrates workflow, not backend capability.
- Payment, generic documents, notes/activity and non-core case outcomes are explicitly demo-only until a real data/API contract is confirmed.
- Existing pre-booking screens, state behavior and visual style are reused, not redesigned.

## 11. Completion criteria

The post-booking clickable prototype is complete when:

- The existing app opens Post-Booking from its Sidebar without regressions to Pre-Booking.
- A user can search/filter a seeded Export queue, open a case and complete the intake → payment-confirmation → operations flow.
- Air and land branches, tasks/assignments, per-pet MOCCAE approvals, flight-day/transfer interactions, agent/client pickup and the operational calendar can be navigated end to end.
- Dashboard counts, attention links, queue state and case details remain consistent after each demo action.
- Every in-scope control has a meaningful interaction or an explicit disabled explanation; no key journey dead-ends.
- Responsive layouts, modal keyboard behavior and validation states are checked at representative mobile/tablet/desktop widths.
- Prototype-only data/actions are visibly disclosed as simulated; no real backend, payments, uploads, tracking or persistence are implied.
- The existing Pre-Booking flow remains intact and its regression checks pass.
- Only the requested planning document is created during this planning task; frontend and database files remain unchanged.
