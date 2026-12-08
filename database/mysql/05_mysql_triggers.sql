USE `SandyPawsCRM`;
DELIMITER //

CREATE TRIGGER `trg_PostBookings_ExportOnly_ins` BEFORE INSERT ON `PostBookings` FOR EACH ROW
BEGIN
  IF EXISTS (SELECT 1 FROM `PreBookings` p WHERE p.`PreBookingId`=NEW.`PreBookingId` AND p.`MovementDirection`<> 'Export') THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50001,MESSAGE_TEXT='Post-Booking accepts Export pre-bookings only.';
  END IF;
END//
CREATE TRIGGER `trg_PostBookings_ExportOnly_upd` BEFORE UPDATE ON `PostBookings` FOR EACH ROW
BEGIN
  IF EXISTS (SELECT 1 FROM `PreBookings` p WHERE p.`PreBookingId`=NEW.`PreBookingId` AND p.`MovementDirection`<> 'Export') THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50001,MESSAGE_TEXT='Post-Booking accepts Export pre-bookings only.';
  END IF;
END//

CREATE TRIGGER `trg_PreBookings_LockAfterJourney_upd` BEFORE UPDATE ON `PreBookings` FOR EACH ROW
BEGIN
  IF (NOT (OLD.`TravelMode`<=>NEW.`TravelMode`) OR NOT (OLD.`MovementDirection`<=>NEW.`MovementDirection`)
      AND EXISTS (SELECT 1 FROM `PostBookings` pb JOIN `ExportJourneys` j ON j.`PostBookingId`=pb.`PostBookingId`
                  WHERE pb.`PreBookingId`=NEW.`PreBookingId`)) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50002,MESSAGE_TEXT='Travel mode and movement direction cannot change after journeys exist.';
  END IF;
END//

CREATE TRIGGER `trg_ExportJourneys_ModeRules_ins` BEFORE INSERT ON `ExportJourneys` FOR EACH ROW
BEGIN
  DECLARE v_mode VARCHAR(25);
  SELECT p.`TravelMode` INTO v_mode FROM `PreBookings` p JOIN `PostBookings` pb ON pb.`PreBookingId`=p.`PreBookingId`
  WHERE pb.`PostBookingId`=NEW.`PostBookingId`;
  IF (NEW.`PassengerTicketNumber` IS NOT NULL AND v_mode NOT IN ('InCabin','ExcessBaggage'))
     OR (NEW.`CargoFlightType` IS NOT NULL AND v_mode<> 'ManifestCargo')
     OR (NEW.`AirWaybillNumber` IS NOT NULL AND v_mode NOT IN ('ManifestCargo','PrivateJet'))
     OR (NEW.`LandVehicleType` IS NOT NULL AND v_mode<> 'LandTransport')
     OR ((NEW.`OriginAirportCode` IS NOT NULL OR NEW.`FinalDestinationAirportCode` IS NOT NULL) AND v_mode='LandTransport') THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50003,MESSAGE_TEXT='Journey fields do not match the travel mode.';
  END IF;
END//
CREATE TRIGGER `trg_ExportJourneys_ModeRules_upd` BEFORE UPDATE ON `ExportJourneys` FOR EACH ROW
BEGIN
  IF EXISTS (SELECT 1 FROM `vw_JourneyContext` c
             WHERE c.`JourneyId`=NEW.`JourneyId`
               AND ((NEW.`PassengerTicketNumber` IS NOT NULL AND c.`TravelMode` NOT IN ('InCabin','ExcessBaggage'))
                    OR (NEW.`CargoFlightType` IS NOT NULL AND c.`TravelMode`<> 'ManifestCargo')
                    OR (NEW.`AirWaybillNumber` IS NOT NULL AND c.`TravelMode` NOT IN ('ManifestCargo','PrivateJet'))
                    OR (NEW.`LandVehicleType` IS NOT NULL AND c.`TravelMode`<> 'LandTransport'))) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50003,MESSAGE_TEXT='Journey fields do not match the travel mode.';
  END IF;
END//

CREATE TRIGGER `trg_JourneyPets_PetBelongs_ins` BEFORE INSERT ON `JourneyPets` FOR EACH ROW
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM `Pets` pet JOIN `PostBookings` pb ON pb.`PreBookingId`=pet.`PreBookingId`
    JOIN `ExportJourneys` j ON j.`PostBookingId`=pb.`PostBookingId`
    WHERE pet.`PetId`=NEW.`PetId` AND j.`JourneyId`=NEW.`JourneyId`) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50005,MESSAGE_TEXT='The pet does not belong to this journey''s pre-booking.';
  END IF;
END//

