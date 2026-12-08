/*==============================================================================
  SandyPaws CRM  |  Step 1 of 6  |  Database and tables
  Target : Microsoft SQL Server 2019 or later (2016 SP1 works for CREATE OR ALTER)
  Source : "Users and Pre-Booking" schema (8 tables) and "Post-Booking" schema
           (15 tables) shared by Talat. Column names, types and nullability
           follow those documents exactly. Extra CHECK constraints only encode
           rules the documents state in words. Optional extras are NOT here;
           see 06_optional_confirmed_columns.sql.
  Run order: 01 tables, 02 views, 03 functions/procedures/triggers,
             04 indexes, 05 seed data (optional), 06 optional columns (optional)
==============================================================================*/
IF DB_ID(N'SandyPawsCRM') IS NULL
    CREATE DATABASE SandyPawsCRM;
GO
USE SandyPawsCRM;
GO
SET NOCOUNT ON;
GO

/*------------------------------------------------------------------------------
  PART A. USERS AND PRE-BOOKING (8 tables)
------------------------------------------------------------------------------*/

CREATE TABLE dbo.Users (
    UserId        INT IDENTITY(1,1) NOT NULL,
    FullName      NVARCHAR(150)     NOT NULL,
    Email         NVARCHAR(254)     NOT NULL,          -- unique login email
    PasswordHash  NVARCHAR(255)     NOT NULL,          -- store a bcrypt/Argon2 hash, never a password
    Department    NVARCHAR(100)     NULL,              -- optional for a system-wide administrator
    [Role]        NVARCHAR(50)      NOT NULL,          -- e.g. Admin, Supervisor, PRO, Staff
    CreatedAt     DATETIME2(3)      NOT NULL CONSTRAINT DF_Users_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_Users       PRIMARY KEY (UserId),
    CONSTRAINT UQ_Users_Email UNIQUE (Email)
);
GO

CREATE TABLE dbo.Clients (
    ClientId           INT IDENTITY(1,1) NOT NULL,
    ClientName         NVARCHAR(150)     NOT NULL,
    ClientAddress      NVARCHAR(500)     NOT NULL,
    ClientPhoneNumber  NVARCHAR(30)      NOT NULL,     -- including country code
    ClientEmail        NVARCHAR(254)     NOT NULL,
    CreatedByUserId    INT               NOT NULL,
    CreatedAt          DATETIME2(3)      NOT NULL CONSTRAINT DF_Clients_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_Clients PRIMARY KEY (ClientId),
    CONSTRAINT FK_Clients_CreatedBy FOREIGN KEY (CreatedByUserId) REFERENCES dbo.Users (UserId),
    CONSTRAINT CK_Clients_PhoneCountryCode CHECK (ClientPhoneNumber LIKE '+[0-9]%')
);
GO

CREATE TABLE dbo.Breeds (
    BreedId    INT IDENTITY(1,1) NOT NULL,
    PetType    NVARCHAR(50)      NOT NULL,
    BreedName  NVARCHAR(100)     NOT NULL,
    CreatedAt  DATETIME2(3)      NOT NULL CONSTRAINT DF_Breeds_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_Breeds PRIMARY KEY (BreedId),
    CONSTRAINT UQ_Breeds_PetType_BreedName UNIQUE (PetType, BreedName),
    -- Supports the composite FK on Pets so "breed must match pet type" is enforced by the database.
    CONSTRAINT UQ_Breeds_BreedId_PetType UNIQUE (BreedId, PetType)
);
GO

CREATE TABLE dbo.Vaccines (
    VaccineId    INT IDENTITY(1,1) NOT NULL,
    VaccineName  NVARCHAR(150)     NOT NULL,
    CreatedAt    DATETIME2(3)      NOT NULL CONSTRAINT DF_Vaccines_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_Vaccines PRIMARY KEY (VaccineId),
    CONSTRAINT UQ_Vaccines_VaccineName UNIQUE (VaccineName)
);
GO

CREATE TABLE dbo.BreedVaccines (
    BreedVaccineId  INT IDENTITY(1,1) NOT NULL,
    BreedId         INT               NOT NULL,
    VaccineId       INT               NOT NULL,
    CreatedAt       DATETIME2(3)      NOT NULL CONSTRAINT DF_BreedVaccines_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_BreedVaccines PRIMARY KEY (BreedVaccineId),
    CONSTRAINT FK_BreedVaccines_Breeds   FOREIGN KEY (BreedId)   REFERENCES dbo.Breeds (BreedId),
    CONSTRAINT FK_BreedVaccines_Vaccines FOREIGN KEY (VaccineId) REFERENCES dbo.Vaccines (VaccineId),
    CONSTRAINT UQ_BreedVaccines_Breed_Vaccine UNIQUE (BreedId, VaccineId)
);
GO

