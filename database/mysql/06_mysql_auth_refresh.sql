USE `sandypawscrm`;

ALTER TABLE `Users`
  ADD COLUMN IF NOT EXISTS `IsActive` TINYINT(1) NOT NULL DEFAULT 1;

CREATE TABLE IF NOT EXISTS `RefreshSessions` (
  `SessionId` CHAR(36) NOT NULL,
  `UserId` INT NOT NULL,
  `TokenHash` CHAR(64) NOT NULL,
  `IssuedAt` DATETIME(3) NOT NULL,
  `ExpiresAt` DATETIME(3) NOT NULL,
  `RevokedAt` DATETIME(3) NULL,
  `ReplacedByTokenHash` CHAR(64) NULL,
  PRIMARY KEY (`SessionId`),
  UNIQUE KEY `UQ_RefreshSessions_TokenHash` (`TokenHash`),
  KEY `IX_RefreshSessions_UserId` (`UserId`),
  KEY `IX_RefreshSessions_ExpiresAt` (`ExpiresAt`),
  CONSTRAINT `FK_RefreshSessions_User` FOREIGN KEY (`UserId`) REFERENCES `Users` (`UserId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
