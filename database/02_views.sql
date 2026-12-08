/*==============================================================================
  SandyPaws CRM  |  Step 2 of 6  |  Views
  Dashboard, pipelines and checks, shaped after the dashboard wireframe
  (Needs Attention, Today and Upcoming, Month Planned Date TBD).
  Case reference: the schema has no case-number column, so the views derive
  it as 'SP-' + PostBookingId padded to 4 digits (see SCHEMA_NOTES.md).
==============================================================================*/
USE SandyPawsCRM;
GO

/*---- Case reference helper (needed by the views below) ----------------------*/
CREATE OR ALTER FUNCTION dbo.fn_CaseReference (@PostBookingId INT)
RETURNS VARCHAR(20)
AS
BEGIN
    RETURN CASE WHEN @PostBookingId IS NULL THEN NULL
                ELSE 'SP-' + RIGHT('0000' + CAST(@PostBookingId AS VARCHAR(10)), 4) END;
END;
GO

/*---- Shared context: each journey with its booking, client and travel mode --*/
CREATE OR ALTER VIEW dbo.vw_JourneyContext AS
SELECT  j.JourneyId,
        j.PostBookingId,
        pb.PreBookingId,
        p.ClientId,
        p.TravelMode,
        p.MovementDirection,
        j.OriginAirportCode,
        j.FinalDestinationAirportCode
FROM    dbo.ExportJourneys j
JOIN    dbo.PostBookings   pb ON pb.PostBookingId = j.PostBookingId
JOIN    dbo.PreBookings    p  ON p.PreBookingId   = pb.PreBookingId;
GO

/*---- First departure, last arrival and route for each journey ---------------*/
CREATE OR ALTER VIEW dbo.vw_JourneySchedule AS
SELECT  j.JourneyId,
        j.PostBookingId,
        c.TravelMode,
        COALESCE(fst.FirstDepartureAt, ltd.ScheduledDepartureAt) AS DepartureAt,
        COALESCE(lst.LastArrivalAt,    ltd.ScheduledArrivalAt)   AS ArrivalAt,
        COALESCE(j.OriginAirportCode, fst.FromAirport, ltd.DepartureLocation)                        AS RouteFrom,
        COALESCE(j.FinalDestinationAirportCode, lst.ToAirport, ltd.ArrivalLocation, j.DestinationCity) AS RouteTo,
        ISNULL(cnt.LegCount, 0) AS LegCount,
        j.PlannedTravelMonth,
        j.PlannedTravelYear,
        j.DestinationCountryCode,
        j.DestinationCity,
        j.DestinationTimeZone
FROM    dbo.ExportJourneys j
JOIN    dbo.vw_JourneyContext c ON c.JourneyId = j.JourneyId
LEFT JOIN dbo.LandTransportDetails ltd ON ltd.JourneyId = j.JourneyId
OUTER APPLY (SELECT TOP (1) f.DepartureAirportCode AS FromAirport, f.ScheduledDepartureAt AS FirstDepartureAt
             FROM dbo.FlightLegs f WHERE f.JourneyId = j.JourneyId ORDER BY f.LegNumber ASC)  fst
OUTER APPLY (SELECT TOP (1) f.ArrivalAirportCode   AS ToAirport,   f.ScheduledArrivalAt   AS LastArrivalAt
             FROM dbo.FlightLegs f WHERE f.JourneyId = j.JourneyId ORDER BY f.LegNumber DESC) lst
OUTER APPLY (SELECT COUNT(*) AS LegCount FROM dbo.FlightLegs f WHERE f.JourneyId = j.JourneyId) cnt;
GO

/*---- Latest reported status for every flight leg ----------------------------*/
CREATE OR ALTER VIEW dbo.vw_LatestFlightLegStatus AS
SELECT  l.FlightLegId, l.JourneyId, l.LegNumber, l.CarrierName, l.FlightNumber,
        l.DepartureAirportCode, l.ArrivalAirportCode,
        l.ScheduledDepartureAt, l.ScheduledArrivalAt,
        ev.FlightStatus AS LatestStatus, ev.StatusAt AS LatestStatusAt, ev.[Source] AS LatestSource