CREATE TABLE dbo.PreBookings (
    PreBookingId      INT IDENTITY(1,1) NOT NULL,
    ClientId          INT               NOT NULL,
    CreatedByUserId   INT               NOT NULL,
    NumberOfPets      INT               NOT NULL,      -- declared count; the Node.js API checks it against submitted pets
    MovementDirection VARCHAR(10)       NOT NULL,
    TravelMode        VARCHAR(25)       NOT NULL,      -- Post-Booking reads this value
    TravelPreferences NVARCHAR(1000)    NULL,
    CreatedAt         DATETIME2(3)      NOT NULL CONSTRAINT DF_PreBookings_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_PreBookings PRIMARY KEY (PreBookingId),
    CONSTRAINT FK_PreBookings_Clients   FOREIGN KEY (ClientId)        REFERENCES dbo.Clients (ClientId),
    CONSTRAINT FK_PreBookings_CreatedBy FOREIGN KEY (CreatedByUserId) REFERENCES dbo.Users (UserId),
    CONSTRAINT CK_PreBookings_NumberOfPets CHECK (NumberOfPets >= 1),
    CONSTRAINT CK_PreBookings_Direction    CHECK (MovementDirection IN ('Import','Export')),
    CONSTRAINT CK_PreBookings_TravelMode   CHECK (TravelMode IN ('InCabin','ExcessBaggage','ManifestCargo','PrivateJet','LandTransport'))
);
GO

CREATE TABLE dbo.Pets (
    PetId         INT IDENTITY(1,1) NOT NULL,
    PreBookingId  INT               NOT NULL,
    PetType       NVARCHAR(50)      NOT NULL,          -- such as dog or cat
    BreedId       INT               NULL,
    CreatedAt     DATETIME2(3)      NOT NULL CONSTRAINT DF_Pets_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_Pets PRIMARY KEY (PetId),
    CONSTRAINT FK_Pets_PreBookings FOREIGN KEY (PreBookingId) REFERENCES dbo.PreBookings (PreBookingId),
    -- Composite FK: when BreedId is set the breed must belong to this PetType.
    -- When BreedId is NULL, SQL Server skips the check, so a breed stays optional.
    CONSTRAINT FK_Pets_Breeds FOREIGN KEY (BreedId, PetType) REFERENCES dbo.Breeds (BreedId, PetType)
);
GO

CREATE TABLE dbo.PetVaccinations (
    PetVaccinationId  INT IDENTITY(1,1) NOT NULL,
    PetId             INT               NOT NULL,
    VaccineId         INT               NOT NULL,
    [Status]          NVARCHAR(20)      NOT NULL CONSTRAINT DF_PetVaccinations_Status DEFAULT 'Unconfirmed',
    CreatedAt         DATETIME2(3)      NOT NULL CONSTRAINT DF_PetVaccinations_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_PetVaccinations PRIMARY KEY (PetVaccinationId),
    CONSTRAINT FK_PetVaccinations_Pets     FOREIGN KEY (PetId)     REFERENCES dbo.Pets (PetId),
    CONSTRAINT FK_PetVaccinations_Vaccines FOREIGN KEY (VaccineId) REFERENCES dbo.Vaccines (VaccineId),
    CONSTRAINT UQ_PetVaccinations_Pet_Vaccine UNIQUE (PetId, VaccineId),
    CONSTRAINT CK_PetVaccinations_Status CHECK ([Status] IN ('Unconfirmed','Pending','Completed'))
);
GO

/*------------------------------------------------------------------------------
  PART B. POST-BOOKING (15 tables)
------------------------------------------------------------------------------*/

