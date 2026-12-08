USE `SandyPawsCRM`;

SET @sandy_paws_has_pet_name = (
  SELECT COUNT(*) FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = 'SandyPawsCRM' AND TABLE_NAME = 'Pets' AND COLUMN_NAME = 'PetName'
);
SET @sandy_paws_add_pet_name = IF(
  @sandy_paws_has_pet_name = 0,
  'ALTER TABLE `Pets` ADD COLUMN `PetName` VARCHAR(150) NULL AFTER `BreedId`',
  'SELECT 1'
);
PREPARE sandy_paws_statement FROM @sandy_paws_add_pet_name;
EXECUTE sandy_paws_statement;
DEALLOCATE PREPARE sandy_paws_statement;
