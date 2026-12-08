/*==============================================================================
  SandyPaws CRM  |  Step 3 of 6  |  Triggers and stored procedures
  Part A  Triggers: business rules the schema documents state in words but a
          plain CHECK or FK cannot enforce (they need another table).
  Part B  Procedures: workflow steps and the dashboard read.
  Error numbers: 50001-50099 triggers, 50100-50199 procedures.
  The Node.js API should still validate input; these are the last line of defence.
==============================================================================*/
USE SandyPawsCRM;
GO

/*==============================================================================
  PART A. TRIGGERS
==============================================================================*/

-- Post-Booking is export only. Pre-booking mode/direction cannot change once journeys exist.
CREATE OR ALTER TRIGGER dbo.trg_PostBookings_ExportOnly ON dbo.PostBookings
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.PreBookings p ON p.PreBookingId = i.PreBookingId
               WHERE p.MovementDirection <> 'Export')
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50001, 'Post-Booking accepts Export pre-bookings only.', 1;
    END
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_PreBookings_LockAfterJourney ON dbo.PreBookings
AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF (UPDATE(TravelMode) OR UPDATE(MovementDirection))
       AND EXISTS (SELECT 1 FROM inserted i JOIN deleted d ON d.PreBookingId = i.PreBookingId
                   JOIN dbo.PostBookings pb ON pb.PreBookingId = i.PreBookingId
                   JOIN dbo.ExportJourneys j ON j.PostBookingId = pb.PostBookingId
                   WHERE i.TravelMode <> d.TravelMode OR i.MovementDirection <> d.MovementDirection)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50002, 'Travel mode and movement direction cannot change after journeys exist.', 1;
    END
END;
GO

-- Journey fields must fit the pre-booking's travel mode and UAE airport rules.
CREATE OR ALTER TRIGGER dbo.trg_ExportJourneys_ModeRules ON dbo.ExportJourneys
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.vw_JourneyContext c ON c.JourneyId = i.JourneyId
               WHERE (i.PassengerTicketNumber IS NOT NULL AND c.TravelMode NOT IN ('InCabin','ExcessBaggage'))
                  OR (i.CargoFlightType       IS NOT NULL AND c.TravelMode <> 'ManifestCargo')
                  OR (i.AirWaybillNumber      IS NOT NULL AND c.TravelMode NOT IN ('ManifestCargo','PrivateJet'))
                  OR (i.LandVehicleType       IS NOT NULL AND c.TravelMode <> 'LandTransport')
                  OR ((i.OriginAirportCode IS NOT NULL OR i.FinalDestinationAirportCode IS NOT NULL) AND c.TravelMode = 'LandTransport'))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50003, 'Journey fields do not match the travel mode (ticket: in-cabin/excess baggage; AWB: cargo/private jet; cargo type: cargo; vehicle and no airports: land).', 1;
    END
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.vw_JourneyContext c ON c.JourneyId = i.JourneyId
               WHERE i.OriginAirportCode IS NOT NULL
                 AND NOT (i.OriginAirportCode IN ('DXB','AUH','DWC')
                          OR (i.OriginAirportCode = 'SHJ' AND c.TravelMode <> 'PrivateJet')))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50004, 'UAE departure airport must be DXB, AUH, DWC or SHJ (private jet: DXB, AUH or DWC).', 1;
    END
END;
GO

-- A pet may only travel on a journey of its own pre-booking.
CREATE OR ALTER TRIGGER dbo.trg_JourneyPets_PetBelongsToBooking ON dbo.JourneyPets
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.vw_JourneyContext c ON c.JourneyId = i.JourneyId
               JOIN dbo.Pets p ON p.PetId = i.PetId WHERE p.PreBookingId <> c.PreBookingId)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50005, 'The pet does not belong to this journey''s pre-booking.', 1;
    END
END;
GO