CREATE TABLE dbo.PostBookings (
    PostBookingId                 INT IDENTITY(1,1)  NOT NULL,
    PreBookingId                  INT                NOT NULL,
    WorkflowStatus                VARCHAR(30)        NOT NULL CONSTRAINT DF_PostBookings_Status DEFAULT 'PendingReview',
    ApprovedByUserId              INT                NULL,   -- intake approver
    ApprovedAt                    DATETIMEOFFSET(0)  NULL,
    DownPaymentConfirmedByUserId  INT                NULL,   -- Accounts staff member
    DownPaymentConfirmedAt        DATETIMEOFFSET(0)  NULL,
    CreatedAt                     DATETIME2(3)       NOT NULL CONSTRAINT DF_PostBookings_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_PostBookings PRIMARY KEY (PostBookingId),
    CONSTRAINT UQ_PostBookings_PreBookingId UNIQUE (PreBookingId),   -- one export case per pre-booking
    CONSTRAINT FK_PostBookings_PreBookings FOREIGN KEY (PreBookingId) REFERENCES dbo.PreBookings (PreBookingId),
    CONSTRAINT FK_PostBookings_ApprovedBy  FOREIGN KEY (ApprovedByUserId) REFERENCES dbo.Users (UserId),
    CONSTRAINT FK_PostBookings_DownPaymentBy FOREIGN KEY (DownPaymentConfirmedByUserId) REFERENCES dbo.Users (UserId),
    CONSTRAINT CK_PostBookings_Status CHECK (WorkflowStatus IN ('PendingReview','AwaitingDownPayment','OperationsActive')),
    -- Intake approval: user and time are saved together, and exist once the case leaves PendingReview.
    CONSTRAINT CK_PostBookings_Approval CHECK (
        (WorkflowStatus = 'PendingReview' AND ApprovedByUserId IS NULL AND ApprovedAt IS NULL)
     OR (WorkflowStatus <> 'PendingReview' AND ApprovedByUserId IS NOT NULL AND ApprovedAt IS NOT NULL)),
    -- "Confirm receipt and activate operations together."
    CONSTRAINT CK_PostBookings_DownPayment CHECK (
        (WorkflowStatus <> 'OperationsActive' AND DownPaymentConfirmedByUserId IS NULL AND DownPaymentConfirmedAt IS NULL)
     OR (WorkflowStatus = 'OperationsActive'  AND DownPaymentConfirmedByUserId IS NOT NULL AND DownPaymentConfirmedAt IS NOT NULL))
);
GO

CREATE TABLE dbo.PostBookingTasks (
    TaskId            INT IDENTITY(1,1)  NOT NULL,
    PostBookingId     INT                NOT NULL,
    TaskType          NVARCHAR(60)       NOT NULL,      -- intake review, payment confirmation, MOCCAE pickup, cargo check-in ...
    AssignedTeam      VARCHAR(30)        NOT NULL,
    AssignedToUserId  INT                NULL,          -- empty in the team queue; the PRO for field work
    AssignedAt        DATETIMEOFFSET(0)  NULL,
    StartedAt         DATETIMEOFFSET(0)  NULL,
    CompletedAt       DATETIMEOFFSET(0)  NULL,
    TaskStatus        VARCHAR(20)        NOT NULL CONSTRAINT DF_PostBookingTasks_Status DEFAULT 'Queued',
    CreatedAt         DATETIME2(3)       NOT NULL CONSTRAINT DF_PostBookingTasks_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_PostBookingTasks PRIMARY KEY (TaskId),
    CONSTRAINT FK_PostBookingTasks_PostBookings FOREIGN KEY (PostBookingId) REFERENCES dbo.PostBookings (PostBookingId),
    CONSTRAINT FK_PostBookingTasks_AssignedTo   FOREIGN KEY (AssignedToUserId) REFERENCES dbo.Users (UserId),
    CONSTRAINT CK_PostBookingTasks_Team   CHECK (AssignedTeam IN ('PostBooking','Accounts','InformationGathering','GroundLogistics')),
    CONSTRAINT CK_PostBookingTasks_Status CHECK (TaskStatus IN ('Queued','Assigned','InProgress','Completed','Reassigned')),
    CONSTRAINT CK_PostBookingTasks_QueueEmpty   CHECK (TaskStatus <> 'Queued' OR AssignedToUserId IS NULL),
    CONSTRAINT CK_PostBookingTasks_NeedsAssignee CHECK (TaskStatus = 'Queued' OR AssignedToUserId IS NOT NULL),
    CONSTRAINT CK_PostBookingTasks_AssignedAt   CHECK (AssignedToUserId IS NULL OR AssignedAt IS NOT NULL),
    CONSTRAINT CK_PostBookingTasks_Completed    CHECK (TaskStatus <> 'Completed' OR CompletedAt IS NOT NULL),
    CONSTRAINT CK_PostBookingTasks_TimeOrder    CHECK (CompletedAt IS NULL OR StartedAt IS NULL OR CompletedAt >= StartedAt)
);
GO

