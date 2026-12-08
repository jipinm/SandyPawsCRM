-- SandyPaws CRM - MySQL 8.0 converted DDL
-- Target: MySQL 8.0, InnoDB, utf8mb4_unicode_ci
CREATE DATABASE IF NOT EXISTS `SandyPawsCRM` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE `SandyPawsCRM`;

CREATE TABLE `Users` (
  `UserId` INT NOT NULL AUTO_INCREMENT, `FullName` VARCHAR(150) NOT NULL,
  `Email` VARCHAR(254) NOT NULL, `PasswordHash` VARCHAR(255) NOT NULL,
  `Department` VARCHAR(100) NULL, `Role` VARCHAR(50) NOT NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`UserId`), UNIQUE KEY `UQ_Users_Email` (`Email`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `Clients` (
  `ClientId` INT NOT NULL AUTO_INCREMENT, `ClientName` VARCHAR(150) NOT NULL,
  `ClientAddress` VARCHAR(500) NOT NULL, `ClientPhoneNumber` VARCHAR(30) NOT NULL,
  `ClientEmail` VARCHAR(254) NOT NULL, `CreatedByUserId` INT NOT NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`ClientId`),
  CONSTRAINT `FK_Clients_CreatedBy` FOREIGN KEY (`CreatedByUserId`) REFERENCES `Users` (`UserId`),
  CONSTRAINT `CK_Clients_PhoneCountryCode` CHECK (`ClientPhoneNumber` REGEXP '^\\+[0-9]')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `Breeds` (
  `BreedId` INT NOT NULL AUTO_INCREMENT, `PetType` VARCHAR(50) NOT NULL,
  `BreedName` VARCHAR(100) NOT NULL, `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`BreedId`),
  UNIQUE KEY `UQ_Breeds_PetType_BreedName` (`PetType`,`BreedName`),
  UNIQUE KEY `UQ_Breeds_BreedId_PetType` (`BreedId`,`PetType`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `Vaccines` (
  `VaccineId` INT NOT NULL AUTO_INCREMENT, `VaccineName` VARCHAR(150) NOT NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`VaccineId`), UNIQUE KEY `UQ_Vaccines_VaccineName` (`VaccineName`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `BreedVaccines` (
  `BreedVaccineId` INT NOT NULL AUTO_INCREMENT, `BreedId` INT NOT NULL, `VaccineId` INT NOT NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`BreedVaccineId`),
  CONSTRAINT `FK_BreedVaccines_Breeds` FOREIGN KEY (`BreedId`) REFERENCES `Breeds` (`BreedId`),
  CONSTRAINT `FK_BreedVaccines_Vaccines` FOREIGN KEY (`VaccineId`) REFERENCES `Vaccines` (`VaccineId`),
  UNIQUE KEY `UQ_BreedVaccines_Breed_Vaccine` (`BreedId`,`VaccineId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `PreBookings` (
  `PreBookingId` INT NOT NULL AUTO_INCREMENT, `ClientId` INT NOT NULL,
  `CreatedByUserId` INT NOT NULL, `NumberOfPets` INT NOT NULL,
  `MovementDirection` VARCHAR(10) NOT NULL, `TravelMode` VARCHAR(25) NOT NULL,
  `TravelPreferences` VARCHAR(1000) NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`PreBookingId`),
  CONSTRAINT `FK_PreBookings_Clients` FOREIGN KEY (`ClientId`) REFERENCES `Clients` (`ClientId`),
  CONSTRAINT `FK_PreBookings_CreatedBy` FOREIGN KEY (`CreatedByUserId`) REFERENCES `Users` (`UserId`),
  CONSTRAINT `CK_PreBookings_NumberOfPets` CHECK (`NumberOfPets` >= 1),
  CONSTRAINT `CK_PreBookings_Direction` CHECK (`MovementDirection` IN ('Import','Export')),
  CONSTRAINT `CK_PreBookings_TravelMode` CHECK (`TravelMode` IN ('InCabin','ExcessBaggage','ManifestCargo','PrivateJet','LandTransport'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `Pets` (
  `PetId` INT NOT NULL AUTO_INCREMENT, `PreBookingId` INT NOT NULL,
  `PetType` VARCHAR(50) NOT NULL, `BreedId` INT NULL, `PetName` VARCHAR(150) NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`PetId`),
  CONSTRAINT `FK_Pets_PreBookings` FOREIGN KEY (`PreBookingId`) REFERENCES `PreBookings` (`PreBookingId`),
  CONSTRAINT `FK_Pets_Breeds` FOREIGN KEY (`BreedId`,`PetType`) REFERENCES `Breeds` (`BreedId`,`PetType`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `PetVaccinations` (
  `PetVaccinationId` INT NOT NULL AUTO_INCREMENT, `PetId` INT NOT NULL, `VaccineId` INT NOT NULL,
  `Status` VARCHAR(20) NOT NULL DEFAULT 'Unconfirmed',
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`PetVaccinationId`),
  CONSTRAINT `FK_PetVaccinations_Pets` FOREIGN KEY (`PetId`) REFERENCES `Pets` (`PetId`),
  CONSTRAINT `FK_PetVaccinations_Vaccines` FOREIGN KEY (`VaccineId`) REFERENCES `Vaccines` (`VaccineId`),
  UNIQUE KEY `UQ_PetVaccinations_Pet_Vaccine` (`PetId`,`VaccineId`),
  CONSTRAINT `CK_PetVaccinations_Status` CHECK (`Status` IN ('Unconfirmed','Pending','Completed'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `PostBookings` (
  `PostBookingId` INT NOT NULL AUTO_INCREMENT, `PreBookingId` INT NOT NULL,
  `WorkflowStatus` VARCHAR(30) NOT NULL DEFAULT 'PendingReview',
  `ApprovedByUserId` INT NULL, `ApprovedAt` DATETIME(0) NULL,
  `DownPaymentConfirmedByUserId` INT NULL, `DownPaymentConfirmedAt` DATETIME(0) NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`PostBookingId`), UNIQUE KEY `UQ_PostBookings_PreBookingId` (`PreBookingId`),
  CONSTRAINT `FK_PostBookings_PreBookings` FOREIGN KEY (`PreBookingId`) REFERENCES `PreBookings` (`PreBookingId`),
  CONSTRAINT `FK_PostBookings_ApprovedBy` FOREIGN KEY (`ApprovedByUserId`) REFERENCES `Users` (`UserId`),
  CONSTRAINT `FK_PostBookings_DownPaymentBy` FOREIGN KEY (`DownPaymentConfirmedByUserId`) REFERENCES `Users` (`UserId`),
  CONSTRAINT `CK_PostBookings_Status` CHECK (`WorkflowStatus` IN ('PendingReview','AwaitingDownPayment','OperationsActive')),
  CONSTRAINT `CK_PostBookings_Approval` CHECK ((`WorkflowStatus`='PendingReview' AND `ApprovedByUserId` IS NULL AND `ApprovedAt` IS NULL) OR (`WorkflowStatus`<> 'PendingReview' AND `ApprovedByUserId` IS NOT NULL AND `ApprovedAt` IS NOT NULL)),
  CONSTRAINT `CK_PostBookings_DownPayment` CHECK ((`WorkflowStatus`<> 'OperationsActive' AND `DownPaymentConfirmedByUserId` IS NULL AND `DownPaymentConfirmedAt` IS NULL) OR (`WorkflowStatus`='OperationsActive' AND `DownPaymentConfirmedByUserId` IS NOT NULL AND `DownPaymentConfirmedAt` IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `PostBookingTasks` (
  `TaskId` INT NOT NULL AUTO_INCREMENT, `PostBookingId` INT NOT NULL, `TaskType` VARCHAR(60) NOT NULL,
  `AssignedTeam` VARCHAR(30) NOT NULL, `AssignedToUserId` INT NULL,
  `AssignedAt` DATETIME(0) NULL, `StartedAt` DATETIME(0) NULL, `CompletedAt` DATETIME(0) NULL,
  `TaskStatus` VARCHAR(20) NOT NULL DEFAULT 'Queued',
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`TaskId`),
  CONSTRAINT `FK_PostBookingTasks_PostBookings` FOREIGN KEY (`PostBookingId`) REFERENCES `PostBookings` (`PostBookingId`),
  CONSTRAINT `FK_PostBookingTasks_AssignedTo` FOREIGN KEY (`AssignedToUserId`) REFERENCES `Users` (`UserId`),
  CONSTRAINT `CK_PostBookingTasks_Team` CHECK (`AssignedTeam` IN ('PostBooking','Accounts','InformationGathering','GroundLogistics')),
  CONSTRAINT `CK_PostBookingTasks_Status` CHECK (`TaskStatus` IN ('Queued','Assigned','InProgress','Completed','Reassigned')),
  CONSTRAINT `CK_PostBookingTasks_QueueEmpty` CHECK (`TaskStatus` <> 'Queued' OR `AssignedToUserId` IS NULL),
  CONSTRAINT `CK_PostBookingTasks_NeedsAssignee` CHECK (`TaskStatus`='Queued' OR `AssignedToUserId` IS NOT NULL),
  CONSTRAINT `CK_PostBookingTasks_AssignedAt` CHECK (`AssignedToUserId` IS NULL OR `AssignedAt` IS NOT NULL),
  CONSTRAINT `CK_PostBookingTasks_Completed` CHECK (`TaskStatus` <> 'Completed' OR `CompletedAt` IS NOT NULL),
  CONSTRAINT `CK_PostBookingTasks_TimeOrder` CHECK (`CompletedAt` IS NULL OR `StartedAt` IS NULL OR `CompletedAt` >= `StartedAt`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `ExportJourneys` (
  `JourneyId` INT NOT NULL AUTO_INCREMENT, `PostBookingId` INT NOT NULL,
  `PlannedTravelMonth` TINYINT UNSIGNED NULL, `PlannedTravelYear` SMALLINT NULL,
  `OriginAirportCode` CHAR(3) NULL, `FinalDestinationAirportCode` CHAR(3) NULL,
  `DestinationCountryCode` CHAR(2) NULL, `DestinationCity` VARCHAR(100) NULL,
  `DestinationTimeZone` VARCHAR(100) NULL, `PassengerTicketNumber` VARCHAR(50) NULL,
  `AirWaybillNumber` VARCHAR(50) NULL, `CargoFlightType` VARCHAR(20) NULL,
  `LandVehicleType` VARCHAR(50) NULL, `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`JourneyId`),
  CONSTRAINT `FK_ExportJourneys_PostBookings` FOREIGN KEY (`PostBookingId`) REFERENCES `PostBookings` (`PostBookingId`),
  CONSTRAINT `CK_ExportJourneys_MonthYear` CHECK ((`PlannedTravelMonth` IS NULL AND `PlannedTravelYear` IS NULL) OR (`PlannedTravelMonth` IS NOT NULL AND `PlannedTravelYear` IS NOT NULL AND `PlannedTravelMonth` BETWEEN 1 AND 12 AND `PlannedTravelYear` BETWEEN 2000 AND 2100)),
  CONSTRAINT `CK_ExportJourneys_Origin` CHECK (`OriginAirportCode` IS NULL OR `OriginAirportCode` REGEXP '^[A-Z]{3}$'),
  CONSTRAINT `CK_ExportJourneys_FinalDest` CHECK (`FinalDestinationAirportCode` IS NULL OR `FinalDestinationAirportCode` REGEXP '^[A-Z]{3}$'),
  CONSTRAINT `CK_ExportJourneys_Country` CHECK (`DestinationCountryCode` IS NULL OR `DestinationCountryCode` REGEXP '^[A-Z]{2}$'),
  CONSTRAINT `CK_ExportJourneys_CargoType` CHECK (`CargoFlightType` IS NULL OR `CargoFlightType` IN ('Commercial','NonCommercial'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `JourneyPets` (
  `JourneyPetId` INT NOT NULL AUTO_INCREMENT, `JourneyId` INT NOT NULL, `PetId` INT NOT NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`JourneyPetId`),
  CONSTRAINT `FK_JourneyPets_Journeys` FOREIGN KEY (`JourneyId`) REFERENCES `ExportJourneys` (`JourneyId`),
  CONSTRAINT `FK_JourneyPets_Pets` FOREIGN KEY (`PetId`) REFERENCES `Pets` (`PetId`),
  UNIQUE KEY `UQ_JourneyPets_Journey_Pet` (`JourneyId`,`PetId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `FlightLegs` (
  `FlightLegId` INT NOT NULL AUTO_INCREMENT, `JourneyId` INT NOT NULL, `LegNumber` SMALLINT NOT NULL,
  `CarrierName` VARCHAR(100) NULL, `FlightNumber` VARCHAR(30) NULL,
  `DepartureAirportCode` CHAR(3) NOT NULL, `ArrivalAirportCode` CHAR(3) NOT NULL,
  `ScheduledDepartureAt` DATETIME(0) NULL, `ScheduledArrivalAt` DATETIME(0) NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`FlightLegId`),
  CONSTRAINT `FK_FlightLegs_Journeys` FOREIGN KEY (`JourneyId`) REFERENCES `ExportJourneys` (`JourneyId`),
  UNIQUE KEY `UQ_FlightLegs_Journey_Leg` (`JourneyId`,`LegNumber`),
  CONSTRAINT `CK_FlightLegs_LegNumber` CHECK (`LegNumber` >= 1),
  CONSTRAINT `CK_FlightLegs_DepCode` CHECK (`DepartureAirportCode` REGEXP '^[A-Z]{3}$'),
  CONSTRAINT `CK_FlightLegs_ArrCode` CHECK (`ArrivalAirportCode` REGEXP '^[A-Z]{3}$'),
  CONSTRAINT `CK_FlightLegs_DifferentAirports` CHECK (`DepartureAirportCode` <> `ArrivalAirportCode`),
  CONSTRAINT `CK_FlightLegs_TimeOrder` CHECK (`ScheduledDepartureAt` IS NULL OR `ScheduledArrivalAt` IS NULL OR `ScheduledArrivalAt` > `ScheduledDepartureAt`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `FlightLegStatusEvents` (
  `FlightLegStatusEventId` INT NOT NULL AUTO_INCREMENT, `FlightLegId` INT NOT NULL,
  `FlightStatus` VARCHAR(30) NOT NULL, `StatusAt` DATETIME(0) NOT NULL, `Source` VARCHAR(20) NOT NULL,
  `RecordedByUserId` INT NULL, `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`FlightLegStatusEventId`),
  CONSTRAINT `FK_FlightLegStatusEvents_Legs` FOREIGN KEY (`FlightLegId`) REFERENCES `FlightLegs` (`FlightLegId`),
  CONSTRAINT `FK_FlightLegStatusEvents_Users` FOREIGN KEY (`RecordedByUserId`) REFERENCES `Users` (`UserId`),
  CONSTRAINT `CK_FlightLegStatusEvents_Source` CHECK (`Source` IN ('Operator','TrackingProvider')),
  CONSTRAINT `CK_FlightLegStatusEvents_Manual` CHECK (`Source` <> 'Operator' OR `RecordedByUserId` IS NOT NULL)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `DestinationAgents` (
  `AgentId` INT NOT NULL AUTO_INCREMENT, `AgentName` VARCHAR(150) NOT NULL,
  `CompanyName` VARCHAR(150) NULL, `PhoneNumber` VARCHAR(30) NULL, `Email` VARCHAR(254) NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`AgentId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `JourneyReceivers` (
  `JourneyReceiverId` INT NOT NULL AUTO_INCREMENT, `JourneyId` INT NOT NULL,
  `PickupChoice` VARCHAR(20) NOT NULL, `ReceiverClientId` INT NULL, `AgentId` INT NULL,
  `AgentPickupStatus` VARCHAR(20) NULL, `PickupResponseForArrivalAt` DATETIME(0) NULL,
  `AgentRespondedAt` DATETIME(0) NULL, `AgentResponseRecordedByUserId` INT NULL,
  `DepartureContactStatus` VARCHAR(20) NULL, `AgentNotifiedOfDepartureAt` DATETIME(0) NULL,
  `AvailabilityNotes` VARCHAR(500) NULL, `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`JourneyReceiverId`), UNIQUE KEY `UQ_JourneyReceivers_JourneyId` (`JourneyId`),
  CONSTRAINT `FK_JourneyReceivers_Journeys` FOREIGN KEY (`JourneyId`) REFERENCES `ExportJourneys` (`JourneyId`),
  CONSTRAINT `FK_JourneyReceivers_Clients` FOREIGN KEY (`ReceiverClientId`) REFERENCES `Clients` (`ClientId`),
  CONSTRAINT `FK_JourneyReceivers_Agents` FOREIGN KEY (`AgentId`) REFERENCES `DestinationAgents` (`AgentId`),
  CONSTRAINT `FK_JourneyReceivers_RecordedBy` FOREIGN KEY (`AgentResponseRecordedByUserId`) REFERENCES `Users` (`UserId`),
  CONSTRAINT `CK_JourneyReceivers_Choice` CHECK (`PickupChoice` IN ('ClientPickup','AgentPickup')),
  CONSTRAINT `CK_JourneyReceivers_AgentStatus` CHECK (`AgentPickupStatus` IS NULL OR `AgentPickupStatus` IN ('Pending','Confirmed','Unavailable')),
  CONSTRAINT `CK_JourneyReceivers_DepartureContact` CHECK (`DepartureContactStatus` IS NULL OR `DepartureContactStatus` IN ('Pending','Confirmed','Unavailable')),
  CONSTRAINT `CK_JourneyReceivers_ChoiceFields` CHECK ((`PickupChoice`='ClientPickup' AND `ReceiverClientId` IS NOT NULL AND `AgentId` IS NULL) OR (`PickupChoice`='AgentPickup' AND (`AgentId` IS NULL OR `AgentPickupStatus` IS NOT NULL))),
  CONSTRAINT `CK_JourneyReceivers_Recorder` CHECK (`AgentRespondedAt` IS NULL OR `AgentResponseRecordedByUserId` IS NOT NULL)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `MoccaeVisits` (
  `MoccaeVisitId` INT NOT NULL AUTO_INCREMENT, `PostBookingId` INT NOT NULL, `TaskId` INT NULL,
  `VisitArrangement` VARCHAR(25) NOT NULL, `ClientConfirmationStatus` VARCHAR(20) NOT NULL DEFAULT 'Pending',
  `ScheduledAt` DATETIME(0) NULL, `PickupAddress` VARCHAR(500) NULL, `ReturnAddress` VARCHAR(500) NULL,
  `ActualPetPickupAt` DATETIME(0) NULL, `ActualPetReturnedAt` DATETIME(0) NULL,
  `ClientArrivedAt` DATETIME(0) NULL, `ClientExitedAt` DATETIME(0) NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`MoccaeVisitId`),
  CONSTRAINT `FK_MoccaeVisits_PostBookings` FOREIGN KEY (`PostBookingId`) REFERENCES `PostBookings` (`PostBookingId`),
  CONSTRAINT `FK_MoccaeVisits_Tasks` FOREIGN KEY (`TaskId`) REFERENCES `PostBookingTasks` (`TaskId`),
  CONSTRAINT `CK_MoccaeVisits_Arrangement` CHECK (`VisitArrangement` IN ('SandyPawsTaxi','ClientOfficeVisit')),
  CONSTRAINT `CK_MoccaeVisits_Confirm` CHECK (`ClientConfirmationStatus` IN ('Pending','Confirmed','Declined')),
  CONSTRAINT `CK_MoccaeVisits_TaxiFields` CHECK (`VisitArrangement` <> 'SandyPawsTaxi' OR (`ClientArrivedAt` IS NULL AND `ClientExitedAt` IS NULL)),
  CONSTRAINT `CK_MoccaeVisits_OfficeFields` CHECK (`VisitArrangement` <> 'ClientOfficeVisit' OR (`ActualPetPickupAt` IS NULL AND `ActualPetReturnedAt` IS NULL)),
  CONSTRAINT `CK_MoccaeVisits_PickupNeedsPro` CHECK (`ActualPetPickupAt` IS NULL OR `TaskId` IS NOT NULL),
  CONSTRAINT `CK_MoccaeVisits_TaxiOrder` CHECK (`ActualPetPickupAt` IS NULL OR `ActualPetReturnedAt` IS NULL OR `ActualPetReturnedAt` >= `ActualPetPickupAt`),
  CONSTRAINT `CK_MoccaeVisits_OfficeOrder` CHECK (`ClientArrivedAt` IS NULL OR `ClientExitedAt` IS NULL OR `ClientExitedAt` >= `ClientArrivedAt`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `MoccaeVisitPets` (
  `MoccaeVisitPetId` INT NOT NULL AUTO_INCREMENT, `MoccaeVisitId` INT NOT NULL, `PetId` INT NOT NULL,
  `InspectionCompletedAt` DATETIME(0) NULL, `ApprovalStatus` VARCHAR(20) NOT NULL DEFAULT 'Pending',
  `DecisionAt` DATETIME(0) NULL, `Notes` VARCHAR(500) NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`MoccaeVisitPetId`),
  CONSTRAINT `FK_MoccaeVisitPets_Visits` FOREIGN KEY (`MoccaeVisitId`) REFERENCES `MoccaeVisits` (`MoccaeVisitId`),
  CONSTRAINT `FK_MoccaeVisitPets_Pets` FOREIGN KEY (`PetId`) REFERENCES `Pets` (`PetId`),
  UNIQUE KEY `UQ_MoccaeVisitPets_Visit_Pet` (`MoccaeVisitId`,`PetId`),
  CONSTRAINT `CK_MoccaeVisitPets_Status` CHECK (`ApprovalStatus` IN ('Pending','Approved','NotApproved')),
  CONSTRAINT `CK_MoccaeVisitPets_Decision` CHECK ((`ApprovalStatus`='Pending' AND `DecisionAt` IS NULL) OR (`ApprovalStatus` IN ('Approved','NotApproved') AND `DecisionAt` IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `FlightDayCheckIns` (
  `FlightDayCheckInId` INT NOT NULL AUTO_INCREMENT, `JourneyId` INT NOT NULL,
  `ClientConfirmationStatus` VARCHAR(20) NOT NULL DEFAULT 'Pending', `ClientConfirmedAt` DATETIME(0) NULL,
  `AirportAssistanceRequired` TINYINT(1) NULL, `TaxiRequired` TINYINT(1) NULL,
  `CargoCheckInChoice` VARCHAR(25) NULL, `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`FlightDayCheckInId`), UNIQUE KEY `UQ_FlightDayCheckIns_JourneyId` (`JourneyId`),
  CONSTRAINT `FK_FlightDayCheckIns_Journeys` FOREIGN KEY (`JourneyId`) REFERENCES `ExportJourneys` (`JourneyId`),
  CONSTRAINT `CK_FlightDayCheckIns_Confirm` CHECK (`ClientConfirmationStatus` IN ('Pending','Confirmed','Declined')),
  CONSTRAINT `CK_FlightDayCheckIns_ConfirmedAt` CHECK (`ClientConfirmationStatus` <> 'Confirmed' OR `ClientConfirmedAt` IS NOT NULL),
  CONSTRAINT `CK_FlightDayCheckIns_CargoChoice` CHECK (`CargoCheckInChoice` IS NULL OR `CargoCheckInChoice` IN ('SandyPawsPickup','ClientSelfCheckIn'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `AirportTransfers` (
  `AirportTransferId` INT NOT NULL AUTO_INCREMENT, `FlightDayCheckInId` INT NOT NULL,
  `TransferType` VARCHAR(25) NOT NULL, `TaskId` INT NULL, `ScheduledPickupAt` DATETIME(0) NULL,
  `PickupAddress` VARCHAR(500) NOT NULL, `DropOffAirportCode` CHAR(3) NOT NULL,
  `DropOffTerminal` VARCHAR(100) NULL, `TravellerCount` SMALLINT NULL, `LuggageCount` SMALLINT NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`AirportTransferId`),
  CONSTRAINT `FK_AirportTransfers_CheckIns` FOREIGN KEY (`FlightDayCheckInId`) REFERENCES `FlightDayCheckIns` (`FlightDayCheckInId`),
  CONSTRAINT `FK_AirportTransfers_Tasks` FOREIGN KEY (`TaskId`) REFERENCES `PostBookingTasks` (`TaskId`),
  CONSTRAINT `CK_AirportTransfers_Type` CHECK (`TransferType` IN ('PassengerTaxi','CargoPetPickup')),
  CONSTRAINT `CK_AirportTransfers_Airport` CHECK (`DropOffAirportCode` REGEXP '^[A-Z]{3}$'),
  CONSTRAINT `CK_AirportTransfers_Counts` CHECK ((`TravellerCount` IS NULL OR `TravellerCount` >= 0) AND (`LuggageCount` IS NULL OR `LuggageCount` >= 0))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `AirportTransferPets` (
  `AirportTransferPetId` INT NOT NULL AUTO_INCREMENT, `AirportTransferId` INT NOT NULL,
  `JourneyPetId` INT NOT NULL, `TravelCrateSize` VARCHAR(100) NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`AirportTransferPetId`),
  CONSTRAINT `FK_AirportTransferPets_Transfers` FOREIGN KEY (`AirportTransferId`) REFERENCES `AirportTransfers` (`AirportTransferId`),
  CONSTRAINT `FK_AirportTransferPets_JourneyPets` FOREIGN KEY (`JourneyPetId`) REFERENCES `JourneyPets` (`JourneyPetId`),
  UNIQUE KEY `UQ_AirportTransferPets_Transfer_Pet` (`AirportTransferId`,`JourneyPetId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `LandTransportDetails` (
  `LandTransportDetailId` INT NOT NULL AUTO_INCREMENT, `JourneyId` INT NOT NULL,
  `DepartureLocation` VARCHAR(500) NULL, `ArrivalLocation` VARCHAR(500) NULL,
  `ScheduledDepartureAt` DATETIME(0) NULL, `ScheduledArrivalAt` DATETIME(0) NULL,
  `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`LandTransportDetailId`), UNIQUE KEY `UQ_LandTransportDetails_JourneyId` (`JourneyId`),
  CONSTRAINT `FK_LandTransportDetails_Journeys` FOREIGN KEY (`JourneyId`) REFERENCES `ExportJourneys` (`JourneyId`),
  CONSTRAINT `CK_LandTransportDetails_TimeOrder` CHECK (`ScheduledDepartureAt` IS NULL OR `ScheduledArrivalAt` IS NULL OR `ScheduledArrivalAt` >= `ScheduledDepartureAt`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `DestinationHolidays` (
  `DestinationHolidayId` INT NOT NULL AUTO_INCREMENT, `CountryCode` CHAR(2) NOT NULL,
  `RegionOrCity` VARCHAR(100) NULL, `LocalDate` DATE NOT NULL, `HolidayName` VARCHAR(150) NOT NULL,
  `CreatedByUserId` INT NOT NULL, `CreatedAt` DATETIME(3) NOT NULL DEFAULT (UTC_TIMESTAMP(3)),
  PRIMARY KEY (`DestinationHolidayId`),
  CONSTRAINT `FK_DestinationHolidays_CreatedBy` FOREIGN KEY (`CreatedByUserId`) REFERENCES `Users` (`UserId`),
  CONSTRAINT `CK_DestinationHolidays_Country` CHECK (`CountryCode` REGEXP '^[A-Z]{2}$'),
  UNIQUE KEY `UQ_DestinationHolidays_Entry` (`CountryCode`,`RegionOrCity`,`LocalDate`,`HolidayName`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