FROM    dbo.FlightLegs l
OUTER APPLY (SELECT TOP (1) e.FlightStatus, e.StatusAt, e.[Source]
             FROM dbo.FlightLegStatusEvents e
             WHERE e.FlightLegId = l.FlightLegId
             ORDER BY e.StatusAt DESC, e.FlightLegStatusEventId DESC) ev;
GO

/*---- One row per case, with client, pets and primary journey ----------------*/
CREATE OR ALTER VIEW dbo.vw_CaseOverview AS
SELECT  pb.PostBookingId,
        dbo.fn_CaseReference(pb.PostBookingId) AS CaseRef,
        pb.PreBookingId,
        pb.WorkflowStatus,
        cl.ClientId, cl.ClientName,
        p.MovementDirection, p.TravelMode, p.NumberOfPets,
        (SELECT COUNT(*) FROM dbo.Pets x WHERE x.PreBookingId = p.PreBookingId) AS PetCount,
        js.JourneyId, js.RouteFrom, js.RouteTo, js.DepartureAt, js.ArrivalAt,
        js.PlannedTravelMonth, js.PlannedTravelYear,
        pb.ApprovedAt, pb.DownPaymentConfirmedAt, pb.CreatedAt
FROM    dbo.PostBookings pb
JOIN    dbo.PreBookings  p  ON p.PreBookingId = pb.PreBookingId
JOIN    dbo.Clients      cl ON cl.ClientId    = p.ClientId
OUTER APPLY (SELECT TOP (1) s.* FROM dbo.vw_JourneySchedule s
             WHERE s.PostBookingId = pb.PostBookingId ORDER BY s.JourneyId) js;
GO

/*---- Pre-Booking pipeline: every request, whether handed over or not --------*/
CREATE OR ALTER VIEW dbo.vw_PreBookingPipeline AS
SELECT  p.PreBookingId,
        cl.ClientName,
        p.MovementDirection, p.TravelMode, p.TravelPreferences,
        p.NumberOfPets AS DeclaredPets,
        (SELECT COUNT(*) FROM dbo.Pets x WHERE x.PreBookingId = p.PreBookingId) AS SubmittedPets,
        (SELECT COUNT(*) FROM dbo.PetVaccinations v JOIN dbo.Pets x ON x.PetId = v.PetId
          WHERE x.PreBookingId = p.PreBookingId AND v.[Status] <> 'Completed') AS VaccinesOutstanding,
        u.FullName AS CreatedBy,
        p.CreatedAt,
        pb.PostBookingId,
        dbo.fn_CaseReference(pb.PostBookingId) AS CaseRef,
        CASE WHEN pb.PostBookingId IS NULL THEN 'NotHandedOver' ELSE pb.WorkflowStatus END AS PipelineStage
FROM    dbo.PreBookings p
JOIN    dbo.Clients cl ON cl.ClientId = p.ClientId
JOIN    dbo.Users   u  ON u.UserId    = p.CreatedByUserId
LEFT JOIN dbo.PostBookings pb ON pb.PreBookingId = p.PreBookingId;
GO

/*---- Post-Booking pipeline: status plus the open task and who owns it -------*/
CREATE OR ALTER VIEW dbo.vw_PostBookingPipeline AS
SELECT  o.PostBookingId, o.CaseRef, o.WorkflowStatus, o.ClientName, o.TravelMode,
        o.RouteFrom, o.RouteTo, o.DepartureAt, o.PetCount,
        t.TaskType AS OpenTaskType, t.AssignedTeam AS OwnerTeam, t.TaskStatus AS OpenTaskStatus,
        u.FullName AS AssignedTo
FROM    dbo.vw_CaseOverview o
OUTER APPLY (SELECT TOP (1) k.* FROM dbo.PostBookingTasks k
             WHERE k.PostBookingId = o.PostBookingId AND k.TaskStatus <> 'Completed'
             ORDER BY k.TaskId) t
