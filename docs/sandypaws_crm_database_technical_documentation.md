# SandyPaws CRM — Database Architecture & Technical Reference Specification

| Document Metadata | Details |
| :--- | :--- |
| **System Name** | SandyPaws CRM (Pet Relocation & Export Management Platform) |
| **Database Name** | `SandyPawsCRM` |
| **Target DBMS** | Microsoft SQL Server 2019 or later (SQL Server 2016 SP1+ compatible) |
| **Schema Version** | `1.0.0` (Phase-1: Users, Pre-Booking & Post-Booking) |
| **Document Standard** | ISO/IEC/IEEE 26514 & ANSI/ISO Data Dictionary Specification |
| **Last Updated** | November 26, 2026 |
| **Source Artifacts** | `01_create_database_and_tables.sql`, `02_views.sql`, `03_procedures_and_triggers.sql` |

---

## Table of Contents
1. [Executive Summary & Scope](#1-executive-summary--scope)
2. [Architectural Standards & Design Conventions](#2-architectural-standards--design-conventions)
3. [Domain & Entity-Relationship Architecture](#3-domain--entity-relationship-architecture)
4. [Data Dictionary — Part A: Users & Pre-Booking (8 Tables)](#4-data-dictionary--part-a-users--pre-booking-8-tables)
5. [Data Dictionary — Part B: Post-Booking & Operations (15 Tables)](#5-data-dictionary--part-b-post-booking--operations-15-tables)
6. [Database Programmability — Views & Scalar Functions](#6-database-programmability--views--scalar-functions)
7. [Database Programmability — Stored Procedures (API Contract)](#7-database-programmability--stored-procedures-api-contract)
8. [Business Rule Enforcement — Triggers & Error Catalog](#8-business-rule-enforcement--triggers--error-catalog)
9. [Deployment, Verification & Developer Onboarding Guide](#9-deployment-verification--developer-onboarding-guide)

---

## 1. Executive Summary & Scope

The **`SandyPawsCRM`** relational database powers end-to-end pet relocation operations, spanning initial client intake (**Pre-Booking**) and full export execution (**Post-Booking**). 

The database is engineered with a **defense-in-depth data integrity model**: while the application layer (Node.js REST API) performs primary request validation, the database strictly enforces domain invariants—such as travel-mode-specific attributes, UAE departure airport restrictions, pet-to-case ownership, and workflow state transitions—via composite foreign keys, declarative `CHECK` constraints, and `AFTER INSERT, UPDATE` triggers.

### Schema Object Inventory
| Object Category | Count | Naming Prefix | Description |
| :--- | :---: | :--- | :--- |
| **Tables (Part A: Users & Pre-Booking)** | 8 | `dbo.<PluralNoun>` | Identity, clients, master breeds/vaccines, pre-bookings, and pet records. |
| **Tables (Part B: Post-Booking)** | 15 | `dbo.<PluralNoun>` | Export cases, task queues, journeys, flight legs, receivers, MOCCAE, check-ins, transfers, land transport, and holidays. |
| **Scalar Functions** | 1 | `dbo.fn_*` | Deterministic case reference formatting (`SP-XXXX`). |
| **Views** | 9 | `dbo.vw_*` | Read-optimized projections for pipelines, dashboard widgets, flight statuses, and data integrity audits. |
| **Stored Procedures** | 6 | `dbo.usp_*` | Transactional state-transition commands and multi-resultset dashboard query. |
| **DML Triggers** | 13 | `dbo.trg_*` | Cross-table domain invariant enforcement (`THROW 50001`–`50018`). |

---

## 2. Architectural Standards & Design Conventions

1. **Naming Conventions:**
   - **Tables & Views:** `PascalCase` plural nouns in the `dbo` schema (e.g., `dbo.PreBookings`, `dbo.FlightLegs`). Views are prefixed with `vw_`.
   - **Columns:** `PascalCase` singular nouns. Primary keys follow `<SingularEntity>Id` (`INT IDENTITY(1,1)`).
   - **Constraints:** Explicitly named for deterministic error diagnostics:
     - Primary Keys: `PK_<Table>`
     - Foreign Keys: `FK_<ChildTable>_<ParentOrRole>`
     - Unique Constraints: `UQ_<Table>_<Columns>`
     - Check Constraints: `CK_<Table>_<Rule>`
     - Default Constraints: `DF_<Table>_<Column>`
2. **Temporal & Time Zone Standards:**
   - **System Audit Timestamps (`CreatedAt`):** Stored in UTC using `DATETIME2(3)` with `DEFAULT SYSUTCDATETIME()`.
   - **Operational & Aviation Events:** Stored using `DATETIMEOFFSET(0)` (e.g., `ScheduledDepartureAt`, `ScheduledAt`, `ApprovedAt`) so local airport/appointment wall-clock times and UTC offsets are preserved natively without lossy conversions.
   - **Destination Time Zones:** Stored as Windows Time Zone identifiers (e.g., `GMT Standard Time`, `W. Europe Standard Time`) to support native T-SQL `AT TIME ZONE` conversions.
3. **Code & Identifier Standards:**
   - **Airport Codes:** `CHAR(3)` validated with binary collation (`COLLATE Latin1_General_BIN2 LIKE '[A-Z][A-Z][A-Z]'`) for strict uppercase IATA codes.
   - **Country Codes:** `CHAR(2)` validated with binary collation (`COLLATE Latin1_General_BIN2 LIKE '[A-Z][A-Z]'`) for strict uppercase ISO 3166-1 alpha-2 codes.
   - **Case Reference Format:** Derived dynamically as `'SP-' + RIGHT('0000' + CAST(PostBookingId AS VARCHAR(10)), 4)` (e.g., `PostBookingId = 42` $\rightarrow$ `SP-0042`).

---

## 3. Domain & Entity-Relationship Architecture

### High-Level Entity Relationship Diagram (Mermaid)

```mermaid
erDiagram
    Users ||--o{ Clients : "creates"
    Users ||--o{ PreBookings : "creates"
    Users ||--o{ PostBookings : "approves / confirms payment"
    Users ||--o{ PostBookingTasks : "assigned to"
    Users ||--o{ DestinationHolidays : "adds (SuperAdmin)"

    Clients ||--o{ PreBookings : "requests"
    Clients ||--o{ JourneyReceivers : "receives (ClientPickup)"

    Breeds ||--o{ BreedVaccines : "requires"
    Vaccines ||--o{ BreedVaccines : "mapped to"
    Breeds ||--o{ Pets : "classifies (composite FK)"

    PreBookings ||--|{ Pets : "includes"
    Pets ||--o{ PetVaccinations : "tracks"
    Vaccines ||--o{ PetVaccinations : "administered"

    PreBookings ||--o| PostBookings : "promotes (Export only 1:1)"
    PostBookings ||--o{ PostBookingTasks : "queues work"
    PostBookings ||--o{ ExportJourneys : "plans travel"
    PostBookings ||--o{ MoccaeVisits : "schedules clearance"

    ExportJourneys ||--o{ JourneyPets : "manifests"
    Pets ||--o{ JourneyPets : "travels on"
    ExportJourneys ||--o{ FlightLegs : "air segments"
    FlightLegs ||--o{ FlightLegStatusEvents : "status history"
    ExportJourneys ||--o| JourneyReceivers : "destination handover"
    DestinationAgents ||--o{ JourneyReceivers : "handles (AgentPickup)"
    ExportJourneys ||--o| FlightDayCheckIns : "departure check-in"
    FlightDayCheckIns ||--o{ AirportTransfers : "ground dispatch"
    AirportTransfers ||--o{ AirportTransferPets : "carries"
    JourneyPets ||--o{ AirportTransferPets : "assigned to transfer"
    ExportJourneys ||--o| LandTransportDetails : "road travel details"

    MoccaeVisits ||--o{ MoccaeVisitPets : "inspects"
    Pets ||--o{ MoccaeVisitPets : "evaluated"
```

### Core Lifecycle State Machine

```text
[Pre-Booking Created] (MovementDirection = 'Export')
         │
         ▼  (Automatic via usp_CreatePreBooking)
┌─────────────────┐
│  PendingReview  │ ──(usp_ApproveIntake)──► ┌─────────────────────┐
└─────────────────┘                          │ AwaitingDownPayment │
                                             └─────────────────────┘
                                                        │
                                        (usp_ConfirmDownPayment)
                                                        ▼
                                             ┌─────────────────────┐
                                             │  OperationsActive   │
                                             └─────────────────────┘
```

---

## 4. Data Dictionary — Part A: Users & Pre-Booking (8 Tables)

### 4.1 `dbo.Users`
Stores internal staff, PROs, supervisors, and system administrators.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `UserId` | `INT` | NO | `IDENTITY(1,1)` | `PK_Users` | Surrogate primary key. |
| `FullName` | `NVARCHAR(150)` | NO | — | — | Display name of the staff member. |
| `Email` | `NVARCHAR(254)` | NO | — | `UQ_Users_Email` | Unique login email address. |
| `PasswordHash` | `NVARCHAR(255)` | NO | — | — | Cryptographic hash (bcrypt/Argon2). Never store plaintext. |
| `Department` | `NVARCHAR(100)` | YES | — | — | Operational department (nullable for system-wide admins). |
| `Role` | `NVARCHAR(50)` | NO | — | — | Authorization role (e.g., `Admin`, `SuperAdmin`, `Supervisor`, `PRO`, `Staff`). |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_Users_CreatedAt` | UTC record creation timestamp. |

---

### 4.2 `dbo.Clients`
Stores pet owners / relocating clients.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `ClientId` | `INT` | NO | `IDENTITY(1,1)` | `PK_Clients` | Surrogate primary key. |
| `ClientName` | `NVARCHAR(150)` | NO | — | — | Full name of the client. |
| `ClientAddress` | `NVARCHAR(500)` | NO | — | — | Residential/billing address. |
| `ClientPhoneNumber` | `NVARCHAR(30)` | NO | — | `CK_Clients_PhoneCountryCode` | International phone number; must match `+[0-9]%`. |
| `ClientEmail` | `NVARCHAR(254)` | NO | — | — | Primary contact email. |
| `CreatedByUserId` | `INT` | NO | — | `FK_Clients_CreatedBy` $\rightarrow$ `Users(UserId)` | User who registered the client. |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_Clients_CreatedAt` | UTC record creation timestamp. |

---

### 4.3 `dbo.Breeds`
Master catalog of supported pet types and breeds.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `BreedId` | `INT` | NO | `IDENTITY(1,1)` | `PK_Breeds`, `UQ_Breeds_BreedId_PetType` | Surrogate key; participates in composite unique key for `Pets` FK validation. |
| `PetType` | `NVARCHAR(50)` | NO | — | `UQ_Breeds_PetType_BreedName`, `UQ_Breeds_BreedId_PetType` | Animal species/type (e.g., `Dog`, `Cat`). |
| `BreedName` | `NVARCHAR(100)` | NO | — | `UQ_Breeds_PetType_BreedName` | Breed name (unique per `PetType`). |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_Breeds_CreatedAt` | UTC record creation timestamp. |

---

### 4.4 `dbo.Vaccines`
Master catalog of veterinary vaccines required for pet relocation.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `VaccineId` | `INT` | NO | `IDENTITY(1,1)` | `PK_Vaccines` | Surrogate primary key. |
| `VaccineName` | `NVARCHAR(150)` | NO | — | `UQ_Vaccines_VaccineName` | Unique vaccine name (e.g., `Rabies`, `DHPPiL`). |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_Vaccines_CreatedAt` | UTC record creation timestamp. |

---

### 4.5 `dbo.BreedVaccines`
Junction table defining default required vaccines per breed. Automatically seeds `PetVaccinations` when a pet is registered via `usp_CreatePreBooking`.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `BreedVaccineId` | `INT` | NO | `IDENTITY(1,1)` | `PK_BreedVaccines` | Surrogate primary key. |
| `BreedId` | `INT` | NO | — | `FK_BreedVaccines_Breeds`, `UQ_BreedVaccines_Breed_Vaccine` | Target breed. |
| `VaccineId` | `INT` | NO | — | `FK_BreedVaccines_Vaccines`, `UQ_BreedVaccines_Breed_Vaccine` | Required vaccine. |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_BreedVaccines_CreatedAt` | UTC record creation timestamp. |

---

### 4.6 `dbo.PreBookings`
Captures initial relocation requests (`Import` or `Export`).

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `PreBookingId` | `INT` | NO | `IDENTITY(1,1)` | `PK_PreBookings` | Surrogate primary key. |
| `ClientId` | `INT` | NO | — | `FK_PreBookings_Clients` | Requesting client. |
| `CreatedByUserId` | `INT` | NO | — | `FK_PreBookings_CreatedBy` | Intake staff member. |
| `NumberOfPets` | `INT` | NO | — | `CK_PreBookings_NumberOfPets` (`>= 1`) | Declared pet count (validated against submitted pets in API). |
| `MovementDirection` | `VARCHAR(10)` | NO | — | `CK_PreBookings_Direction` | Allowed: `'Import'`, `'Export'`. Locked once journeys exist (`trg_PreBookings_LockAfterJourney`). |
| `TravelMode` | `VARCHAR(25)` | NO | — | `CK_PreBookings_TravelMode` | Allowed: `'InCabin'`, `'ExcessBaggage'`, `'ManifestCargo'`, `'PrivateJet'`, `'LandTransport'`. Locked once journeys exist. |
| `TravelPreferences` | `NVARCHAR(1000)` | YES | — | — | Free-text client travel preferences and notes. |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_PreBookings_CreatedAt` | UTC record creation timestamp. |

---

### 4.7 `dbo.Pets`
Individual pets associated with a `PreBooking`.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `PetId` | `INT` | NO | `IDENTITY(1,1)` | `PK_Pets` | Surrogate primary key. |
| `PreBookingId` | `INT` | NO | — | `FK_Pets_PreBookings` | Parent pre-booking request. |
| `PetType` | `NVARCHAR(50)` | NO | — | `FK_Pets_Breeds (BreedId, PetType)` | Animal species/type (e.g., `Dog`, `Cat`). |
| `BreedId` | `INT` | YES | — | `FK_Pets_Breeds (BreedId, PetType)` | Optional breed; composite FK guarantees `BreedId` matches `PetType` when non-null. |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_Pets_CreatedAt` | UTC record creation timestamp. |

---

### 4.8 `dbo.PetVaccinations`
Tracks vaccination compliance status per pet.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `PetVaccinationId` | `INT` | NO | `IDENTITY(1,1)` | `PK_PetVaccinations` | Surrogate primary key. |
| `PetId` | `INT` | NO | — | `FK_PetVaccinations_Pets`, `UQ_PetVaccinations_Pet_Vaccine` | Target pet. |
| `VaccineId` | `INT` | NO | — | `FK_PetVaccinations_Vaccines`, `UQ_PetVaccinations_Pet_Vaccine` | Target vaccine. |
| `Status` | `NVARCHAR(20)` | NO | `'Unconfirmed'` | `DF_PetVaccinations_Status`, `CK_PetVaccinations_Status` | Allowed: `'Unconfirmed'`, `'Pending'`, `'Completed'`. |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_PetVaccinations_CreatedAt` | UTC record creation timestamp. |

---

## 5. Data Dictionary — Part B: Post-Booking & Operations (15 Tables)

### 5.1 `dbo.PostBookings`
Represents active export cases promoted 1:1 from `Export` pre-bookings.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `PostBookingId` | `INT` | NO | `IDENTITY(1,1)` | `PK_PostBookings` | Surrogate key; formatted as `SP-XXXX` via `dbo.fn_CaseReference`. |
| `PreBookingId` | `INT` | NO | — | `UQ_PostBookings_PreBookingId`, `FK_PostBookings_PreBookings` | 1:1 link to `PreBookings` (must be `Export` per `trg_PostBookings_ExportOnly`). |
| `WorkflowStatus` | `VARCHAR(30)` | NO | `'PendingReview'` | `DF_PostBookings_Status`, `CK_PostBookings_Status` | Allowed: `'PendingReview'`, `'AwaitingDownPayment'`, `'OperationsActive'`. |
| `ApprovedByUserId` | `INT` | YES | — | `FK_PostBookings_ApprovedBy`, `CK_PostBookings_Approval` | Required together with `ApprovedAt` once status leaves `PendingReview`. |
| `ApprovedAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_PostBookings_Approval` | Timestamp of intake approval. |
| `DownPaymentConfirmedByUserId` | `INT` | YES | — | `FK_PostBookings_DownPaymentBy`, `CK_PostBookings_DownPayment` | Accounts user; required together with `DownPaymentConfirmedAt` iff `OperationsActive`. |
| `DownPaymentConfirmedAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_PostBookings_DownPayment` | Timestamp of down-payment confirmation. |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_PostBookings_CreatedAt` | UTC record creation timestamp. |

---

### 5.2 `dbo.PostBookingTasks`
Operational work queue for internal teams and field PROs.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `TaskId` | `INT` | NO | `IDENTITY(1,1)` | `PK_PostBookingTasks` | Surrogate primary key. |
| `PostBookingId` | `INT` | NO | — | `FK_PostBookingTasks_PostBookings` | Parent export case. |
| `TaskType` | `NVARCHAR(60)` | NO | — | — | Task category (e.g., `Intake review`, `Payment confirmation`, `MOCCAE pickup`, `Cargo check-in`). |
| `AssignedTeam` | `VARCHAR(30)` | NO | — | `CK_PostBookingTasks_Team` | Allowed: `'PostBooking'`, `'Accounts'`, `'InformationGathering'`, `'GroundLogistics'`. |
| `AssignedToUserId` | `INT` | YES | — | `FK_PostBookingTasks_AssignedTo`, `CK_PostBookingTasks_QueueEmpty`, `CK_PostBookingTasks_NeedsAssignee` | Must be `NULL` when `Queued`; must be `NOT NULL` for all other statuses. |
| `AssignedAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_PostBookingTasks_AssignedAt` | Mandatory whenever `AssignedToUserId` is populated. |
| `StartedAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_PostBookingTasks_TimeOrder` | Task start timestamp. |
| `CompletedAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_PostBookingTasks_Completed`, `CK_PostBookingTasks_TimeOrder` | Mandatory when `Completed`; must be $\ge$ `StartedAt`. |
| `TaskStatus` | `VARCHAR(20)` | NO | `'Queued'` | `DF_PostBookingTasks_Status`, `CK_PostBookingTasks_Status` | Allowed: `'Queued'`, `'Assigned'`, `'InProgress'`, `'Completed'`, `'Reassigned'`. |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_PostBookingTasks_CreatedAt` | UTC record creation timestamp. |

---

### 5.3 `dbo.ExportJourneys`
Defines routing, travel mode specifics, and planned schedule for an export case.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `JourneyId` | `INT` | NO | `IDENTITY(1,1)` | `PK_ExportJourneys` | Surrogate primary key. |
| `PostBookingId` | `INT` | NO | — | `FK_ExportJourneys_PostBookings` | Parent export case. |
| `PlannedTravelMonth` | `TINYINT` | YES | — | `CK_ExportJourneys_MonthYear` (`1..12`) | Planned month (used for "Date TBD" planning). Saved together with `PlannedTravelYear`. |
| `PlannedTravelYear` | `SMALLINT` | YES | — | `CK_ExportJourneys_MonthYear` (`2000..2100`) | Planned year. |
| `OriginAirportCode` | `CHAR(3)` | YES | — | `CK_ExportJourneys_Origin`, `trg_ExportJourneys_ModeRules` | UAE departure IATA code (`DXB`, `AUH`, `DWC`, or `SHJ` if not `PrivateJet`). `NULL` for `LandTransport`. |
| `FinalDestinationAirportCode` | `CHAR(3)` | YES | — | `CK_ExportJourneys_FinalDest` | Destination IATA code (`NULL` for `LandTransport`). |
| `DestinationCountryCode` | `CHAR(2)` | YES | — | `CK_ExportJourneys_Country` | ISO-2 destination country code (used for holiday lookups). |
| `DestinationCity` | `NVARCHAR(100)` | YES | — | — | Destination city name. |
| `DestinationTimeZone` | `NVARCHAR(100)` | YES | — | — | Windows time zone name for `AT TIME ZONE` calculations. |
| `PassengerTicketNumber` | `NVARCHAR(50)` | YES | — | `trg_ExportJourneys_ModeRules` | Valid only for `InCabin` and `ExcessBaggage`. |
| `AirWaybillNumber` | `NVARCHAR(50)` | YES | — | `trg_ExportJourneys_ModeRules` | Valid only for `ManifestCargo` and `PrivateJet`. |
| `CargoFlightType` | `VARCHAR(20)` | YES | — | `CK_ExportJourneys_CargoType`, `trg_ExportJourneys_ModeRules` | `'Commercial'` or `'NonCommercial'`; valid only for `ManifestCargo`. |
| `LandVehicleType` | `NVARCHAR(50)` | YES | — | `trg_ExportJourneys_ModeRules` | Road vehicle type (e.g., `Car`, `Van`); valid only for `LandTransport`. |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_ExportJourneys_CreatedAt` | UTC record creation timestamp. |

---

### 5.4 `dbo.JourneyPets`
Maps specific pets from the booking onto a journey.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `JourneyPetId` | `INT` | NO | `IDENTITY(1,1)` | `PK_JourneyPets` | Surrogate primary key. |
| `JourneyId` | `INT` | NO | — | `FK_JourneyPets_Journeys`, `UQ_JourneyPets_Journey_Pet` | Target journey. |
| `PetId` | `INT` | NO | — | `FK_JourneyPets_Pets`, `UQ_JourneyPets_Journey_Pet` | Pet (must belong to same `PreBookingId` per `trg_JourneyPets_PetBelongsToBooking`). |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_JourneyPets_CreatedAt` | UTC record creation timestamp. |

---

### 5.5 `dbo.FlightLegs`
Sequential flight segments for air journeys.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `FlightLegId` | `INT` | NO | `IDENTITY(1,1)` | `PK_FlightLegs` | Surrogate primary key. |
| `JourneyId` | `INT` | NO | — | `FK_FlightLegs_Journeys`, `UQ_FlightLegs_Journey_Leg` | Parent air journey (blocked for `LandTransport` via `trg_FlightLegs_Rules`). |
| `LegNumber` | `SMALLINT` | NO | — | `UQ_FlightLegs_Journey_Leg`, `CK_FlightLegs_LegNumber` (`>= 1`) | 1-based sequence number of the flight leg. |
| `CarrierName` | `NVARCHAR(100)` | YES | — | — | Airline name (e.g., `Emirates`, `Etihad Airways`). |
| `FlightNumber` | `NVARCHAR(30)` | YES | — | — | Flight designator (e.g., `EK001`). |
| `DepartureAirportCode` | `CHAR(3)` | NO | — | `CK_FlightLegs_DepCode`, `CK_FlightLegs_DifferentAirports` | Departure IATA code; Leg 1 must be a valid UAE airport matching `OriginAirportCode`. |
| `ArrivalAirportCode` | `CHAR(3)` | NO | — | `CK_FlightLegs_ArrCode`, `CK_FlightLegs_DifferentAirports` | Arrival IATA code (must differ from `DepartureAirportCode`). |
| `ScheduledDepartureAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_FlightLegs_TimeOrder` | Scheduled departure with local offset. |
| `ScheduledArrivalAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_FlightLegs_TimeOrder` | Scheduled arrival with local offset (must be `>` `ScheduledDepartureAt`). |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_FlightLegs_CreatedAt` | UTC record creation timestamp. |

---

### 5.6 `dbo.FlightLegStatusEvents`
Append-only audit log of flight status updates from operators or tracking providers.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `FlightLegStatusEventId` | `INT` | NO | `IDENTITY(1,1)` | `PK_FlightLegStatusEvents` | Surrogate primary key. |
| `FlightLegId` | `INT` | NO | — | `FK_FlightLegStatusEvents_Legs` | Target flight leg. |
| `FlightStatus` | `VARCHAR(30)` | NO | — | — | Status string (e.g., `Scheduled`, `Delayed`, `Departed`, `Arrived`, `Cancelled`). |
| `StatusAt` | `DATETIMEOFFSET(0)` | NO | — | — | Effective timestamp of the status event. |
| `Source` | `VARCHAR(20)` | NO | — | `CK_FlightLegStatusEvents_Source` | Allowed: `'Operator'`, `'TrackingProvider'`. |
| `RecordedByUserId` | `INT` | YES | — | `FK_FlightLegStatusEvents_Users`, `CK_FlightLegStatusEvents_Manual` | Mandatory when `Source = 'Operator'`. |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_FlightLegStatusEvents_CreatedAt` | UTC record creation timestamp. |

---

### 5.7 `dbo.DestinationAgents`
Directory of partner receiving/customs agents at destination airports.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `AgentId` | `INT` | NO | `IDENTITY(1,1)` | `PK_DestinationAgents` | Surrogate primary key. |
| `AgentName` | `NVARCHAR(150)` | NO | — | — | Contact person name. |
| `CompanyName` | `NVARCHAR(150)` | YES | — | — | Partner agency name. |
| `PhoneNumber` | `NVARCHAR(30)` | YES | — | `trg_JourneyReceivers_Rules` | Either `PhoneNumber` or `Email` must exist before assigning to a journey. |
| `Email` | `NVARCHAR(254)` | YES | — | `trg_JourneyReceivers_Rules` | Contact email address. |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_DestinationAgents_CreatedAt` | UTC record creation timestamp. |

---

### 5.8 `dbo.JourneyReceivers`
Destination pickup/handover arrangement (1:1 per journey).

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `JourneyReceiverId` | `INT` | NO | `IDENTITY(1,1)` | `PK_JourneyReceivers` | Surrogate primary key. |
| `JourneyId` | `INT` | NO | — | `UQ_JourneyReceivers_JourneyId`, `FK_JourneyReceivers_Journeys` | 1:1 link to `ExportJourneys`. |
| `PickupChoice` | `VARCHAR(20)` | NO | — | `CK_JourneyReceivers_Choice`, `CK_JourneyReceivers_ChoiceFields` | `'ClientPickup'` or `'AgentPickup'`. |
| `ReceiverClientId` | `INT` | YES | — | `FK_JourneyReceivers_Clients`, `CK_JourneyReceivers_ChoiceFields` | Mandatory for `ClientPickup` (must equal booking client); `NULL` for `AgentPickup`. |
| `AgentId` | `INT` | YES | — | `FK_JourneyReceivers_Agents`, `CK_JourneyReceivers_ChoiceFields` | Assigned destination agent (`NULL` for `ClientPickup`). |
| `AgentPickupStatus` | `VARCHAR(20)` | YES | — | `CK_JourneyReceivers_AgentStatus` | Allowed: `'Pending'`, `'Confirmed'`, `'Unavailable'`. Required when `AgentId` is set. |
| `PickupResponseForArrivalAt` | `DATETIMEOFFSET(0)` | YES | — | — | Arrival timestamp the agent confirmed against. |
| `AgentRespondedAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_JourneyReceivers_Recorder` | Timestamp agent responded (requires `AgentResponseRecordedByUserId`). |
| `AgentResponseRecordedByUserId` | `INT` | YES | — | `FK_JourneyReceivers_RecordedBy` | Staff member who logged the agent's response. |
| `DepartureContactStatus` | `VARCHAR(20)` | YES | — | `CK_JourneyReceivers_DepartureContact` | Allowed: `'Pending'`, `'Confirmed'`, `'Unavailable'`. |
| `AgentNotifiedOfDepartureAt` | `DATETIMEOFFSET(0)` | YES | — | — | Timestamp agent was notified of flight departure. |
| `AvailabilityNotes` | `NVARCHAR(500)` | YES | — | — | Operational notes on receiver availability. |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_JourneyReceivers_CreatedAt` | UTC record creation timestamp. |

---

### 5.9 `dbo.MoccaeVisits`
Tracks UAE Ministry of Climate Change and Environment (MOCCAE) veterinary inspection appointments.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `MoccaeVisitId` | `INT` | NO | `IDENTITY(1,1)` | `PK_MoccaeVisits` | Surrogate primary key. |
| `PostBookingId` | `INT` | NO | — | `FK_MoccaeVisits_PostBookings` | Parent export case. |
| `TaskId` | `INT` | YES | — | `FK_MoccaeVisits_Tasks`, `CK_MoccaeVisits_PickupNeedsPro` | Linked PRO task (same case); mandatory before recording `ActualPetPickupAt`. |
| `VisitArrangement` | `VARCHAR(25)` | NO | — | `CK_MoccaeVisits_Arrangement` | `'SandyPawsTaxi'` or `'ClientOfficeVisit'`. |
| `ClientConfirmationStatus` | `VARCHAR(20)` | NO | `'Pending'` | `DF_MoccaeVisits_Confirm`, `CK_MoccaeVisits_Confirm` | Allowed: `'Pending'`, `'Confirmed'`, `'Declined'`. |
| `ScheduledAt` | `DATETIMEOFFSET(0)` | YES | — | — | Scheduled MOCCAE appointment time. |
| `PickupAddress` | `NVARCHAR(500)` | YES | — | — | Pet pickup address (for `SandyPawsTaxi`). |
| `ReturnAddress` | `NVARCHAR(500)` | YES | — | — | Pet drop-off/return address (for `SandyPawsTaxi`). |
| `ActualPetPickupAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_MoccaeVisits_OfficeFields`, `CK_MoccaeVisits_TaxiOrder` | Taxi pickup timestamp (`NULL` for `ClientOfficeVisit`). |
| `ActualPetReturnedAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_MoccaeVisits_OfficeFields`, `CK_MoccaeVisits_TaxiOrder` | Taxi return timestamp ($\ge$ `ActualPetPickupAt`). |
| `ClientArrivedAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_MoccaeVisits_TaxiFields`, `CK_MoccaeVisits_OfficeOrder` | Client arrival at MOCCAE (`NULL` for `SandyPawsTaxi`). |
| `ClientExitedAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_MoccaeVisits_TaxiFields`, `CK_MoccaeVisits_OfficeOrder` | Client exit from MOCCAE ($\ge$ `ClientArrivedAt`). |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_MoccaeVisits_CreatedAt` | UTC record creation timestamp. |

---

### 5.10 `dbo.MoccaeVisitPets`
Per-pet inspection results and approval decisions for a MOCCAE visit.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `MoccaeVisitPetId` | `INT` | NO | `IDENTITY(1,1)` | `PK_MoccaeVisitPets` | Surrogate primary key. |
| `MoccaeVisitId` | `INT` | NO | — | `FK_MoccaeVisitPets_Visits`, `UQ_MoccaeVisitPets_Visit_Pet` | Parent MOCCAE visit. |
| `PetId` | `INT` | NO | — | `FK_MoccaeVisitPets_Pets`, `UQ_MoccaeVisitPets_Visit_Pet` | Inspected pet (must belong to same case per `trg_MoccaeVisitPets_PetBelongsToCase`). |
| `InspectionCompletedAt` | `DATETIMEOFFSET(0)` | YES | — | — | Timestamp veterinary inspection concluded. |
| `ApprovalStatus` | `VARCHAR(20)` | NO | `'Pending'` | `DF_MoccaeVisitPets_Status`, `CK_MoccaeVisitPets_Status` | Allowed: `'Pending'`, `'Approved'`, `'NotApproved'`. |
| `DecisionAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_MoccaeVisitPets_Decision` | `NULL` when `Pending`; mandatory when `Approved` or `NotApproved`. |
| `Notes` | `NVARCHAR(500)` | YES | — | — | Veterinary/inspector remarks. |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_MoccaeVisitPets_CreatedAt` | UTC record creation timestamp. |

---

### 5.11 `dbo.FlightDayCheckIns`
Flight-day coordination and client preferences (1:1 per air journey).

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `FlightDayCheckInId` | `INT` | NO | `IDENTITY(1,1)` | `PK_FlightDayCheckIns` | Surrogate primary key. |
| `JourneyId` | `INT` | NO | — | `UQ_FlightDayCheckIns_JourneyId`, `FK_FlightDayCheckIns_Journeys` | 1:1 link to air journey (blocked for `LandTransport`). |
| `ClientConfirmationStatus` | `VARCHAR(20)` | NO | `'Pending'` | `DF_FlightDayCheckIns_Confirm`, `CK_FlightDayCheckIns_Confirm` | Allowed: `'Pending'`, `'Confirmed'`, `'Declined'`. |
| `ClientConfirmedAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_FlightDayCheckIns_ConfirmedAt` | Mandatory when `ClientConfirmationStatus = 'Confirmed'`. |
| `AirportAssistanceRequired` | `BIT` | YES | — | `trg_FlightDayCheckIns_ModeRules` | `NULL` = unanswered, `0` = No, `1` = Yes (`InCabin`, `ExcessBaggage`, `PrivateJet` only). |
| `TaxiRequired` | `BIT` | YES | — | `trg_FlightDayCheckIns_ModeRules` | Passenger taxi flag (`InCabin`, `ExcessBaggage`, `PrivateJet` only). |
| `CargoCheckInChoice` | `VARCHAR(25)` | YES | — | `CK_FlightDayCheckIns_CargoChoice`, `trg_FlightDayCheckIns_ModeRules` | `'SandyPawsPickup'` or `'ClientSelfCheckIn'` (`ManifestCargo` only). |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_FlightDayCheckIns_CreatedAt` | UTC record creation timestamp. |

---

### 5.12 `dbo.AirportTransfers`
Ground dispatch records for passenger taxis or cargo pet pickups to the UAE departure airport.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `AirportTransferId` | `INT` | NO | `IDENTITY(1,1)` | `PK_AirportTransfers` | Surrogate primary key. |
| `FlightDayCheckInId` | `INT` | NO | — | `FK_AirportTransfers_CheckIns` | Parent flight-day check-in. |
| `TransferType` | `VARCHAR(25)` | NO | — | `CK_AirportTransfers_Type`, `trg_AirportTransfers_Rules` | `'PassengerTaxi'` (cabin/excess/private jet) or `'CargoPetPickup'` (manifest cargo). |
| `TaskId` | `INT` | YES | — | `FK_AirportTransfers_Tasks`, `trg_AirportTransfers_Rules` | Linked PRO task (same case). |
| `ScheduledPickupAt` | `DATETIMEOFFSET(0)` | YES | — | — | Confirmed pickup timestamp. |
| `PickupAddress` | `NVARCHAR(500)` | NO | — | — | Origin pickup address in the UAE. |
| `DropOffAirportCode` | `CHAR(3)` | NO | — | `CK_AirportTransfers_Airport`, `trg_AirportTransfers_Rules` | Must match the journey's UAE departure airport. |
| `DropOffTerminal` | `NVARCHAR(100)` | YES | — | — | Terminal or cargo village building. |
| `TravellerCount` | `SMALLINT` | YES | — | `CK_AirportTransfers_Counts` (`>= 0`) | Number of accompanying passengers. |
| `LuggageCount` | `SMALLINT` | YES | — | `CK_AirportTransfers_Counts` (`>= 0`) | Number of luggage pieces. |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_AirportTransfers_CreatedAt` | UTC record creation timestamp. |

---

### 5.13 `dbo.AirportTransferPets`
Assigns journey pets and crate dimensions to a specific airport transfer.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `AirportTransferPetId` | `INT` | NO | `IDENTITY(1,1)` | `PK_AirportTransferPets` | Surrogate primary key. |
| `AirportTransferId` | `INT` | NO | — | `FK_AirportTransferPets_Transfers`, `UQ_AirportTransferPets_Transfer_Pet` | Target airport transfer. |
| `JourneyPetId` | `INT` | NO | — | `FK_AirportTransferPets_JourneyPets`, `UQ_AirportTransferPets_Transfer_Pet` | Pet on the same journey (enforced by `trg_AirportTransferPets_PetOnJourney`). |
| `TravelCrateSize` | `NVARCHAR(100)` | YES | — | — | IATA crate size/dimensions (e.g., `700 Series Giant`). |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_AirportTransferPets_CreatedAt` | UTC record creation timestamp. |

---

### 5.14 `dbo.LandTransportDetails`
Origin, destination, and schedule for road-based pet relocations (1:1 per `LandTransport` journey).

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `LandTransportDetailId` | `INT` | NO | `IDENTITY(1,1)` | `PK_LandTransportDetails` | Surrogate primary key. |
| `JourneyId` | `INT` | NO | — | `UQ_LandTransportDetails_JourneyId`, `FK_LandTransportDetails_Journeys` | 1:1 link to `LandTransport` journey (enforced by `trg_LandTransportDetails_LandOnly`). |
| `DepartureLocation` | `NVARCHAR(500)` | YES | — | — | Road departure address/city. |
| `ArrivalLocation` | `NVARCHAR(500)` | YES | — | — | Road destination address/city. |
| `ScheduledDepartureAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_LandTransportDetails_TimeOrder` | Scheduled departure timestamp. |
| `ScheduledArrivalAt` | `DATETIMEOFFSET(0)` | YES | — | `CK_LandTransportDetails_TimeOrder` | Scheduled arrival timestamp ($\ge$ `ScheduledDepartureAt`). |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_LandTransportDetails_CreatedAt` | UTC record creation timestamp. |

---

### 5.15 `dbo.DestinationHolidays`
Public holidays at destination countries/regions to alert staff during flight and clearance scheduling.

| Column | Data Type | Null | Default | Keys & Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `DestinationHolidayId` | `INT` | NO | `IDENTITY(1,1)` | `PK_DestinationHolidays` | Surrogate primary key. |
| `CountryCode` | `CHAR(2)` | NO | — | `CK_DestinationHolidays_Country`, `UQ_DestinationHolidays_Entry` | ISO-2 uppercase country code. |
| `RegionOrCity` | `NVARCHAR(100)` | YES | — | `UQ_DestinationHolidays_Entry` | Optional state/city (`NULL` indicates nationwide holiday). |
| `LocalDate` | `DATE` | NO | — | `UQ_DestinationHolidays_Entry` | Calendar date of the holiday. |
| `HolidayName` | `NVARCHAR(150)` | NO | — | `UQ_DestinationHolidays_Entry` | Official holiday name. |
| `CreatedByUserId` | `INT` | NO | — | `FK_DestinationHolidays_CreatedBy` | Must be `Admin`, `SuperAdmin`, or `Super Admin` (`trg_DestinationHolidays_SuperAdminOnly`). |
| `CreatedAt` | `DATETIME2(3)` | NO | `SYSUTCDATETIME()` | `DF_DestinationHolidays_CreatedAt` | UTC record creation timestamp. |

---

## 6. Database Programmability — Views & Scalar Functions

### 6.1 Scalar Function: `dbo.fn_CaseReference`
* **Signature:** `dbo.fn_CaseReference(@PostBookingId INT) RETURNS VARCHAR(20)`
* **Behavior:** Formats `PostBookingId` into a zero-padded 4-digit case reference (`SP-0001`, `SP-1042`). Returns `NULL` if `@PostBookingId IS NULL`.

### 6.2 Views Catalog

| View Name | Purpose & Consumer | Key Output Columns |
| :--- | :--- | :--- |
| **`dbo.vw_JourneyContext`** | Internal helper joining journeys to parent `PostBookings`, `PreBookings`, and `Clients`. | `JourneyId`, `PostBookingId`, `PreBookingId`, `ClientId`, `TravelMode`, `MovementDirection`, `OriginAirportCode`, `FinalDestinationAirportCode` |
| **`dbo.vw_JourneySchedule`** | Unifies air and land journey schedules, resolving first departure, last arrival, route endpoints, and leg count. | `JourneyId`, `DepartureAt`, `ArrivalAt`, `RouteFrom`, `RouteTo`, `LegCount`, `PlannedTravelMonth`, `PlannedTravelYear`, `DestinationTimeZone` |
| **`dbo.vw_LatestFlightLegStatus`** | Projects the most recent status event (`StatusAt DESC, FlightLegStatusEventId DESC`) per flight leg. | `FlightLegId`, `JourneyId`, `LegNumber`, `FlightNumber`, `LatestStatus`, `LatestStatusAt`, `LatestSource` |
| **`dbo.vw_CaseOverview`** | Single-row summary per `PostBooking` case combining client, pet counts, workflow status, and primary journey. | `PostBookingId`, `CaseRef`, `WorkflowStatus`, `ClientName`, `TravelMode`, `PetCount`, `RouteFrom`, `RouteTo`, `DepartureAt` |
| **`dbo.vw_PreBookingPipeline`** | Full Pre-Booking list showing vaccine readiness and whether the request has been handed over to Post-Booking. | `PreBookingId`, `ClientName`, `DeclaredPets`, `SubmittedPets`, `VaccinesOutstanding`, `PipelineStage` (`NotHandedOver` or `WorkflowStatus`) |
| **`dbo.vw_PostBookingPipeline`** | Operational Post-Booking board listing each case alongside its oldest incomplete task and assigned owner. | `PostBookingId`, `CaseRef`, `WorkflowStatus`, `ClientName`, `RouteFrom`, `RouteTo`, `OpenTaskType`, `OwnerTeam`, `AssignedTo` |
| **`dbo.vw_DashboardMetrics`** | Aggregates top-level KPI counts for the dashboard tiles. | `PendingIntakeReview`, `AwaitingDownPayment`, `ActiveExports` |
| **`dbo.vw_NeedsAttention`** | Actionable exception queue aggregating 6 operational blockers (`UNION ALL`):<br>1. `CargoPickupUnassigned`<br>2. `MoccaeApprovalPending`<br>3. `FlightDelayed` / `ConnectingFlightDelayed`<br>4. `AgentPickupUnconfirmed`<br>5. `DownPaymentPending`<br>6. `NewIntakeSubmitted` | `PostBookingId`, `CaseRef`, `Route`, `IssueCode`, `Issue`, `DetailAt`, `NextAction`, `OwnerTeam` |
| **`dbo.vw_TodayAndUpcoming`** | Chronological feed of MOCCAE appointments, cargo/taxi pickups, flight departures, and flight arrivals preserving original `DATETIMEOFFSET`. | `PostBookingId`, `CaseRef`, `EventType`, `EventAt`, `Detail` |
| **`dbo.vw_MonthPlannedDateTbd`** | Lists future cases that have a `PlannedTravelMonth`/`Year` set but no scheduled `DepartureAt` date yet. | `PostBookingId`, `CaseRef`, `PetCount`, `TravelMode`, `Route`, `TravelMonthLabel`, `WorkflowStatus` |
| **`dbo.vw_JourneyRouteChecks`** | Data quality / integrity audit view verifying that Leg 1 matches `OriginAirportCode`, final leg matches `FinalDestinationAirportCode`, and connecting leg airports are contiguous. | `JourneyId`, `CaseRef`, `RouteCheck` (`OK`, `NoLegs`, `FirstDepartureMismatch`, `LastArrivalMismatch`, `ConnectionAirportMismatch`) |

---

## 7. Database Programmability — Stored Procedures (API Contract)

All mutating stored procedures execute inside explicit `BEGIN TRANSACTION` blocks with `SET XACT_ABORT ON` and `SET NOCOUNT ON`.

### 7.1 `dbo.usp_CreatePreBooking`
Creates a `PreBooking`, inserts child `Pets` from JSON, auto-populates `PetVaccinations` from `BreedVaccines`, and—if `MovementDirection = 'Export'`—automatically creates the linked `PostBooking` (`PendingReview`) and queues an `'Intake review'` task for the `'PostBooking'` team.

* **Parameters:**
  * `@ClientId INT`
  * `@CreatedByUserId INT`
  * `@MovementDirection VARCHAR(10)` (`'Import'` | `'Export'`)
  * `@TravelMode VARCHAR(25)`
  * `@TravelPreferences NVARCHAR(1000) = NULL`
  * `@PetsJson NVARCHAR(MAX)` — JSON array format: `[{"petType":"dog","breedId":1},{"petType":"cat","breedId":null}]`
* **Returns:** Single row (`PreBookingId`, `PostBookingId`, `CaseRef`).
* **Errors:** `50100` if `@PetsJson` contains fewer than 1 pet.

### 7.2 `dbo.usp_ApproveIntake`
Transitions a case from `PendingReview` to `AwaitingDownPayment`, records approver metadata, completes the `'Intake review'` task, and queues a `'Payment confirmation'` task for `'Accounts'`.

* **Parameters:** `@PostBookingId INT`, `@ApprovedByUserId INT`
* **Errors:** `50101` if case does not exist or is not in `PendingReview`.

### 7.3 `dbo.usp_ConfirmDownPayment`
Transitions a case from `AwaitingDownPayment` to `OperationsActive`, records Accounts confirmation metadata, and completes the `'Payment confirmation'` task.

* **Parameters:** `@PostBookingId INT`, `@ConfirmedByUserId INT`
* **Errors:** `50102` if case does not exist or is not in `AwaitingDownPayment`.

### 7.4 `dbo.usp_AssignTask`
Assigns a `'Queued'` or `'Assigned'` task to a specific user (e.g., a field PRO) and sets `TaskStatus = 'Assigned'`.

* **Parameters:** `@TaskId INT`, `@AssignedToUserId INT`
* **Errors:** `50103` if task does not exist or has already moved to `InProgress`/`Completed`.

### 7.5 `dbo.usp_AddFlightLegStatus`
Appends a new status event to `dbo.FlightLegStatusEvents`.

* **Parameters:** `@FlightLegId INT`, `@FlightStatus VARCHAR(30)`, `@StatusAt DATETIMEOFFSET(0)`, `@Source VARCHAR(20)`, `@RecordedByUserId INT = NULL`

### 7.6 `dbo.usp_GetDashboard`
Single round-trip read procedure powering the CRM Dashboard UI. Supports time-travel replay via `@AsOf`.

* **Parameters:** `@AsOf DATETIMEOFFSET(0) = NULL` (defaults to current UTC offset), `@UpcomingDays INT = 7`
* **Result Sets Returned (4):**
  1. **KPI Tiles:** `PendingIntakeReview`, `AwaitingDownPayment`, `ActiveExports`, `DeparturesNextDays`
  2. **Needs Attention:** All rows from `dbo.vw_NeedsAttention` ordered by `DetailAt, CaseRef`
  3. **Today & Upcoming:** Events from `dbo.vw_TodayAndUpcoming` within `[@AsOf date, @AsOf date + @UpcomingDays)`, including `LocalTime` and `UtcOffset`
  4. **Month Planned, Date TBD:** All rows from `dbo.vw_MonthPlannedDateTbd`

---

## 8. Business Rule Enforcement — Triggers & Error Catalog

When a trigger detects a domain violation, it rolls back the active transaction and raises a custom T-SQL error (`THROW 500xx, '<Message>', 1`). Application developers should map these error codes to `400 Bad Request` / `409 Conflict` HTTP responses.

| Error Code | Trigger Name | Target Table | Enforced Domain Rule |
| :---: | :--- | :--- | :--- |
| **`50001`** | `trg_PostBookings_ExportOnly` | `dbo.PostBookings` | Only pre-bookings with `MovementDirection = 'Export'` can enter Post-Booking. |
| **`50002`** | `trg_PreBookings_LockAfterJourney` | `dbo.PreBookings` | `TravelMode` and `MovementDirection` become immutable once an `ExportJourney` exists. |
| **`50003`** | `trg_ExportJourneys_ModeRules` | `dbo.ExportJourneys` | `PassengerTicketNumber` $\rightarrow$ `InCabin`/`ExcessBaggage`; `AirWaybillNumber` $\rightarrow$ `ManifestCargo`/`PrivateJet`; `CargoFlightType` $\rightarrow$ `ManifestCargo`; `LandVehicleType` (and `NULL` airports) $\rightarrow$ `LandTransport`. |
| **`50004`** | `trg_ExportJourneys_ModeRules` | `dbo.ExportJourneys` | `OriginAirportCode` must be `DXB`, `AUH`, `DWC`, or `SHJ` (`SHJ` disallowed for `PrivateJet`). |
| **`50005`** | `trg_JourneyPets_PetBelongsToBooking` | `dbo.JourneyPets` | A pet can only be added to a journey belonging to its own `PreBookingId`. |
| **`50006`** | `trg_FlightLegs_Rules` | `dbo.FlightLegs` | Flight legs cannot be added to `LandTransport` journeys. |
| **`50007`** | `trg_FlightLegs_Rules` | `dbo.FlightLegs` | `LegNumber = 1` must depart from a valid UAE airport and match `ExportJourneys.OriginAirportCode` (if set). |
| **`50008`** | `trg_JourneyReceivers_Rules` | `dbo.JourneyReceivers` | A `DestinationAgent` must have at least a `PhoneNumber` or `Email` before assignment. |
| **`50009`** | `trg_JourneyReceivers_Rules` | `dbo.JourneyReceivers` | When `PickupChoice = 'ClientPickup'`, `ReceiverClientId` must match the booking's `ClientId`. |
| **`50010`** | `trg_MoccaeVisits_TaskSameCase` | `dbo.MoccaeVisits` | Linked `TaskId` must belong to the same `PostBookingId`. |
| **`50011`** | `trg_MoccaeVisitPets_PetBelongsToCase` | `dbo.MoccaeVisitPets` | Inspected `PetId` must belong to the visit's `PreBookingId`. |
| **`50012`** | `trg_FlightDayCheckIns_ModeRules` | `dbo.FlightDayCheckIns` | Blocked for `LandTransport`. `AirportAssistanceRequired`/`TaxiRequired` $\rightarrow$ `InCabin`/`ExcessBaggage`/`PrivateJet`; `CargoCheckInChoice` $\rightarrow$ `ManifestCargo`. |
| **`50013`** | `trg_AirportTransfers_Rules` | `dbo.AirportTransfers` | `CargoPetPickup` $\rightarrow$ `ManifestCargo`; `PassengerTaxi` $\rightarrow$ `InCabin`/`ExcessBaggage`/`PrivateJet`. |
| **`50014`** | `trg_AirportTransfers_Rules` | `dbo.AirportTransfers` | `DropOffAirportCode` must match the journey's UAE departure airport. |
| **`50015`** | `trg_AirportTransfers_Rules` | `dbo.AirportTransfers` | Linked `TaskId` must belong to the same `PostBookingId`. |
| **`50016`** | `trg_AirportTransferPets_PetOnJourney` | `dbo.AirportTransferPets` | Assigned `JourneyPetId` must belong to the transfer's `JourneyId`. |
| **`50017`** | `trg_LandTransportDetails_LandOnly` | `dbo.LandTransportDetails` | Allowed only for journeys where `TravelMode = 'LandTransport'`. |
| **`50018`** | `trg_DestinationHolidays_SuperAdminOnly` | `dbo.DestinationHolidays` | Only users with `Role` in `('Admin', 'SuperAdmin', 'Super Admin')` may insert destination holidays. |
| **`50100`** | `usp_CreatePreBooking` | *(Procedure)* | At least one pet is required in `@PetsJson`. |
| **`50101`** | `usp_ApproveIntake` | *(Procedure)* | Case not found or not currently in `PendingReview`. |
| **`50102`** | `usp_ConfirmDownPayment` | *(Procedure)* | Case not found or not currently in `AwaitingDownPayment`. |
| **`50103`** | `usp_AssignTask` | *(Procedure)* | Task not found or already in `InProgress` / `Completed` / `Reassigned`. |

---

## 9. Deployment, Verification & Developer Onboarding Guide

### 9.1 Script Execution Order
Execute the deployment scripts sequentially in SQL Server Management Studio (SSMS), Azure Data Studio, or `sqlcmd`:

1. `01_create_database_and_tables.sql` — Creates `SandyPawsCRM` and all 23 base tables with declarative constraints.
2. `02_views.sql` — Creates `dbo.fn_CaseReference` and all 11 operational/dashboard views.
3. `03_procedures_and_triggers.sql` — Creates all 13 business-rule triggers and 6 transactional stored procedures.
4. `04_indexes.sql` — *(Next step)* Creates non-clustered performance indexes on foreign keys, search keys, and status/date predicates.
5. `05_seed_data.sql` — *(Optional)* Populates initial master data and test cases.
6. `06_optional_confirmed_columns.sql` — *(Optional)* Applies confirmed post-review schema extensions.

### 9.2 Post-Deployment Verification Queries
Run the following smoke checks after executing Steps 1–3 to verify object integrity:

```sql
USE SandyPawsCRM;
GO

-- 1. Verify expected object counts (Expected: 23 Tables, 11 Views, 1 Function, 6 Procs, 13 Triggers)
SELECT 
    SUM(CASE WHEN type = 'U'  THEN 1 ELSE 0 END) AS UserTables,
    SUM(CASE WHEN type = 'V'  THEN 1 ELSE 0 END) AS Views,
    SUM(CASE WHEN type = 'FN' THEN 1 ELSE 0 END) AS ScalarFunctions,
    SUM(CASE WHEN type = 'P'  THEN 1 ELSE 0 END) AS StoredProcedures,
    SUM(CASE WHEN type = 'TR' THEN 1 ELSE 0 END) AS Triggers
FROM sys.objects
WHERE is_ms_shipped = 0;

-- 2. Verify no untrusted foreign keys or check constraints exist
SELECT name, parent_object_id, is_not_trusted
FROM sys.check_constraints WHERE is_not_trusted = 1
UNION ALL
SELECT name, parent_object_id, is_not_trusted
FROM sys.foreign_keys WHERE is_not_trusted = 1;
```

### 9.3 Architectural Notes & Known Assumptions for Engineering Team
* **Case Reference Derivation:** `PostBookings` intentionally avoids storing a redundant `CaseRef` string column to prevent sequence drift; `dbo.fn_CaseReference` computes `'SP-' + 4-digit zero-padded PostBookingId` consistently across all views and procedures.
* **Super Admin Role String (`trg_DestinationHolidays_SuperAdminOnly`):** Currently accepts `'Admin'`, `'SuperAdmin'`, or `'Super Admin'`. Standardize the exact role enum string in the Node.js authentication middleware and tighten the trigger list once confirmed.
* **Arrival Time Changes:** In `dbo.vw_NeedsAttention`, flight delays are surfaced via the latest `FlightLegStatusEvents` entry where `FlightStatus = 'Delayed'`. If explicit arrival-time revision tracking is added later, extend `FlightLegs` or `FlightLegStatusEvents` accordingly.