-- Flight legs: air journeys only; first leg leaves from a valid UAE airport matching the journey.
CREATE OR ALTER TRIGGER dbo.trg_FlightLegs_Rules ON dbo.FlightLegs
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.vw_JourneyContext c ON c.JourneyId = i.JourneyId
               WHERE c.TravelMode = 'LandTransport')
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50006, 'Flight legs are for air journeys only.', 1;
    END
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.vw_JourneyContext c ON c.JourneyId = i.JourneyId
               WHERE i.LegNumber = 1
                 AND (NOT (i.DepartureAirportCode IN ('DXB','AUH','DWC')
                           OR (i.DepartureAirportCode = 'SHJ' AND c.TravelMode <> 'PrivateJet'))
                      OR (c.OriginAirportCode IS NOT NULL AND i.DepartureAirportCode <> c.OriginAirportCode)))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50007, 'Leg 1 must depart from an allowed UAE airport and match the journey''s planned origin.', 1;
    END
END;
GO

-- Receivers: agent needs a phone or email; client pickup must name the booking client.
CREATE OR ALTER TRIGGER dbo.trg_JourneyReceivers_Rules ON dbo.JourneyReceivers
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.DestinationAgents a ON a.AgentId = i.AgentId
               WHERE a.PhoneNumber IS NULL AND a.Email IS NULL)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50008, 'An agent needs a phone number or email before assignment.', 1;
    END
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.vw_JourneyContext c ON c.JourneyId = i.JourneyId
               WHERE i.PickupChoice = 'ClientPickup' AND i.ReceiverClientId <> c.ClientId)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50009, 'For client pickup, the receiver must be the booking client.', 1;
    END
END;
GO

-- MOCCAE: the task and pets must belong to the same case.
CREATE OR ALTER TRIGGER dbo.trg_MoccaeVisits_TaskSameCase ON dbo.MoccaeVisits
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.PostBookingTasks t ON t.TaskId = i.TaskId
               WHERE t.PostBookingId <> i.PostBookingId)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50010, 'The task belongs to a different case.', 1;
    END
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_MoccaeVisitPets_PetBelongsToCase ON dbo.MoccaeVisitPets
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i
               JOIN dbo.MoccaeVisits v ON v.MoccaeVisitId = i.MoccaeVisitId
               JOIN dbo.PostBookings pb ON pb.PostBookingId = v.PostBookingId
               JOIN dbo.Pets p ON p.PetId = i.PetId
               WHERE p.PreBookingId <> pb.PreBookingId)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50011, 'The pet does not belong to this visit''s case.', 1;
    END
END;
GO

-- Flight-day check-in: air journeys only; each field applies to specific travel modes.
CREATE OR ALTER TRIGGER dbo.trg_FlightDayCheckIns_ModeRules ON dbo.FlightDayCheckIns
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.vw_JourneyContext c ON c.JourneyId = i.JourneyId
               WHERE c.TravelMode = 'LandTransport'
                  OR ((i.AirportAssistanceRequired IS NOT NULL OR i.TaxiRequired IS NOT NULL)
                      AND c.TravelMode NOT IN ('InCabin','ExcessBaggage','PrivateJet'))
                  OR (i.CargoCheckInChoice IS NOT NULL AND c.TravelMode <> 'ManifestCargo'))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50012, 'Check-in fields do not match the travel mode (assistance/taxi: in-cabin, excess baggage, private jet; cargo choice: manifest cargo).', 1;
    END
END;
GO