CREATE TABLE dbo.ExportJourneys (
    JourneyId                    INT IDENTITY(1,1) NOT NULL,
    PostBookingId                INT               NOT NULL,
    PlannedTravelMonth           TINYINT           NULL,   -- 1 to 12; save together with year or leave both empty
    PlannedTravelYear            SMALLINT          NULL,
    OriginAirportCode            CHAR(3)           NULL,   -- planned UAE departure airport (air travel)
    FinalDestinationAirportCode  CHAR(3)           NULL,
    DestinationCountryCode       CHAR(2)           NULL,   -- required for holiday lookup
    DestinationCity              NVARCHAR(100)     NULL,
    DestinationTimeZone          NVARCHAR(100)     NULL,   -- seed data uses Windows names, which SQL Server AT TIME ZONE expects
    PassengerTicketNumber        NVARCHAR(50)      NULL,   -- in-cabin and excess baggage
    AirWaybillNumber             NVARCHAR(50)      NULL,   -- manifest cargo and private jet
    CargoFlightType              VARCHAR(20)       NULL,   -- Commercial or NonCommercial (manifest cargo)
    LandVehicleType              NVARCHAR(50)      NULL,   -- road vehicle such as car or bus
    CreatedAt                    DATETIME2(3)      NOT NULL CONSTRAINT DF_ExportJourneys_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_ExportJourneys PRIMARY KEY (JourneyId),
    CONSTRAINT FK_ExportJourneys_PostBookings FOREIGN KEY (PostBookingId) REFERENCES dbo.PostBookings (PostBookingId),
    CONSTRAINT CK_ExportJourneys_MonthYear CHECK (
        (PlannedTravelMonth IS NULL AND PlannedTravelYear IS NULL)
     OR (PlannedTravelMonth IS NOT NULL AND PlannedTravelYear IS NOT NULL
         AND PlannedTravelMonth BETWEEN 1 AND 12 AND PlannedTravelYear BETWEEN 2000 AND 2100)),
    CONSTRAINT CK_ExportJourneys_Origin CHECK (OriginAirportCode IS NULL
        OR OriginAirportCode COLLATE Latin1_General_BIN2 LIKE '[A-Z][A-Z][A-Z]'),
    CONSTRAINT CK_ExportJourneys_FinalDest CHECK (FinalDestinationAirportCode IS NULL
        OR FinalDestinationAirportCode COLLATE Latin1_General_BIN2 LIKE '[A-Z][A-Z][A-Z]'),
    CONSTRAINT CK_ExportJourneys_Country CHECK (DestinationCountryCode IS NULL
        OR DestinationCountryCode COLLATE Latin1_General_BIN2 LIKE '[A-Z][A-Z]'),
    CONSTRAINT CK_ExportJourneys_CargoType CHECK (CargoFlightType IS NULL OR CargoFlightType IN ('Commercial','NonCommercial'))
);
GO

CREATE TABLE dbo.JourneyPets (
    JourneyPetId  INT IDENTITY(1,1) NOT NULL,
    JourneyId     INT               NOT NULL,
    PetId         INT               NOT NULL,
    CreatedAt     DATETIME2(3)      NOT NULL CONSTRAINT DF_JourneyPets_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_JourneyPets PRIMARY KEY (JourneyPetId),
    CONSTRAINT FK_JourneyPets_Journeys FOREIGN KEY (JourneyId) REFERENCES dbo.ExportJourneys (JourneyId),
    CONSTRAINT FK_JourneyPets_Pets     FOREIGN KEY (PetId)     REFERENCES dbo.Pets (PetId),
    CONSTRAINT UQ_JourneyPets_Journey_Pet UNIQUE (JourneyId, PetId)
);
GO

