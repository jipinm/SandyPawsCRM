USE `SandyPawsCRM`;

DROP FUNCTION IF EXISTS `fn_CaseReference`;
DELIMITER //
CREATE FUNCTION `fn_CaseReference`(`PostBookingId` INT)
RETURNS VARCHAR(20)
DETERMINISTIC
NO SQL
RETURN CASE WHEN `PostBookingId` IS NULL THEN NULL
            ELSE CONCAT('SP-', LPAD(CAST(`PostBookingId` AS CHAR), 4, '0')) END//
DELIMITER ;

CREATE OR REPLACE VIEW `vw_JourneyContext` AS
SELECT j.`JourneyId`,j.`PostBookingId`,pb.`PreBookingId`,p.`ClientId`,p.`TravelMode`,
       p.`MovementDirection`,j.`OriginAirportCode`,j.`FinalDestinationAirportCode`
FROM `ExportJourneys` j
JOIN `PostBookings` pb ON pb.`PostBookingId`=j.`PostBookingId`
JOIN `PreBookings` p ON p.`PreBookingId`=pb.`PreBookingId`;

CREATE OR REPLACE VIEW `vw_JourneySchedule` AS
SELECT j.`JourneyId`,j.`PostBookingId`,c.`TravelMode`,
       COALESCE((SELECT f.`ScheduledDepartureAt` FROM `FlightLegs` f WHERE f.`JourneyId`=j.`JourneyId` ORDER BY f.`LegNumber` LIMIT 1),
                ltd.`ScheduledDepartureAt`) AS `DepartureAt`,
       COALESCE((SELECT f.`ScheduledArrivalAt` FROM `FlightLegs` f WHERE f.`JourneyId`=j.`JourneyId` ORDER BY f.`LegNumber` DESC LIMIT 1),
                ltd.`ScheduledArrivalAt`) AS `ArrivalAt`,
       COALESCE(j.`OriginAirportCode`,
                (SELECT f.`DepartureAirportCode` FROM `FlightLegs` f WHERE f.`JourneyId`=j.`JourneyId` ORDER BY f.`LegNumber` LIMIT 1),
                ltd.`DepartureLocation`) AS `RouteFrom`,
       COALESCE(j.`FinalDestinationAirportCode`,
                (SELECT f.`ArrivalAirportCode` FROM `FlightLegs` f WHERE f.`JourneyId`=j.`JourneyId` ORDER BY f.`LegNumber` DESC LIMIT 1),
                ltd.`ArrivalLocation`,j.`DestinationCity`) AS `RouteTo`,
       (SELECT COUNT(*) FROM `FlightLegs` f WHERE f.`JourneyId`=j.`JourneyId`) AS `LegCount`,
       j.`PlannedTravelMonth`,j.`PlannedTravelYear`,j.`DestinationCountryCode`,j.`DestinationCity`,j.`DestinationTimeZone`
FROM `ExportJourneys` j
JOIN `vw_JourneyContext` c ON c.`JourneyId`=j.`JourneyId`
LEFT JOIN `LandTransportDetails` ltd ON ltd.`JourneyId`=j.`JourneyId`;

CREATE OR REPLACE VIEW `vw_LatestFlightLegStatus` AS
SELECT l.`FlightLegId`,l.`JourneyId`,l.`LegNumber`,l.`CarrierName`,l.`FlightNumber`,
       l.`DepartureAirportCode`,l.`ArrivalAirportCode`,l.`ScheduledDepartureAt`,l.`ScheduledArrivalAt`,
       (SELECT e.`FlightStatus` FROM `FlightLegStatusEvents` e WHERE e.`FlightLegId`=l.`FlightLegId`
        ORDER BY e.`StatusAt` DESC,e.`FlightLegStatusEventId` DESC LIMIT 1) AS `LatestStatus`,
       (SELECT e.`StatusAt` FROM `FlightLegStatusEvents` e WHERE e.`FlightLegId`=l.`FlightLegId`
        ORDER BY e.`StatusAt` DESC,e.`FlightLegStatusEventId` DESC LIMIT 1) AS `LatestStatusAt`,
       (SELECT e.`Source` FROM `FlightLegStatusEvents` e WHERE e.`FlightLegId`=l.`FlightLegId`
        ORDER BY e.`StatusAt` DESC,e.`FlightLegStatusEventId` DESC LIMIT 1) AS `LatestSource`
