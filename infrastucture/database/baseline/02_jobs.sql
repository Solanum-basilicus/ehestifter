-- Bootstrap only: current application schema captured 2026-12-22.

CREATE TABLE [dbo].[JobOfferings] (
    [Id] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF__JobOfferings__Id__671F4F74] DEFAULT (newid()),
    [FoundOn] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [Provider] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [ProviderTenant] NVARCHAR(200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL CONSTRAINT [DF_JobOfferings_ProviderTenant] DEFAULT (N''),
    [ExternalId] NVARCHAR(200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [Url] NVARCHAR(1000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [ApplyUrl] NVARCHAR(1000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [HiringCompanyName] NVARCHAR(300) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [PostingCompanyName] NVARCHAR(300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [Title] NVARCHAR(300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [RemoteType] NVARCHAR(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL CONSTRAINT [DF_JobOfferings_RemoteType] DEFAULT (N'Unknown'),
    [Description] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [FirstSeenAt] DATETIME2(7) NOT NULL CONSTRAINT [DF_JobOfferings_FirstSeenAt] DEFAULT (sysdatetime()),
    [LastSeenAt] DATETIME2(7) NULL,
    [RepostCount] INT NOT NULL CONSTRAINT [DF_JobOfferings_RepostCount] DEFAULT ((0)),
    [CreatedByUserId] UNIQUEIDENTIFIER NULL,
    [CreatedByAgent] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [ModerationStatus] TINYINT NOT NULL CONSTRAINT [DF_JobOfferings_Moderation] DEFAULT ((0)),
    [ModerationNote] NVARCHAR(1000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [CreatedAt] DATETIME2(7) NOT NULL CONSTRAINT [DF_JobOfferings_CreatedAt] DEFAULT (sysdatetime()),
    [UpdatedAt] DATETIME2(7) NULL,
    [IsDeleted] BIT NOT NULL CONSTRAINT [DF_JobOfferings_IsDeleted] DEFAULT ((0)),
    [AtsVendor] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    CONSTRAINT [PK_JobOfferings] PRIMARY KEY CLUSTERED ([Id] ASC)
);

CREATE UNIQUE NONCLUSTERED INDEX [UX_JobOfferings_ProviderTenantExternalId]
    ON [dbo].[JobOfferings] ([Provider] ASC, [ProviderTenant] ASC, [ExternalId] ASC)
    WHERE ([IsDeleted]=(0));

CREATE NONCLUSTERED INDEX [IX_JobOfferings_HiringCompanyName]
    ON [dbo].[JobOfferings] ([HiringCompanyName] ASC);

CREATE NONCLUSTERED INDEX [IX_JobOfferings_FoundOn_FirstSeen]
    ON [dbo].[JobOfferings] ([FoundOn] ASC, [FirstSeenAt] DESC);

CREATE NONCLUSTERED INDEX [IX_JobOfferings_LastSeen]
    ON [dbo].[JobOfferings] ([LastSeenAt] DESC);

CREATE NONCLUSTERED INDEX [IX_JobOfferings_Active_CreatedAt]
    ON [dbo].[JobOfferings] ([CreatedAt] DESC, [Id] ASC)
    INCLUDE ([UpdatedAt], [CreatedByUserId], [Title], [HiringCompanyName], [PostingCompanyName])
    WHERE ([IsDeleted]=(0));

CREATE NONCLUSTERED INDEX [IX_JobOfferings_Active_UpdatedAt]
    ON [dbo].[JobOfferings] ([UpdatedAt] DESC, [CreatedAt] DESC, [Id] ASC)
    INCLUDE ([CreatedByUserId])
    WHERE ([IsDeleted]=(0));

CREATE NONCLUSTERED INDEX [IX_JobOfferings_Active_CreatedByUser_CreatedAt]
    ON [dbo].[JobOfferings] ([CreatedByUserId] ASC, [CreatedAt] DESC, [Id] ASC)
    INCLUDE ([UpdatedAt])
    WHERE ([IsDeleted]=(0) AND [CreatedByUserId] IS NOT NULL);