CREATE TABLE dbo.FlightLegs (
    FlightLegId            INT IDENTITY(1,1)  NOT NULL,
    JourneyId              INT                NOT NULL,
    LegNumber              SMALLINT           NOT NULL,
    CarrierName            NVARCHAR(100)      NULL,
    FlightNumber           NVARCHAR(30)       NULL,
    DepartureAirportCode   CHAR(3)            NOT NULL,
    ArrivalAirportCode     CHAR(3)            NOT NULL,
    ScheduledDepartureAt   DATETIMEOFFSET(0)  NULL,
    ScheduledArrivalAt     DATETIMEOFFSET(0)  NULL,
    CreatedAt              DATETIME2(3)       NOT NULL CONSTRAINT DF_FlightLegs_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_FlightLegs PRIMARY KEY (FlightLegId),
    CONSTRAINT FK_FlightLegs_Journeys FOREIGN KEY (JourneyId) REFERENCES dbo.ExportJourneys (JourneyId),
    CONSTRAINT UQ_FlightLegs_Journey_Leg UNIQUE (JourneyId, LegNumber),
    CONSTRAINT CK_FlightLegs_LegNumber CHECK (LegNumber >= 1),
    CONSTRAINT CK_FlightLegs_DepCode CHECK (DepartureAirportCode COLLATE Latin1_General_BIN2 LIKE '[A-Z][A-Z][A-Z]'),
    CONSTRAINT CK_FlightLegs_ArrCode CHECK (ArrivalAirportCode   COLLATE Latin1_General_BIN2 LIKE '[A-Z][A-Z][A-Z]'),
    CONSTRAINT CK_FlightLegs_DifferentAirports CHECK (DepartureAirportCode <> ArrivalAirportCode),
    CONSTRAINT CK_FlightLegs_TimeOrder CHECK (ScheduledDepartureAt IS NULL OR ScheduledArrivalAt IS NULL
        OR ScheduledArrivalAt > ScheduledDepartureAt)
);
GO

CREATE TABLE dbo.FlightLegStatusEvents (
    FlightLegStatusEventId  INT IDENTITY(1,1)  NOT NULL,
    FlightLegId             INT                NOT NULL,
    FlightStatus            VARCHAR(30)        NOT NULL,   -- examples: Scheduled, Delayed, Departed, Arrived, Cancelled (open list in the document)
    StatusAt                DATETIMEOFFSET(0)  NOT NULL,
    [Source]                VARCHAR(20)        NOT NULL,
    RecordedByUserId        INT                NULL,       -- required for manual updates
    CreatedAt               DATETIME2(3)       NOT NULL CONSTRAINT DF_FlightLegStatusEvents_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_FlightLegStatusEvents PRIMARY KEY (FlightLegStatusEventId),
    CONSTRAINT FK_FlightLegStatusEvents_Legs  FOREIGN KEY (FlightLegId)      REFERENCES dbo.FlightLegs (FlightLegId),
    CONSTRAINT FK_FlightLegStatusEvents_Users FOREIGN KEY (RecordedByUserId) REFERENCES dbo.Users (UserId),
    CONSTRAINT CK_FlightLegStatusEvents_Source CHECK ([Source] IN ('Operator','TrackingProvider')),
    CONSTRAINT CK_FlightLegStatusEvents_Manual CHECK ([Source] <> 'Operator' OR RecordedByUserId IS NOT NULL)
);
GO

CREATE TABLE dbo.DestinationAgents (
    AgentId      INT IDENTITY(1,1) NOT NULL,
    AgentName    NVARCHAR(150)     NOT NULL,
    CompanyName  NVARCHAR(150)     NULL,
    PhoneNumber  NVARCHAR(30)      NULL,
    Email        NVARCHAR(254)     NULL,
    CreatedAt    DATETIME2(3)      NOT NULL CONSTRAINT DF_DestinationAgents_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_DestinationAgents PRIMARY KEY (AgentId)
    -- "Require a phone number or email before assignment" is enforced by trg_JourneyReceivers_Rules.
);
GO