FROM `FlightLegs` l;

CREATE OR REPLACE VIEW `vw_CaseOverview` AS
SELECT pb.`PostBookingId`,`fn_CaseReference`(pb.`PostBookingId`) AS `CaseRef`,pb.`PreBookingId`,
       pb.`WorkflowStatus`,cl.`ClientId`,cl.`ClientName`,p.`MovementDirection`,p.`TravelMode`,p.`NumberOfPets`,
       (SELECT COUNT(*) FROM `Pets` x WHERE x.`PreBookingId`=p.`PreBookingId`) AS `PetCount`,
       js.`JourneyId`,js.`RouteFrom`,js.`RouteTo`,js.`DepartureAt`,js.`ArrivalAt`,
       js.`PlannedTravelMonth`,js.`PlannedTravelYear`,pb.`ApprovedAt`,pb.`DownPaymentConfirmedAt`,pb.`CreatedAt`
FROM `PostBookings` pb
JOIN `PreBookings` p ON p.`PreBookingId`=pb.`PreBookingId`
JOIN `Clients` cl ON cl.`ClientId`=p.`ClientId`
LEFT JOIN `vw_JourneySchedule` js ON js.`PostBookingId`=pb.`PostBookingId`;

CREATE OR REPLACE VIEW `vw_PreBookingPipeline` AS
SELECT p.`PreBookingId`,cl.`ClientName`,p.`MovementDirection`,p.`TravelMode`,p.`TravelPreferences`,
       p.`NumberOfPets` AS `DeclaredPets`,
       (SELECT COUNT(*) FROM `Pets` x WHERE x.`PreBookingId`=p.`PreBookingId`) AS `SubmittedPets`,
       (SELECT COUNT(*) FROM `PetVaccinations` v JOIN `Pets` x ON x.`PetId`=v.`PetId`
        WHERE x.`PreBookingId`=p.`PreBookingId` AND v.`Status`<> 'Completed') AS `VaccinesOutstanding`,
       u.`FullName` AS `CreatedBy`,p.`CreatedAt`,pb.`PostBookingId`,
       `fn_CaseReference`(pb.`PostBookingId`) AS `CaseRef`,
       CASE WHEN pb.`PostBookingId` IS NULL THEN 'NotHandedOver' ELSE pb.`WorkflowStatus` END AS `PipelineStage`
FROM `PreBookings` p
JOIN `Clients` cl ON cl.`ClientId`=p.`ClientId`
JOIN `Users` u ON u.`UserId`=p.`CreatedByUserId`
LEFT JOIN `PostBookings` pb ON pb.`PreBookingId`=p.`PreBookingId`;

CREATE OR REPLACE VIEW `vw_PostBookingPipeline` AS
SELECT o.`PostBookingId`,o.`CaseRef`,o.`WorkflowStatus`,o.`ClientName`,o.`TravelMode`,
       o.`RouteFrom`,o.`RouteTo`,o.`DepartureAt`,o.`PetCount`,
       t.`TaskType` AS `OpenTaskType`,t.`AssignedTeam` AS `OwnerTeam`,t.`TaskStatus` AS `OpenTaskStatus`,
       u.`FullName` AS `AssignedTo`
FROM `vw_CaseOverview` o
LEFT JOIN `PostBookingTasks` t ON t.`TaskId`=(
  SELECT k.`TaskId` FROM `PostBookingTasks` k
  WHERE k.`PostBookingId`=o.`PostBookingId` AND k.`TaskStatus`<> 'Completed'
  ORDER BY k.`TaskId` LIMIT 1)