-- Airport transfers: type fits the mode, drop-off matches the UAE departure airport, task is in the same case.
CREATE OR ALTER TRIGGER dbo.trg_AirportTransfers_Rules ON dbo.AirportTransfers
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i
               JOIN dbo.FlightDayCheckIns f ON f.FlightDayCheckInId = i.FlightDayCheckInId
               JOIN dbo.vw_JourneyContext c ON c.JourneyId = f.JourneyId
               WHERE (i.TransferType = 'CargoPetPickup' AND c.TravelMode <> 'ManifestCargo')
                  OR (i.TransferType = 'PassengerTaxi'  AND c.TravelMode NOT IN ('InCabin','ExcessBaggage','PrivateJet')))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50013, 'Transfer type does not match the travel mode (cargo pickup: manifest cargo; passenger taxi: in-cabin, excess baggage, private jet).', 1;
    END
    IF EXISTS (SELECT 1 FROM inserted i
               JOIN dbo.FlightDayCheckIns f ON f.FlightDayCheckInId = i.FlightDayCheckInId
               JOIN dbo.vw_JourneyContext c ON c.JourneyId = f.JourneyId
               OUTER APPLY (SELECT TOP (1) l.DepartureAirportCode FROM dbo.FlightLegs l
                            WHERE l.JourneyId = f.JourneyId ORDER BY l.LegNumber) fl
               WHERE COALESCE(c.OriginAirportCode, fl.DepartureAirportCode) IS NOT NULL
                 AND i.DropOffAirportCode <> COALESCE(c.OriginAirportCode, fl.DepartureAirportCode))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50014, 'Drop-off airport must match the journey''s UAE departure airport.', 1;
    END
    IF EXISTS (SELECT 1 FROM inserted i
               JOIN dbo.FlightDayCheckIns f ON f.FlightDayCheckInId = i.FlightDayCheckInId
               JOIN dbo.ExportJourneys j ON j.JourneyId = f.JourneyId
               JOIN dbo.PostBookingTasks t ON t.TaskId = i.TaskId
               WHERE t.PostBookingId <> j.PostBookingId)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50015, 'The task belongs to a different case.', 1;
    END
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_AirportTransferPets_PetOnJourney ON dbo.AirportTransferPets
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i
               JOIN dbo.AirportTransfers t ON t.AirportTransferId = i.AirportTransferId
               JOIN dbo.FlightDayCheckIns f ON f.FlightDayCheckInId = t.FlightDayCheckInId
               JOIN dbo.JourneyPets jp ON jp.JourneyPetId = i.JourneyPetId
               WHERE jp.JourneyId <> f.JourneyId)
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50016, 'The pet is not on this transfer''s journey.', 1;
    END
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_LandTransportDetails_LandOnly ON dbo.LandTransportDetails
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.vw_JourneyContext c ON c.JourneyId = i.JourneyId
               WHERE c.TravelMode <> 'LandTransport')
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50017, 'Land transport details are for land-transport journeys only.', 1;
    END
END;
GO

-- Holidays are added by the Super Admin only.
-- ASSUMPTION: Users.Role holds 'Admin', 'SuperAdmin' or 'Super Admin' for that person. Confirm with Talat.
CREATE OR ALTER TRIGGER dbo.trg_DestinationHolidays_SuperAdminOnly ON dbo.DestinationHolidays
AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.Users u ON u.UserId = i.CreatedByUserId
               WHERE u.[Role] NOT IN (N'Admin', N'SuperAdmin', N'Super Admin'))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50018, 'Only the Super Admin can add destination holidays.', 1;
    END
END;
GO

/*==============================================================================
  PART B. STORED PROCEDURES
==============================================================================*/