CREATE TABLE dbo.JourneyReceivers (
    JourneyReceiverId              INT IDENTITY(1,1)  NOT NULL,
    JourneyId                      INT                NOT NULL,
    PickupChoice                   VARCHAR(20)        NOT NULL,
    ReceiverClientId               INT                NULL,
    AgentId                        INT                NULL,
    AgentPickupStatus              VARCHAR(20)        NULL,   -- start agent pickup as Pending
    PickupResponseForArrivalAt     DATETIMEOFFSET(0)  NULL,
    AgentRespondedAt               DATETIMEOFFSET(0)  NULL,
    AgentResponseRecordedByUserId  INT                NULL,
    DepartureContactStatus         VARCHAR(20)        NULL,
    AgentNotifiedOfDepartureAt     DATETIMEOFFSET(0)  NULL,
    AvailabilityNotes              NVARCHAR(500)      NULL,
    CreatedAt                      DATETIME2(3)       NOT NULL CONSTRAINT DF_JourneyReceivers_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_JourneyReceivers PRIMARY KEY (JourneyReceiverId),
    CONSTRAINT UQ_JourneyReceivers_JourneyId UNIQUE (JourneyId),
    CONSTRAINT FK_JourneyReceivers_Journeys FOREIGN KEY (JourneyId)        REFERENCES dbo.ExportJourneys (JourneyId),
    CONSTRAINT FK_JourneyReceivers_Clients  FOREIGN KEY (ReceiverClientId) REFERENCES dbo.Clients (ClientId),
    CONSTRAINT FK_JourneyReceivers_Agents   FOREIGN KEY (AgentId)          REFERENCES dbo.DestinationAgents (AgentId),
    CONSTRAINT FK_JourneyReceivers_RecordedBy FOREIGN KEY (AgentResponseRecordedByUserId) REFERENCES dbo.Users (UserId),
    CONSTRAINT CK_JourneyReceivers_Choice CHECK (PickupChoice IN ('ClientPickup','AgentPickup')),
    CONSTRAINT CK_JourneyReceivers_AgentStatus CHECK (AgentPickupStatus IS NULL OR AgentPickupStatus IN ('Pending','Confirmed','Unavailable')),
    CONSTRAINT CK_JourneyReceivers_DepartureContact CHECK (DepartureContactStatus IS NULL OR DepartureContactStatus IN ('Pending','Confirmed','Unavailable')),
    CONSTRAINT CK_JourneyReceivers_ChoiceFields CHECK (
        (PickupChoice = 'ClientPickup' AND ReceiverClientId IS NOT NULL AND AgentId IS NULL)
     OR (PickupChoice = 'AgentPickup'  AND (AgentId IS NULL OR AgentPickupStatus IS NOT NULL))),
    CONSTRAINT CK_JourneyReceivers_Recorder CHECK (AgentRespondedAt IS NULL OR AgentResponseRecordedByUserId IS NOT NULL)
);
GO

CREATE TABLE dbo.MoccaeVisits (
    MoccaeVisitId             INT IDENTITY(1,1)  NOT NULL,
    PostBookingId             INT                NOT NULL,
    TaskId                    INT                NULL,   -- assign a PRO before taxi dispatch
    VisitArrangement          VARCHAR(25)        NOT NULL,
    ClientConfirmationStatus  VARCHAR(20)        NOT NULL CONSTRAINT DF_MoccaeVisits_Confirm DEFAULT 'Pending',
    ScheduledAt               DATETIMEOFFSET(0)  NULL,
    PickupAddress             NVARCHAR(500)      NULL,
    ReturnAddress             NVARCHAR(500)      NULL,
    ActualPetPickupAt         DATETIMEOFFSET(0)  NULL,
    ActualPetReturnedAt       DATETIMEOFFSET(0)  NULL,
    ClientArrivedAt           DATETIMEOFFSET(0)  NULL,
    ClientExitedAt            DATETIMEOFFSET(0)  NULL,
    CreatedAt                 DATETIME2(3)       NOT NULL CONSTRAINT DF_MoccaeVisits_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_MoccaeVisits PRIMARY KEY (MoccaeVisitId),
    CONSTRAINT FK_MoccaeVisits_PostBookings FOREIGN KEY (PostBookingId) REFERENCES dbo.PostBookings (PostBookingId),
    CONSTRAINT FK_MoccaeVisits_Tasks        FOREIGN KEY (TaskId)        REFERENCES dbo.PostBookingTasks (TaskId),
    CONSTRAINT CK_MoccaeVisits_Arrangement CHECK (VisitArrangement IN ('SandyPawsTaxi','ClientOfficeVisit')),
    CONSTRAINT CK_MoccaeVisits_Confirm     CHECK (ClientConfirmationStatus IN ('Pending','Confirmed','Declined')),
    -- Taxi service measures pickup to return; an office visit measures arrival to exit.
    CONSTRAINT CK_MoccaeVisits_TaxiFields   CHECK (VisitArrangement <> 'SandyPawsTaxi' OR (ClientArrivedAt IS NULL AND ClientExitedAt IS NULL)),
    CONSTRAINT CK_MoccaeVisits_OfficeFields CHECK (VisitArrangement <> 'ClientOfficeVisit' OR (ActualPetPickupAt IS NULL AND ActualPetReturnedAt IS NULL)),
    CONSTRAINT CK_MoccaeVisits_PickupNeedsPro CHECK (ActualPetPickupAt IS NULL OR TaskId IS NOT NULL),
    CONSTRAINT CK_MoccaeVisits_TaxiOrder   CHECK (ActualPetPickupAt IS NULL OR ActualPetReturnedAt IS NULL OR ActualPetReturnedAt >= ActualPetPickupAt),
    CONSTRAINT CK_MoccaeVisits_OfficeOrder CHECK (ClientArrivedAt IS NULL OR ClientExitedAt IS NULL OR ClientExitedAt >= ClientArrivedAt)
);
GO