LEFT JOIN `Users` u ON u.`UserId`=t.`AssignedToUserId`;

CREATE OR REPLACE VIEW `vw_DashboardMetrics` AS
SELECT SUM(CASE WHEN `WorkflowStatus`='PendingReview' THEN 1 ELSE 0 END) AS `PendingIntakeReview`,
       SUM(CASE WHEN `WorkflowStatus`='AwaitingDownPayment' THEN 1 ELSE 0 END) AS `AwaitingDownPayment`,
       SUM(CASE WHEN `WorkflowStatus`='OperationsActive' THEN 1 ELSE 0 END) AS `ActiveExports`
FROM `PostBookings`;

CREATE OR REPLACE VIEW `vw_NeedsAttention` AS
SELECT pb.`PostBookingId`,`fn_CaseReference`(pb.`PostBookingId`) AS `CaseRef`,
       CONCAT(js.`RouteFrom`,' -> ',js.`RouteTo`) AS `Route`,
       'CargoPickupUnassigned' AS `IssueCode`,'Cargo pickup unassigned' AS `Issue`,
       tr.`ScheduledPickupAt` AS `DetailAt`,'Assign a PRO' AS `NextAction`,'Ground Logistics' AS `OwnerTeam`
FROM `AirportTransfers` tr
JOIN `FlightDayCheckIns` f ON f.`FlightDayCheckInId`=tr.`FlightDayCheckInId`
JOIN `ExportJourneys` j ON j.`JourneyId`=f.`JourneyId`
JOIN `PostBookings` pb ON pb.`PostBookingId`=j.`PostBookingId`
JOIN `vw_JourneySchedule` js ON js.`JourneyId`=j.`JourneyId`
LEFT JOIN `PostBookingTasks` t ON t.`TaskId`=tr.`TaskId`
WHERE tr.`TransferType`='CargoPetPickup' AND (tr.`TaskId` IS NULL OR t.`AssignedToUserId` IS NULL)
UNION ALL
SELECT o.`PostBookingId`,o.`CaseRef`,CONCAT(o.`RouteFrom`,' -> ',o.`RouteTo`),
       'MoccaeApprovalPending','MOCCAE approval pending',o.`DepartureAt`,
       'Review pet approval','Post-Booking'
FROM `vw_CaseOverview` o
WHERE o.`WorkflowStatus`='OperationsActive'
  AND (SELECT COUNT(*) FROM `JourneyPets` jp JOIN `ExportJourneys` j ON j.`JourneyId`=jp.`JourneyId`
       WHERE j.`PostBookingId`=o.`PostBookingId`) > 0
  AND (SELECT COUNT(DISTINCT vp.`PetId`) FROM `MoccaeVisitPets` vp
       JOIN `MoccaeVisits` v ON v.`MoccaeVisitId`=vp.`MoccaeVisitId`
       WHERE v.`PostBookingId`=o.`PostBookingId` AND vp.`ApprovalStatus`='Approved')
      < (SELECT COUNT(*) FROM `JourneyPets` jp JOIN `ExportJourneys` j ON j.`JourneyId`=jp.`JourneyId`
         WHERE j.`PostBookingId`=o.`PostBookingId`)
UNION ALL
SELECT pb.`PostBookingId`,`fn_CaseReference`(pb.`PostBookingId`),CONCAT(js.`RouteFrom`,' -> ',js.`RouteTo`),
       CASE WHEN ls.`LegNumber`>1 THEN 'ConnectingFlightDelayed' ELSE 'FlightDelayed' END,
       CASE WHEN ls.`LegNumber`>1 THEN 'Connecting flight delayed' ELSE 'Flight delayed' END,
       ls.`ScheduledArrivalAt`,'Review affected flight leg','Post-Booking'