-- Saves a pre-booking with its pets and default vaccine checklist. For Export it also
-- creates the linked Post-Booking (per the 24 Nov meeting: saving creates a copy).
-- @PetsJson example: [{"petType":"dog","breedId":1},{"petType":"cat","breedId":null}]
CREATE OR ALTER PROCEDURE dbo.usp_CreatePreBooking
    @ClientId           INT,
    @CreatedByUserId    INT,
    @MovementDirection  VARCHAR(10),
    @TravelMode         VARCHAR(25),
    @TravelPreferences  NVARCHAR(1000) = NULL,
    @PetsJson           NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @PetCount INT = (SELECT COUNT(*) FROM OPENJSON(@PetsJson));
    IF @PetCount < 1 THROW 50100, 'At least one pet is required.', 1;

    BEGIN TRANSACTION;
    INSERT INTO dbo.PreBookings (ClientId, CreatedByUserId, NumberOfPets, MovementDirection, TravelMode, TravelPreferences)
    VALUES (@ClientId, @CreatedByUserId, @PetCount, @MovementDirection, @TravelMode, @TravelPreferences);
    DECLARE @PreBookingId INT = SCOPE_IDENTITY();

    INSERT INTO dbo.Pets (PreBookingId, PetType, BreedId)
    SELECT @PreBookingId, j.petType, j.breedId
    FROM OPENJSON(@PetsJson) WITH (petType NVARCHAR(50) '$.petType', breedId INT '$.breedId') j;

    INSERT INTO dbo.PetVaccinations (PetId, VaccineId)
    SELECT p.PetId, bv.VaccineId
    FROM dbo.Pets p JOIN dbo.BreedVaccines bv ON bv.BreedId = p.BreedId
    WHERE p.PreBookingId = @PreBookingId;

    DECLARE @PostBookingId INT = NULL;
    IF @MovementDirection = 'Export'
    BEGIN
        INSERT INTO dbo.PostBookings (PreBookingId) VALUES (@PreBookingId);
        SET @PostBookingId = SCOPE_IDENTITY();
        INSERT INTO dbo.PostBookingTasks (PostBookingId, TaskType, AssignedTeam)
        VALUES (@PostBookingId, N'Intake review', 'PostBooking');
    END
    COMMIT TRANSACTION;

    SELECT @PreBookingId AS PreBookingId, @PostBookingId AS PostBookingId,
           dbo.fn_CaseReference(@PostBookingId) AS CaseRef;
END;
GO

-- Post-Booking approves intake; an Accounts payment task is queued.
CREATE OR ALTER PROCEDURE dbo.usp_ApproveIntake
    @PostBookingId INT, @ApprovedByUserId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRANSACTION;
    UPDATE dbo.PostBookings
       SET WorkflowStatus = 'AwaitingDownPayment',
           ApprovedByUserId = @ApprovedByUserId,
           ApprovedAt = CAST(SYSDATETIMEOFFSET() AS DATETIMEOFFSET(0))
     WHERE PostBookingId = @PostBookingId AND WorkflowStatus = 'PendingReview';
    IF @@ROWCOUNT = 0 THROW 50101, 'Case not found or not in PendingReview.', 1;

    UPDATE dbo.PostBookingTasks
       SET TaskStatus = 'Completed',
           AssignedToUserId = ISNULL(AssignedToUserId, @ApprovedByUserId),
           AssignedAt = ISNULL(AssignedAt, CAST(SYSDATETIMEOFFSET() AS DATETIMEOFFSET(0))),
           CompletedAt = CAST(SYSDATETIMEOFFSET() AS DATETIMEOFFSET(0))
     WHERE PostBookingId = @PostBookingId AND TaskType = N'Intake review' AND TaskStatus <> 'Completed';

    INSERT INTO dbo.PostBookingTasks (PostBookingId, TaskType, AssignedTeam)
    VALUES (@PostBookingId, N'Payment confirmation', 'Accounts');
    COMMIT TRANSACTION;
END;
GO

