-- Apply to existing MySQL/MariaDB databases before deploying the atomic
-- pre-booking API. The API owns the transaction covering Clients, this
-- procedure, and vaccine inserts; this procedure must not commit it.
DROP PROCEDURE IF EXISTS `usp_CreatePreBooking`;
DELIMITER //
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
DELIMITER ;