FROM `vw_LatestFlightLegStatus` ls
JOIN `ExportJourneys` j ON j.`JourneyId`=ls.`JourneyId`
JOIN `PostBookings` pb ON pb.`PostBookingId`=j.`PostBookingId`
JOIN `vw_JourneySchedule` js ON js.`JourneyId`=j.`JourneyId`
WHERE ls.`LatestStatus`='Delayed'
UNION ALL
SELECT pb.`PostBookingId`,`fn_CaseReference`(pb.`PostBookingId`),CONCAT(js.`RouteFrom`,' -> ',js.`RouteTo`),
       'AgentPickupUnconfirmed','Agent pickup not confirmed',js.`ArrivalAt`,
       'Reconfirm agent pickup','Post-Booking'
FROM `JourneyReceivers` r
JOIN `ExportJourneys` j ON j.`JourneyId`=r.`JourneyId`
JOIN `PostBookings` pb ON pb.`PostBookingId`=j.`PostBookingId`
JOIN `vw_JourneySchedule` js ON js.`JourneyId`=j.`JourneyId`
WHERE pb.`WorkflowStatus`='OperationsActive' AND r.`PickupChoice`='AgentPickup' AND r.`AgentPickupStatus`='Pending'
UNION ALL
SELECT o.`PostBookingId`,o.`CaseRef`,CONCAT(o.`RouteFrom`,' -> ',o.`RouteTo`),
       'DownPaymentPending','Down payment pending',NULL,'Confirm down payment','Accounts'
FROM `vw_CaseOverview` o WHERE o.`WorkflowStatus`='AwaitingDownPayment'
UNION ALL
SELECT o.`PostBookingId`,o.`CaseRef`,CONCAT(o.`RouteFrom`,' -> ',o.`RouteTo`),
       'NewIntakeSubmitted','New intake submitted',o.`CreatedAt`,'Review intake','Post-Booking'
FROM `vw_CaseOverview` o WHERE o.`WorkflowStatus`='PendingReview';

CREATE OR REPLACE VIEW `vw_TodayAndUpcoming` AS
SELECT v.`PostBookingId`,`fn_CaseReference`(v.`PostBookingId`) AS `CaseRef`,
       'MOCCAE appointment' AS `EventType`,v.`ScheduledAt` AS `EventAt`,
       CASE WHEN u.`UserId` IS NULL THEN 'PRO unassigned' ELSE CONCAT('Assigned to ',u.`FullName`) END AS `Detail`
FROM `MoccaeVisits` v
LEFT JOIN `PostBookingTasks` t ON t.`TaskId`=v.`TaskId`
LEFT JOIN `Users` u ON u.`UserId`=t.`AssignedToUserId`
WHERE v.`ScheduledAt` IS NOT NULL
UNION ALL
SELECT j.`PostBookingId`,`fn_CaseReference`(j.`PostBookingId`) AS `CaseRef`,
       CASE WHEN a.`TransferType`='CargoPetPickup' THEN 'Cargo pickup' ELSE 'Airport taxi' END AS `EventType`,
       a.`ScheduledPickupAt` AS `EventAt`,
       CASE WHEN u.`UserId` IS NULL THEN 'PRO unassigned' ELSE CONCAT('Assigned to ',u.`FullName`) END AS `Detail`
FROM `AirportTransfers` a
JOIN `FlightDayCheckIns` f ON f.`FlightDayCheckInId`=a.`FlightDayCheckInId`
JOIN `ExportJourneys` j ON j.`JourneyId`=f.`JourneyId`
LEFT JOIN `PostBookingTasks` t ON t.`TaskId`=a.`TaskId`
LEFT JOIN `Users` u ON u.`UserId`=t.`AssignedToUserId`
WHERE a.`ScheduledPickupAt` IS NOT NULL
UNION ALL
SELECT j.`PostBookingId`,`fn_CaseReference`(j.`PostBookingId`),'Flight departure',l.`ScheduledDepartureAt`,
       CONCAT(l.`DepartureAirportCode`,' -> ',l.`ArrivalAirportCode`,' ',IFNULL(l.`FlightNumber`,''))