CREATE TRIGGER `trg_JourneyPets_PetBelongs_upd` BEFORE UPDATE ON `JourneyPets` FOR EACH ROW
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM `Pets` pet JOIN `PostBookings` pb ON pb.`PreBookingId`=pet.`PreBookingId`
    JOIN `ExportJourneys` j ON j.`PostBookingId`=pb.`PostBookingId`
    WHERE pet.`PetId`=NEW.`PetId` AND j.`JourneyId`=NEW.`JourneyId`) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50005,MESSAGE_TEXT='The pet does not belong to this journey''s pre-booking.';
  END IF;
END//

CREATE TRIGGER `trg_FlightLegs_Rules_ins` BEFORE INSERT ON `FlightLegs` FOR EACH ROW
BEGIN
  IF EXISTS (SELECT 1 FROM `vw_JourneyContext` c WHERE c.`JourneyId`=NEW.`JourneyId` AND c.`TravelMode`='LandTransport') THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50006,MESSAGE_TEXT='Flight legs are for air journeys only.';
  END IF;
  IF NEW.`LegNumber`=1 AND EXISTS (
    SELECT 1 FROM `vw_JourneyContext` c
    WHERE c.`JourneyId`=NEW.`JourneyId`
      AND (NOT (NEW.`DepartureAirportCode` IN ('DXB','AUH','DWC')
                OR (NEW.`DepartureAirportCode`='SHJ' AND c.`TravelMode`<> 'PrivateJet'))
           OR (c.`OriginAirportCode` IS NOT NULL AND NEW.`DepartureAirportCode`<>c.`OriginAirportCode`))) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50007,MESSAGE_TEXT='Leg 1 must depart from an allowed UAE airport and match the journey.';
  END IF;
END//

CREATE TRIGGER `trg_JourneyReceivers_Rules_ins` BEFORE INSERT ON `JourneyReceivers` FOR EACH ROW
BEGIN
  IF NEW.`AgentId` IS NOT NULL AND EXISTS (
    SELECT 1 FROM `DestinationAgents` a WHERE a.`AgentId`=NEW.`AgentId` AND a.`PhoneNumber` IS NULL AND a.`Email` IS NULL) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50008,MESSAGE_TEXT='An agent needs a phone number or email before assignment.';
  END IF;
  IF NEW.`PickupChoice`='ClientPickup' AND EXISTS (
    SELECT 1 FROM `vw_JourneyContext` c WHERE c.`JourneyId`=NEW.`JourneyId` AND c.`ClientId`<>NEW.`ReceiverClientId`) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50009,MESSAGE_TEXT='For client pickup, the receiver must be the booking client.';
  END IF;
END//

CREATE TRIGGER `trg_MoccaeVisits_TaskSameCase_ins` BEFORE INSERT ON `MoccaeVisits` FOR EACH ROW
BEGIN
  IF NEW.`TaskId` IS NOT NULL AND EXISTS (
    SELECT 1 FROM `PostBookingTasks` t WHERE t.`TaskId`=NEW.`TaskId` AND t.`PostBookingId`<>NEW.`PostBookingId`) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50010,MESSAGE_TEXT='The task belongs to a different case.';
  END IF;
END//

CREATE TRIGGER `trg_MoccaeVisitPets_PetBelongs_ins` BEFORE INSERT ON `MoccaeVisitPets` FOR EACH ROW
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM `MoccaeVisits` v JOIN `PostBookings` pb ON pb.`PostBookingId`=v.`PostBookingId`
    JOIN `Pets` p ON p.`PetId`=NEW.`PetId` WHERE v.`MoccaeVisitId`=NEW.`MoccaeVisitId`
      AND p.`PreBookingId`=pb.`PreBookingId`) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50011,MESSAGE_TEXT='The pet does not belong to this visit''s case.';
  END IF;
END//

CREATE TRIGGER `trg_LandTransportDetails_LandOnly_ins` BEFORE INSERT ON `LandTransportDetails` FOR EACH ROW
BEGIN
  IF EXISTS (SELECT 1 FROM `vw_JourneyContext` c WHERE c.`JourneyId`=NEW.`JourneyId` AND c.`TravelMode`<> 'LandTransport') THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50017,MESSAGE_TEXT='Land transport details are for land-transport journeys only.';
  END IF;
END//

CREATE TRIGGER `trg_DestinationHolidays_SuperAdminOnly_ins` BEFORE INSERT ON `DestinationHolidays` FOR EACH ROW
BEGIN
  IF EXISTS (SELECT 1 FROM `Users` u WHERE u.`UserId`=NEW.`CreatedByUserId`
             AND u.`Role` NOT IN ('Admin','SuperAdmin','Super Admin')) THEN
    SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO=50018,MESSAGE_TEXT='Only the Super Admin can add destination holidays.';
  END IF;
END//
DELIMITER ;