CREATE TABLE dbo.MoccaeVisitPets (
    MoccaeVisitPetId       INT IDENTITY(1,1)  NOT NULL,
    MoccaeVisitId          INT                NOT NULL,
    PetId                  INT                NOT NULL,
    InspectionCompletedAt  DATETIMEOFFSET(0)  NULL,
    ApprovalStatus         VARCHAR(20)        NOT NULL CONSTRAINT DF_MoccaeVisitPets_Status DEFAULT 'Pending',
    DecisionAt             DATETIMEOFFSET(0)  NULL,
    Notes                  NVARCHAR(500)      NULL,
    CreatedAt              DATETIME2(3)       NOT NULL CONSTRAINT DF_MoccaeVisitPets_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_MoccaeVisitPets PRIMARY KEY (MoccaeVisitPetId),
    CONSTRAINT FK_MoccaeVisitPets_Visits FOREIGN KEY (MoccaeVisitId) REFERENCES dbo.MoccaeVisits (MoccaeVisitId),
    CONSTRAINT FK_MoccaeVisitPets_Pets   FOREIGN KEY (PetId)         REFERENCES dbo.Pets (PetId),
    CONSTRAINT UQ_MoccaeVisitPets_Visit_Pet UNIQUE (MoccaeVisitId, PetId),
    CONSTRAINT CK_MoccaeVisitPets_Status CHECK (ApprovalStatus IN ('Pending','Approved','NotApproved')),
    CONSTRAINT CK_MoccaeVisitPets_Decision CHECK (
        (ApprovalStatus = 'Pending' AND DecisionAt IS NULL)
     OR (ApprovalStatus IN ('Approved','NotApproved') AND DecisionAt IS NOT NULL))
);
GO

CREATE TABLE dbo.FlightDayCheckIns (
    FlightDayCheckInId        INT IDENTITY(1,1)  NOT NULL,
    JourneyId                 INT                NOT NULL,
    ClientConfirmationStatus  VARCHAR(20)        NOT NULL CONSTRAINT DF_FlightDayCheckIns_Confirm DEFAULT 'Pending',
    ClientConfirmedAt         DATETIMEOFFSET(0)  NULL,
    AirportAssistanceRequired BIT                NULL,   -- NULL unanswered, 0 no, 1 yes
    TaxiRequired              BIT                NULL,
    CargoCheckInChoice        VARCHAR(25)        NULL,   -- manifest cargo only
    CreatedAt                 DATETIME2(3)       NOT NULL CONSTRAINT DF_FlightDayCheckIns_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_FlightDayCheckIns PRIMARY KEY (FlightDayCheckInId),
    CONSTRAINT UQ_FlightDayCheckIns_JourneyId UNIQUE (JourneyId),
    CONSTRAINT FK_FlightDayCheckIns_Journeys FOREIGN KEY (JourneyId) REFERENCES dbo.ExportJourneys (JourneyId),
    CONSTRAINT CK_FlightDayCheckIns_Confirm CHECK (ClientConfirmationStatus IN ('Pending','Confirmed','Declined')),
    CONSTRAINT CK_FlightDayCheckIns_ConfirmedAt CHECK (ClientConfirmationStatus <> 'Confirmed' OR ClientConfirmedAt IS NOT NULL),
    CONSTRAINT CK_FlightDayCheckIns_CargoChoice CHECK (CargoCheckInChoice IS NULL OR CargoCheckInChoice IN ('SandyPawsPickup','ClientSelfCheckIn'))
);
GO