LEFT JOIN dbo.Users u ON u.UserId = t.AssignedToUserId;
GO

/*---- Dashboard tiles (the three status counts; departures use the procedure) -*/
CREATE OR ALTER VIEW dbo.vw_DashboardMetrics AS
SELECT  SUM(CASE WHEN WorkflowStatus = 'PendingReview'       THEN 1 ELSE 0 END) AS PendingIntakeReview,
        SUM(CASE WHEN WorkflowStatus = 'AwaitingDownPayment' THEN 1 ELSE 0 END) AS AwaitingDownPayment,
        SUM(CASE WHEN WorkflowStatus = 'OperationsActive'    THEN 1 ELSE 0 END) AS ActiveExports
FROM    dbo.PostBookings;
GO

/*---- Needs Attention queue ---------------------------------------------------
  One row per issue. Derived only from data in the schema.
  NOTE: the wireframe line "Arrival time changed" has no column behind it; it
  appears here as "Flight delayed" when the latest status event is Delayed.
------------------------------------------------------------------------------*/
CREATE OR ALTER VIEW dbo.vw_NeedsAttention AS
-- 1. Cargo pickup without an assigned PRO
SELECT  pb.PostBookingId, dbo.fn_CaseReference(pb.PostBookingId) AS CaseRef,
        CONCAT(js.RouteFrom, N' -> ', js.RouteTo) AS Route,
        'CargoPickupUnassigned' AS IssueCode, N'Cargo pickup unassigned' AS Issue,
        tr.ScheduledPickupAt AS DetailAt, N'Assign a PRO' AS NextAction, N'Ground Logistics' AS OwnerTeam
FROM    dbo.AirportTransfers tr
JOIN    dbo.FlightDayCheckIns f ON f.FlightDayCheckInId = tr.FlightDayCheckInId
JOIN    dbo.ExportJourneys j    ON j.JourneyId = f.JourneyId
JOIN    dbo.PostBookings pb     ON pb.PostBookingId = j.PostBookingId
JOIN    dbo.vw_JourneySchedule js ON js.JourneyId = j.JourneyId
LEFT JOIN dbo.PostBookingTasks t ON t.TaskId = tr.TaskId
WHERE   tr.TransferType = 'CargoPetPickup'
  AND   (tr.TaskId IS NULL OR t.AssignedToUserId IS NULL)
UNION ALL
-- 2. MOCCAE approval pending for some pets of an active case
SELECT  o.PostBookingId, o.CaseRef, CONCAT(o.RouteFrom, N' -> ', o.RouteTo),
        'MoccaeApprovalPending', N'MOCCAE approval pending',
        o.DepartureAt, N'Review pet approval', N'Post-Booking'
FROM    dbo.vw_CaseOverview o
CROSS APPLY (SELECT COUNT(*) AS TotalPets FROM dbo.JourneyPets jp
             JOIN dbo.ExportJourneys j ON j.JourneyId = jp.JourneyId
             WHERE j.PostBookingId = o.PostBookingId) tp
CROSS APPLY (SELECT COUNT(DISTINCT vp.PetId) AS ApprovedPets FROM dbo.MoccaeVisitPets vp
             JOIN dbo.MoccaeVisits v ON v.MoccaeVisitId = vp.MoccaeVisitId
             WHERE v.PostBookingId = o.PostBookingId AND vp.ApprovalStatus = 'Approved') ap
WHERE   o.WorkflowStatus = 'OperationsActive' AND tp.TotalPets > 0 AND ap.ApprovedPets < tp.TotalPets
UNION ALL
-- 3. Flight or connecting flight delayed (latest event is Delayed)
SELECT  pb.PostBookingId, dbo.fn_CaseReference(pb.PostBookingId), CONCAT(js.RouteFrom, N' -> ', js.RouteTo),
        CASE WHEN ls.LegNumber > 1 THEN 'ConnectingFlightDelayed' ELSE 'FlightDelayed' END,
        CASE WHEN ls.LegNumber > 1 THEN N'Connecting flight delayed' ELSE N'Flight delayed' END,
        ls.ScheduledArrivalAt, N'Review affected flight leg', N'Post-Booking'
