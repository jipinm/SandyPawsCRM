USE SandyPawsCRM;
GO

IF COL_LENGTH(N'dbo.Pets', N'PetName') IS NULL
BEGIN
    ALTER TABLE dbo.Pets ADD PetName NVARCHAR(150) NULL;
END;
GO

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

    IF COL_LENGTH(N'dbo.Pets', N'PetName') IS NULL
        THROW 50104, 'PetName column is missing. Apply migration 004_phase1_pet_name.sql.', 1;

    INSERT INTO dbo.Pets (PreBookingId, PetType, BreedId, PetName)
    SELECT @PreBookingId, j.petType, j.breedId, j.petName
    FROM OPENJSON(@PetsJson) WITH (
        petType NVARCHAR(50) '$.petType',
        breedId INT '$.breedId',
        petName NVARCHAR(150) '$.petName'
    ) j;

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
