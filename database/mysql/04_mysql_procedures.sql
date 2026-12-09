DELIMITER //
-- The API owns the transaction covering Clients, this procedure, and vaccines.
-- Do not start or commit a transaction here; the procedure must participate in its caller's transaction.
CREATE PROCEDURE `usp_CreatePreBooking`(
  IN p_ClientId INT, IN p_CreatedByUserId INT, IN p_MovementDirection VARCHAR(10),
  IN p_TravelMode VARCHAR(25), IN p_TravelPreferences VARCHAR(1000), IN p_PetsJson LONGTEXT)
proc: BEGIN
  DECLARE v_PetCount INT;
  DECLARE v_PreBookingId INT;
  DECLARE v_PostBookingId INT DEFAULT NULL;
  DECLARE v_Index INT DEFAULT 0;
  DECLARE v_PetType VARCHAR(50);
  DECLARE v_BreedId INT;
  DECLARE v_PetName VARCHAR(150);
  IF p_PetsJson IS NULL OR JSON_VALID(p_PetsJson)=0 THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50100, MESSAGE_TEXT='Pets must be a valid JSON array.';
  END IF;
  IF JSON_TYPE(p_PetsJson)<>'ARRAY' THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50100, MESSAGE_TEXT='Pets must be a valid JSON array.';
  END IF;
  SET v_PetCount=JSON_LENGTH(p_PetsJson);
  IF v_PetCount < 1 THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50100, MESSAGE_TEXT='At least one pet is required.';
  END IF;
  INSERT INTO `PreBookings` (`ClientId`,`CreatedByUserId`,`NumberOfPets`,`MovementDirection`,`TravelMode`,`TravelPreferences`)
  VALUES (p_ClientId,p_CreatedByUserId,v_PetCount,p_MovementDirection,p_TravelMode,p_TravelPreferences);
  SET v_PreBookingId=LAST_INSERT_ID();
  WHILE v_Index < v_PetCount DO
    SET v_PetType=JSON_UNQUOTE(JSON_EXTRACT(p_PetsJson,CONCAT('$[',v_Index,'].petType')));
    SET v_BreedId=CASE
      WHEN JSON_EXTRACT(p_PetsJson,CONCAT('$[',v_Index,'].breedId')) IS NULL
        OR JSON_TYPE(JSON_EXTRACT(p_PetsJson,CONCAT('$[',v_Index,'].breedId')))='NULL'
      THEN NULL
      ELSE CAST(JSON_UNQUOTE(JSON_EXTRACT(p_PetsJson,CONCAT('$[',v_Index,'].breedId'))) AS SIGNED)
    END;
    SET v_PetName=CASE
      WHEN JSON_EXTRACT(p_PetsJson,CONCAT('$[',v_Index,'].petName')) IS NULL
        OR JSON_TYPE(JSON_EXTRACT(p_PetsJson,CONCAT('$[',v_Index,'].petName')))='NULL'
      THEN NULL
      ELSE JSON_UNQUOTE(JSON_EXTRACT(p_PetsJson,CONCAT('$[',v_Index,'].petName')))
    END;
    INSERT INTO `Pets` (`PreBookingId`,`PetType`,`BreedId`,`PetName`)
    VALUES (v_PreBookingId,v_PetType,v_BreedId,v_PetName);
    SET v_Index=v_Index+1;
  END WHILE;
  INSERT INTO `PetVaccinations` (`PetId`,`VaccineId`)
  SELECT p.`PetId`,bv.`VaccineId` FROM `Pets` p JOIN `BreedVaccines` bv ON bv.`BreedId`=p.`BreedId`
  WHERE p.`PreBookingId`=v_PreBookingId;
  IF p_MovementDirection='Export' THEN
    INSERT INTO `PostBookings` (`PreBookingId`) VALUES (v_PreBookingId);
    SET v_PostBookingId=LAST_INSERT_ID();
    INSERT INTO `PostBookingTasks` (`PostBookingId`,`TaskType`,`AssignedTeam`)
    VALUES (v_PostBookingId,'Intake review','PostBooking');
  END IF;
  SELECT v_PreBookingId AS `PreBookingId`,v_PostBookingId AS `PostBookingId`,`fn_CaseReference`(v_PostBookingId) AS `CaseRef`;
END//