FROM    dbo.vw_LatestFlightLegStatus ls
JOIN    dbo.ExportJourneys j ON j.JourneyId = ls.JourneyId
JOIN    dbo.PostBookings pb  ON pb.PostBookingId = j.PostBookingId
JOIN    dbo.vw_JourneySchedule js ON js.JourneyId = j.JourneyId
WHERE   ls.LatestStatus = 'Delayed'
UNION ALL
-- 4. Agent pickup not yet confirmed on an active case
SELECT  pb.PostBookingId, dbo.fn_CaseReference(pb.PostBookingId), CONCAT(js.RouteFrom, N' -> ', js.RouteTo),
        'AgentPickupUnconfirmed', N'Agent pickup not confirmed',
        js.ArrivalAt, N'Reconfirm agent pickup', N'Post-Booking'
FROM    dbo.JourneyReceivers r
JOIN    dbo.ExportJourneys j ON j.JourneyId = r.JourneyId
JOIN    dbo.PostBookings pb  ON pb.PostBookingId = j.PostBookingId
JOIN    dbo.vw_JourneySchedule js ON js.JourneyId = j.JourneyId
WHERE   pb.WorkflowStatus = 'OperationsActive' AND r.PickupChoice = 'AgentPickup' AND r.AgentPickupStatus = 'Pending'
UNION ALL
-- 5. Down payment pending
SELECT  o.PostBookingId, o.CaseRef, CONCAT(o.RouteFrom, N' -> ', o.RouteTo),
        'DownPaymentPending', N'Down payment pending', NULL, N'Confirm down payment', N'Accounts'
FROM    dbo.vw_CaseOverview o WHERE o.WorkflowStatus = 'AwaitingDownPayment'
UNION ALL
-- 6. New intake waiting for review
SELECT  o.PostBookingId, o.CaseRef, CONCAT(o.RouteFrom, N' -> ', o.RouteTo),
        'NewIntakeSubmitted', N'New intake submitted', o.CreatedAt, N'Review intake', N'Post-Booking'
FROM    dbo.vw_CaseOverview o WHERE o.WorkflowStatus = 'PendingReview';
GO

/*---- Today and Upcoming: events, each carrying its own local time -----------*/
CREATE OR ALTER VIEW dbo.vw_TodayAndUpcoming AS
SELECT  v.PostBookingId, dbo.fn_CaseReference(v.PostBookingId) AS CaseRef,
        N'MOCCAE appointment' AS EventType, v.ScheduledAt AS EventAt,
        CASE WHEN u.UserId IS NULL THEN N'PRO unassigned' ELSE CONCAT(N'Assigned to ', u.FullName) END AS Detail
FROM    dbo.MoccaeVisits v
LEFT JOIN dbo.PostBookingTasks t ON t.TaskId = v.TaskId
LEFT JOIN dbo.Users u ON u.UserId = t.AssignedToUserId
WHERE   v.ScheduledAt IS NOT NULL
UNION ALL
SELECT  j.PostBookingId, dbo.fn_CaseReference(j.PostBookingId),
        CASE WHEN a.TransferType = 'CargoPetPickup' THEN N'Cargo pickup' ELSE N'Airport taxi' END,
        a.ScheduledPickupAt,
        CASE WHEN u.UserId IS NULL THEN N'PRO unassigned' ELSE CONCAT(N'Assigned to ', u.FullName) END
FROM    dbo.AirportTransfers a
JOIN    dbo.FlightDayCheckIns f ON f.FlightDayCheckInId = a.FlightDayCheckInId
JOIN    dbo.ExportJourneys j ON j.JourneyId = f.JourneyId
LEFT JOIN dbo.PostBookingTasks t ON t.TaskId = a.TaskId
LEFT JOIN dbo.Users u ON u.UserId = t.AssignedToUserId
WHERE   a.ScheduledPickupAt IS NOT NULL
UNION ALL
SELECT  j.PostBookingId, dbo.fn_CaseReference(j.PostBookingId),
        N'Flight departure', l.ScheduledDepartureAt,
        CONCAT(l.DepartureAirportCode, N' -> ', l.ArrivalAirportCode, N' ', ISNULL(l.FlightNumber, N''))