-- Accounts confirms the down payment; operations become active together.
CREATE OR ALTER PROCEDURE dbo.usp_ConfirmDownPayment
    @PostBookingId INT, @ConfirmedByUserId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRANSACTION;
    UPDATE dbo.PostBookings
       SET WorkflowStatus = 'OperationsActive',
           DownPaymentConfirmedByUserId = @ConfirmedByUserId,
           DownPaymentConfirmedAt = CAST(SYSDATETIMEOFFSET() AS DATETIMEOFFSET(0))
     WHERE PostBookingId = @PostBookingId AND WorkflowStatus = 'AwaitingDownPayment';
    IF @@ROWCOUNT = 0 THROW 50102, 'Case not found or not awaiting down payment.', 1;

    UPDATE dbo.PostBookingTasks
       SET TaskStatus = 'Completed',
           AssignedToUserId = @ConfirmedByUserId,
           AssignedAt = ISNULL(AssignedAt, CAST(SYSDATETIMEOFFSET() AS DATETIMEOFFSET(0))),
           StartedAt = ISNULL(StartedAt, CAST(SYSDATETIMEOFFSET() AS DATETIMEOFFSET(0))),
           CompletedAt = CAST(SYSDATETIMEOFFSET() AS DATETIMEOFFSET(0))
     WHERE PostBookingId = @PostBookingId AND TaskType = N'Payment confirmation' AND TaskStatus <> 'Completed';
    COMMIT TRANSACTION;
END;
GO

-- Assigns a queued or assigned task to a user (for example a PRO).
CREATE OR ALTER PROCEDURE dbo.usp_AssignTask
    @TaskId INT, @AssignedToUserId INT
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.PostBookingTasks
       SET AssignedToUserId = @AssignedToUserId,
           AssignedAt = CAST(SYSDATETIMEOFFSET() AS DATETIMEOFFSET(0)),
           TaskStatus = 'Assigned'
     WHERE TaskId = @TaskId AND TaskStatus IN ('Queued','Assigned');
    IF @@ROWCOUNT = 0 THROW 50103, 'Task not found or already started.', 1;
END;
GO

-- Records a flight status update (manual or from a tracking provider).
CREATE OR ALTER PROCEDURE dbo.usp_AddFlightLegStatus
    @FlightLegId INT, @FlightStatus VARCHAR(30), @StatusAt DATETIMEOFFSET(0),
    @Source VARCHAR(20), @RecordedByUserId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.FlightLegStatusEvents (FlightLegId, FlightStatus, StatusAt, [Source], RecordedByUserId)
    VALUES (@FlightLegId, @FlightStatus, @StatusAt, @Source, @RecordedByUserId);
END;
GO

-- Dashboard read: four result sets matching the wireframe. @AsOf lets you replay a date.
CREATE OR ALTER PROCEDURE dbo.usp_GetDashboard
    @AsOf DATETIMEOFFSET(0) = NULL, @UpcomingDays INT = 7
AS
BEGIN
    SET NOCOUNT ON;
    SET @AsOf = ISNULL(@AsOf, CAST(SYSDATETIMEOFFSET() AS DATETIMEOFFSET(0)));

    -- 1. Tiles
    SELECT m.PendingIntakeReview, m.AwaitingDownPayment, m.ActiveExports,
           (SELECT COUNT(DISTINCT s.JourneyId) FROM dbo.vw_JourneySchedule s
             WHERE s.DepartureAt >= @AsOf AND s.DepartureAt < DATEADD(DAY, @UpcomingDays, @AsOf)) AS DeparturesNextDays
    FROM dbo.vw_DashboardMetrics m;

    -- 2. Needs Attention
    SELECT * FROM dbo.vw_NeedsAttention ORDER BY DetailAt, CaseRef;

    -- 3. Today and Upcoming (event times stay in their own offsets)
    SELECT *, CAST(EventAt AS TIME(0)) AS LocalTime, DATENAME(TZOFFSET, EventAt) AS UtcOffset
    FROM dbo.vw_TodayAndUpcoming
    WHERE EventAt >= CAST(CAST(@AsOf AS DATE) AS DATETIMEOFFSET(0))
      AND EventAt <  DATEADD(DAY, @UpcomingDays, CAST(CAST(@AsOf AS DATE) AS DATETIMEOFFSET(0)))
    ORDER BY EventAt;

    -- 4. Month Planned, Date TBD
    SELECT * FROM dbo.vw_MonthPlannedDateTbd ORDER BY PlannedTravelYear, PlannedTravelMonth, CaseRef;
END;
GO

PRINT 'Step 3 complete: triggers and procedures created.';
GO