CREATE TABLE dbo.AirportTransfers (
    AirportTransferId   INT IDENTITY(1,1)  NOT NULL,
    FlightDayCheckInId  INT                NOT NULL,
    TransferType        VARCHAR(25)        NOT NULL,
    TaskId              INT                NULL,   -- assign a PRO before cargo dispatch
    ScheduledPickupAt   DATETIMEOFFSET(0)  NULL,   -- confirmed time required before dispatch
    PickupAddress       NVARCHAR(500)      NOT NULL,
    DropOffAirportCode  CHAR(3)            NOT NULL,
    DropOffTerminal     NVARCHAR(100)      NULL,
    TravellerCount      SMALLINT           NULL,
    LuggageCount        SMALLINT           NULL,   -- zero is valid
    CreatedAt           DATETIME2(3)       NOT NULL CONSTRAINT DF_AirportTransfers_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_AirportTransfers PRIMARY KEY (AirportTransferId),
    CONSTRAINT FK_AirportTransfers_CheckIns FOREIGN KEY (FlightDayCheckInId) REFERENCES dbo.FlightDayCheckIns (FlightDayCheckInId),
    CONSTRAINT FK_AirportTransfers_Tasks    FOREIGN KEY (TaskId)             REFERENCES dbo.PostBookingTasks (TaskId),
    CONSTRAINT CK_AirportTransfers_Type CHECK (TransferType IN ('PassengerTaxi','CargoPetPickup')),
    CONSTRAINT CK_AirportTransfers_Airport CHECK (DropOffAirportCode COLLATE Latin1_General_BIN2 LIKE '[A-Z][A-Z][A-Z]'),
    CONSTRAINT CK_AirportTransfers_Counts CHECK ((TravellerCount IS NULL OR TravellerCount >= 0) AND (LuggageCount IS NULL OR LuggageCount >= 0))
);
GO

CREATE TABLE dbo.AirportTransferPets (
    AirportTransferPetId  INT IDENTITY(1,1) NOT NULL,
    AirportTransferId     INT               NOT NULL,
    JourneyPetId          INT               NOT NULL,
    TravelCrateSize       NVARCHAR(100)     NULL,
    CreatedAt             DATETIME2(3)      NOT NULL CONSTRAINT DF_AirportTransferPets_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_AirportTransferPets PRIMARY KEY (AirportTransferPetId),
    CONSTRAINT FK_AirportTransferPets_Transfers  FOREIGN KEY (AirportTransferId) REFERENCES dbo.AirportTransfers (AirportTransferId),
    CONSTRAINT FK_AirportTransferPets_JourneyPets FOREIGN KEY (JourneyPetId)     REFERENCES dbo.JourneyPets (JourneyPetId),
    CONSTRAINT UQ_AirportTransferPets_Transfer_Pet UNIQUE (AirportTransferId, JourneyPetId)
);
GO

CREATE TABLE dbo.LandTransportDetails (
    LandTransportDetailId  INT IDENTITY(1,1)  NOT NULL,
    JourneyId              INT                NOT NULL,
    DepartureLocation      NVARCHAR(500)      NULL,
    ArrivalLocation        NVARCHAR(500)      NULL,
    ScheduledDepartureAt   DATETIMEOFFSET(0)  NULL,
    ScheduledArrivalAt     DATETIMEOFFSET(0)  NULL,
    CreatedAt              DATETIME2(3)       NOT NULL CONSTRAINT DF_LandTransportDetails_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_LandTransportDetails PRIMARY KEY (LandTransportDetailId),
    CONSTRAINT UQ_LandTransportDetails_JourneyId UNIQUE (JourneyId),
    CONSTRAINT FK_LandTransportDetails_Journeys FOREIGN KEY (JourneyId) REFERENCES dbo.ExportJourneys (JourneyId),
    CONSTRAINT CK_LandTransportDetails_TimeOrder CHECK (ScheduledDepartureAt IS NULL OR ScheduledArrivalAt IS NULL
        OR ScheduledArrivalAt >= ScheduledDepartureAt)
);
GO

CREATE TABLE dbo.DestinationHolidays (
    DestinationHolidayId  INT IDENTITY(1,1) NOT NULL,
    CountryCode           CHAR(2)           NOT NULL,
    RegionOrCity          NVARCHAR(100)     NULL,      -- empty for nationwide holidays
    LocalDate             DATE              NOT NULL,
    HolidayName           NVARCHAR(150)     NOT NULL,
    CreatedByUserId       INT               NOT NULL,  -- Super Admin who added the holiday
    CreatedAt             DATETIME2(3)      NOT NULL CONSTRAINT DF_DestinationHolidays_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_DestinationHolidays PRIMARY KEY (DestinationHolidayId),
    CONSTRAINT FK_DestinationHolidays_CreatedBy FOREIGN KEY (CreatedByUserId) REFERENCES dbo.Users (UserId),
    CONSTRAINT CK_DestinationHolidays_Country CHECK (CountryCode COLLATE Latin1_General_BIN2 LIKE '[A-Z][A-Z]'),
    -- Not in the document: stops the same holiday being entered twice (one NULL region is treated as equal).
    CONSTRAINT UQ_DestinationHolidays_Entry UNIQUE (CountryCode, RegionOrCity, LocalDate, HolidayName)
);
GO

PRINT 'Step 1 complete: 23 tables created.';
GO