FROM    dbo.FlightLegs l JOIN dbo.ExportJourneys j ON j.JourneyId = l.JourneyId
WHERE   l.ScheduledDepartureAt IS NOT NULL
UNION ALL
SELECT  j.PostBookingId, dbo.fn_CaseReference(j.PostBookingId),
        N'Flight arrival', l.ScheduledArrivalAt,
        CONCAT(l.DepartureAirportCode, N' -> ', l.ArrivalAirportCode, N' ', ISNULL(l.FlightNumber, N''))
FROM    dbo.FlightLegs l JOIN dbo.ExportJourneys j ON j.JourneyId = l.JourneyId
WHERE   l.ScheduledArrivalAt IS NOT NULL;
GO

/*---- Month Planned, Date TBD (journeys with a month but no scheduled date) --*/
CREATE OR ALTER VIEW dbo.vw_MonthPlannedDateTbd AS
SELECT  o.PostBookingId, o.CaseRef, o.PetCount, o.TravelMode,
        CONCAT(o.RouteFrom, N' -> ', o.RouteTo) AS Route,
        js.PlannedTravelMonth, js.PlannedTravelYear,
        DATENAME(MONTH, DATEFROMPARTS(js.PlannedTravelYear, js.PlannedTravelMonth, 1)) + N' ' + CAST(js.PlannedTravelYear AS NVARCHAR(4)) AS TravelMonthLabel,
        o.WorkflowStatus
FROM    dbo.vw_CaseOverview o
JOIN    dbo.vw_JourneySchedule js ON js.JourneyId = o.JourneyId
WHERE   js.PlannedTravelMonth IS NOT NULL AND js.DepartureAt IS NULL;
GO

/*---- Route check: first departure and last arrival must match the journey --*/
CREATE OR ALTER VIEW dbo.vw_JourneyRouteChecks AS
SELECT  j.JourneyId, dbo.fn_CaseReference(j.PostBookingId) AS CaseRef,
        j.OriginAirportCode, fst.DepartureAirportCode AS FirstLegDeparture,
        j.FinalDestinationAirportCode, lst.ArrivalAirportCode AS LastLegArrival,
        CASE WHEN fst.FlightLegId IS NULL THEN 'NoLegs'
             WHEN j.OriginAirportCode IS NOT NULL AND j.OriginAirportCode <> fst.DepartureAirportCode THEN 'FirstDepartureMismatch'
             WHEN j.FinalDestinationAirportCode IS NOT NULL AND j.FinalDestinationAirportCode <> lst.ArrivalAirportCode THEN 'LastArrivalMismatch'
             WHEN gaps.BrokenLinks > 0 THEN 'ConnectionAirportMismatch'
             ELSE 'OK' END AS RouteCheck
FROM    dbo.ExportJourneys j
OUTER APPLY (SELECT TOP (1) f.* FROM dbo.FlightLegs f WHERE f.JourneyId = j.JourneyId ORDER BY f.LegNumber ASC)  fst
OUTER APPLY (SELECT TOP (1) f.* FROM dbo.FlightLegs f WHERE f.JourneyId = j.JourneyId ORDER BY f.LegNumber DESC) lst
OUTER APPLY (SELECT COUNT(*) AS BrokenLinks
             FROM dbo.FlightLegs a JOIN dbo.FlightLegs b ON b.JourneyId = a.JourneyId AND b.LegNumber = a.LegNumber + 1
             WHERE a.JourneyId = j.JourneyId AND a.ArrivalAirportCode <> b.DepartureAirportCode) gaps;
GO

PRINT 'Step 2 complete: views created.';
GO