FROM `FlightLegs` l JOIN `ExportJourneys` j ON j.`JourneyId`=l.`JourneyId`
WHERE l.`ScheduledDepartureAt` IS NOT NULL
UNION ALL
SELECT j.`PostBookingId`,`fn_CaseReference`(j.`PostBookingId`),'Flight arrival',l.`ScheduledArrivalAt`,
       CONCAT(l.`DepartureAirportCode`,' -> ',l.`ArrivalAirportCode`,' ',IFNULL(l.`FlightNumber`,''))
FROM `FlightLegs` l JOIN `ExportJourneys` j ON j.`JourneyId`=l.`JourneyId`
WHERE l.`ScheduledArrivalAt` IS NOT NULL;

CREATE OR REPLACE VIEW `vw_MonthPlannedDateTbd` AS
SELECT o.`PostBookingId`,o.`CaseRef`,o.`PetCount`,o.`TravelMode`,
       CONCAT(o.`RouteFrom`,' -> ',o.`RouteTo`) AS `Route`,
       js.`PlannedTravelMonth`,js.`PlannedTravelYear`,
       DATE_FORMAT(STR_TO_DATE(CONCAT(js.`PlannedTravelYear`,'-',LPAD(js.`PlannedTravelMonth`,2,'0'),'-01'),'%Y-%m-%d'),'%M %Y') AS `TravelMonthLabel`,
       o.`WorkflowStatus`
FROM `vw_CaseOverview` o
JOIN `vw_JourneySchedule` js ON js.`JourneyId`=o.`JourneyId`
WHERE js.`PlannedTravelMonth` IS NOT NULL AND js.`DepartureAt` IS NULL;

CREATE OR REPLACE VIEW `vw_JourneyRouteChecks` AS
SELECT j.`JourneyId`,`fn_CaseReference`(j.`PostBookingId`) AS `CaseRef`,
       j.`OriginAirportCode`,
       (SELECT f.`DepartureAirportCode` FROM `FlightLegs` f WHERE f.`JourneyId`=j.`JourneyId` ORDER BY f.`LegNumber` LIMIT 1) AS `FirstLegDeparture`,
       j.`FinalDestinationAirportCode`,
       (SELECT f.`ArrivalAirportCode` FROM `FlightLegs` f WHERE f.`JourneyId`=j.`JourneyId` ORDER BY f.`LegNumber` DESC LIMIT 1) AS `LastLegArrival`,
       CASE
         WHEN NOT EXISTS (SELECT 1 FROM `FlightLegs` f WHERE f.`JourneyId`=j.`JourneyId`) THEN 'NoLegs'
         WHEN j.`OriginAirportCode` IS NOT NULL AND j.`OriginAirportCode`<>(
           SELECT f.`DepartureAirportCode` FROM `FlightLegs` f WHERE f.`JourneyId`=j.`JourneyId` ORDER BY f.`LegNumber` LIMIT 1)
           THEN 'FirstDepartureMismatch'
         WHEN j.`FinalDestinationAirportCode` IS NOT NULL AND j.`FinalDestinationAirportCode`<>(
           SELECT f.`ArrivalAirportCode` FROM `FlightLegs` f WHERE f.`JourneyId`=j.`JourneyId` ORDER BY f.`LegNumber` DESC LIMIT 1)
           THEN 'LastArrivalMismatch'
         WHEN EXISTS (
           SELECT 1 FROM `FlightLegs` a JOIN `FlightLegs` b
             ON b.`JourneyId`=a.`JourneyId` AND b.`LegNumber`=a.`LegNumber`+1
           WHERE a.`JourneyId`=j.`JourneyId` AND a.`ArrivalAirportCode`<>b.`DepartureAirportCode`)
           THEN 'ConnectionAirportMismatch'
         ELSE 'OK'
       END AS `RouteCheck`
FROM `ExportJourneys` j;
