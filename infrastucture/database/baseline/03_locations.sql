-- Bootstrap only: current application schema captured 2026-12-22.

CREATE TABLE [dbo].[JobOfferingLocations] (
    [Id] BIGINT IDENTITY(1,1) NOT NULL,
    [JobOfferingId] UNIQUEIDENTIFIER NOT NULL,
    [CountryName] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [CountryCode] CHAR(2) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [CityName] NVARCHAR(300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [Region] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    CONSTRAINT [PK_JobOfferingLocations] PRIMARY KEY CLUSTERED ([Id] ASC)
);

CREATE UNIQUE NONCLUSTERED INDEX [UX_Locations_NoCity]
    ON [dbo].[JobOfferingLocations] ([JobOfferingId] ASC, [CountryName] ASC)
    WHERE ([CityName] IS NULL);

CREATE UNIQUE NONCLUSTERED INDEX [UX_Locations_WithCity]
    ON [dbo].[JobOfferingLocations] ([JobOfferingId] ASC, [CountryName] ASC, [CityName] ASC)
    WHERE ([CityName] IS NOT NULL);

CREATE NONCLUSTERED INDEX [IX_Locations_CountryCode]
    ON [dbo].[JobOfferingLocations] ([CountryCode] ASC)
    INCLUDE ([JobOfferingId]);

CREATE NONCLUSTERED INDEX [IX_Locations_CountryName]
    ON [dbo].[JobOfferingLocations] ([CountryName] ASC)
    INCLUDE ([JobOfferingId]);

CREATE NONCLUSTERED INDEX [IX_Locations_CityName]
    ON [dbo].[JobOfferingLocations] ([CityName] ASC, [CountryName] ASC)
    INCLUDE ([JobOfferingId]);

CREATE NONCLUSTERED INDEX [IX_JobOfferingLocations_JobOfferingId_Order]
    ON [dbo].[JobOfferingLocations] ([JobOfferingId] ASC, [CountryName] ASC, [CityName] ASC)
    INCLUDE ([CountryCode], [Region]);

CREATE TABLE [dbo].[JobOfferingLocationsV2] (
    [Id] BIGINT IDENTITY(1,1) NOT NULL,
    [JobOfferingId] UNIQUEIDENTIFIER NOT NULL,
    [LocationKind] VARCHAR(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL CONSTRAINT [CK_JobOfferingLocationsV2_Kind] CHECK ([LocationKind]='globalRegion' OR [LocationKind]='country' OR [LocationKind]='adminRegion' OR [LocationKind]='city'),
    [LocationId] NVARCHAR(64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [DisplayName] NVARCHAR(300) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [CountryCode] CHAR(2) COLLATE SQL_Latin1_General_CP1_CI_AS NULL CONSTRAINT [CK_JobOfferingLocationsV2_CountryCode] CHECK ([CountryCode] IS NULL OR len([CountryCode])=(2) AND [CountryCode]=upper([CountryCode])),
    [SourceLocationV1Id] BIGINT NULL,
    [CatalogVersion] NVARCHAR(64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    CONSTRAINT [PK_JobOfferingLocationsV2] PRIMARY KEY CLUSTERED ([Id] ASC)
);

CREATE UNIQUE NONCLUSTERED INDEX [UX_JobOfferingLocationsV2_JobLocation]
    ON [dbo].[JobOfferingLocationsV2] ([JobOfferingId] ASC, [LocationKind] ASC, [LocationId] ASC);

CREATE NONCLUSTERED INDEX [IX_JobOfferingLocationsV2_LocationJob]
    ON [dbo].[JobOfferingLocationsV2] ([LocationKind] ASC, [LocationId] ASC, [JobOfferingId] ASC)
    INCLUDE ([CountryCode], [DisplayName]);

CREATE TABLE [dbo].[JobOfferingLocationFactsV2] (
    [DirectLocationV2Id] BIGINT NOT NULL,
    [LocationKind] VARCHAR(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL CONSTRAINT [CK_JobOfferingLocationFactsV2_Kind] CHECK ([LocationKind]='globalRegion' OR [LocationKind]='country' OR [LocationKind]='adminRegion' OR [LocationKind]='city'),
    [LocationId] NVARCHAR(64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    CONSTRAINT [PK_JobOfferingLocationFactsV2] PRIMARY KEY CLUSTERED ([DirectLocationV2Id] ASC, [LocationKind] ASC, [LocationId] ASC)
);

CREATE NONCLUSTERED INDEX [IX_JobOfferingLocationFactsV2_LocationBranch]
    ON [dbo].[JobOfferingLocationFactsV2] ([LocationKind] ASC, [LocationId] ASC, [DirectLocationV2Id] ASC);

CREATE TABLE [dbo].[JobOfferingLocationUtcOffsetsV2] (
    [DirectLocationV2Id] BIGINT NOT NULL,
    [UtcOffsetMinutes] SMALLINT NOT NULL,
    CONSTRAINT [PK_JobOfferingLocationUtcOffsetsV2] PRIMARY KEY CLUSTERED ([DirectLocationV2Id] ASC, [UtcOffsetMinutes] ASC)
);

CREATE NONCLUSTERED INDEX [IX_JobOfferingLocationUtcOffsetsV2_OffsetBranch]
    ON [dbo].[JobOfferingLocationUtcOffsetsV2] ([UtcOffsetMinutes] ASC, [DirectLocationV2Id] ASC);

CREATE TABLE [dbo].[JobOfferingWorkTimeConstraintsV2] (
    [Id] BIGINT IDENTITY(1,1) NOT NULL,
    [JobOfferingId] UNIQUEIDENTIFIER NOT NULL,
    [OffsetRangeStartMinutes] SMALLINT NOT NULL,
    [OffsetRangeEndMinutes] SMALLINT NOT NULL,
    CONSTRAINT [CK_JobOfferingWorkTimeConstraintsV2_Order] CHECK ([OffsetRangeStartMinutes]<=[OffsetRangeEndMinutes]),
    CONSTRAINT [PK_JobOfferingWorkTimeConstraintsV2] PRIMARY KEY CLUSTERED ([Id] ASC)
);

CREATE UNIQUE NONCLUSTERED INDEX [UX_JobOfferingWorkTimeConstraintsV2_JobRange]
    ON [dbo].[JobOfferingWorkTimeConstraintsV2] ([JobOfferingId] ASC, [OffsetRangeStartMinutes] ASC, [OffsetRangeEndMinutes] ASC);