CREATE PROCEDURE `usp_ApproveIntake`(IN p_PostBookingId INT,IN p_ApprovedByUserId INT)
BEGIN
  DECLARE v_rows INT;
  START TRANSACTION;
  UPDATE `PostBookings`
  SET `WorkflowStatus`='AwaitingDownPayment',`ApprovedByUserId`=p_ApprovedByUserId,`ApprovedAt`=UTC_TIMESTAMP(0)
  WHERE `PostBookingId`=p_PostBookingId AND `WorkflowStatus`='PendingReview';
  SET v_rows=ROW_COUNT();
  IF v_rows=0 THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50101, MESSAGE_TEXT='Case not found or not in PendingReview.';
  END IF;
  UPDATE `PostBookingTasks`
  SET `TaskStatus`='Completed',`AssignedToUserId`=COALESCE(`AssignedToUserId`,p_ApprovedByUserId),
      `AssignedAt`=COALESCE(`AssignedAt`,UTC_TIMESTAMP(0)),`CompletedAt`=UTC_TIMESTAMP(0)
  WHERE `PostBookingId`=p_PostBookingId AND `TaskType`='Intake review' AND `TaskStatus`<> 'Completed';
  INSERT INTO `PostBookingTasks` (`PostBookingId`,`TaskType`,`AssignedTeam`)
  VALUES (p_PostBookingId,'Payment confirmation','Accounts');
  COMMIT;
END//

CREATE PROCEDURE `usp_ConfirmDownPayment`(IN p_PostBookingId INT,IN p_ConfirmedByUserId INT)
BEGIN
  START TRANSACTION;
  UPDATE `PostBookings`
  SET `WorkflowStatus`='OperationsActive',`DownPaymentConfirmedByUserId`=p_ConfirmedByUserId,
      `DownPaymentConfirmedAt`=UTC_TIMESTAMP(0)
  WHERE `PostBookingId`=p_PostBookingId AND `WorkflowStatus`='AwaitingDownPayment';
  IF ROW_COUNT()=0 THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50102, MESSAGE_TEXT='Case not found or not awaiting down payment.';
  END IF;
  UPDATE `PostBookingTasks`
  SET `TaskStatus`='Completed',`AssignedToUserId`=p_ConfirmedByUserId,
      `AssignedAt`=COALESCE(`AssignedAt`,UTC_TIMESTAMP(0)),
      `StartedAt`=COALESCE(`StartedAt`,UTC_TIMESTAMP(0)),`CompletedAt`=UTC_TIMESTAMP(0)
  WHERE `PostBookingId`=p_PostBookingId AND `TaskType`='Payment confirmation' AND `TaskStatus`<> 'Completed';
  COMMIT;
END//

CREATE PROCEDURE `usp_AssignTask`(IN p_TaskId INT,IN p_AssignedToUserId INT)
BEGIN
  UPDATE `PostBookingTasks`
  SET `AssignedToUserId`=p_AssignedToUserId,`AssignedAt`=UTC_TIMESTAMP(0),`TaskStatus`='Assigned'
  WHERE `TaskId`=p_TaskId AND `TaskStatus` IN ('Queued','Assigned');
  IF ROW_COUNT()=0 THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50103, MESSAGE_TEXT='Task not found or already started.';
  END IF;
END//

CREATE PROCEDURE `usp_AddFlightLegStatus`(
  IN p_FlightLegId INT,IN p_FlightStatus VARCHAR(30),IN p_StatusAt DATETIME,
  IN p_Source VARCHAR(20),IN p_RecordedByUserId INT)
BEGIN
  INSERT INTO `FlightLegStatusEvents` (`FlightLegId`,`FlightStatus`,`StatusAt`,`Source`,`RecordedByUserId`)
  VALUES (p_FlightLegId,p_FlightStatus,p_StatusAt,p_Source,p_RecordedByUserId);
END//

CREATE PROCEDURE `usp_GetDashboard`(IN p_AsOf DATETIME,IN p_UpcomingDays INT)
BEGIN
  IF p_AsOf IS NULL THEN SET p_AsOf=UTC_TIMESTAMP(0); END IF;
  IF p_UpcomingDays IS NULL THEN SET p_UpcomingDays=7; END IF;
  SELECT m.*,
    (SELECT COUNT(DISTINCT s.`JourneyId`) FROM `vw_JourneySchedule` s
     WHERE s.`DepartureAt`>=p_AsOf AND s.`DepartureAt`<DATE_ADD(p_AsOf,INTERVAL p_UpcomingDays DAY)) AS `DeparturesNextDays`
  FROM `vw_DashboardMetrics` m;
  SELECT * FROM `vw_NeedsAttention` ORDER BY `DetailAt`,`CaseRef`;
  SELECT *,CAST(`EventAt` AS TIME) AS `LocalTime`
  FROM `vw_TodayAndUpcoming`
  WHERE `EventAt`>=CAST(DATE(p_AsOf) AS DATETIME)
    AND `EventAt`<DATE_ADD(CAST(DATE(p_AsOf) AS DATETIME),INTERVAL p_UpcomingDays DAY)
  ORDER BY `EventAt`;
  SELECT * FROM `vw_MonthPlannedDateTbd`
  ORDER BY `PlannedTravelYear`,`PlannedTravelMonth`,`CaseRef`;
END//
DELIMITER ;
