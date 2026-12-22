-- Bootstrap only: current application schema captured 2026-12-22.

CREATE TABLE [dbo].[EnrichmentRuns] (
    [RunId] UNIQUEIDENTIFIER NOT NULL,
    [EnricherType] NVARCHAR(128) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [SubjectKey] NVARCHAR(256) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [JobOfferingId] UNIQUEIDENTIFIER NOT NULL,
    [UserId] UNIQUEIDENTIFIER NOT NULL,
    [Status] NVARCHAR(32) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL CONSTRAINT [CK_EnrichmentRuns_Status] CHECK ([Status]='Expired' OR [Status]='Superseded' OR [Status]='Failed' OR [Status]='Succeeded' OR [Status]='Leased' OR [Status]='Queued' OR [Status]='Pending'),
    [RequestedAt] DATETIME2(7) NULL,
    [QueuedAt] DATETIME2(7) NULL,
    [LeasedAt] DATETIME2(7) NULL,
    [LeaseUntil] DATETIME2(7) NULL,
    [LeaseToken] UNIQUEIDENTIFIER NULL,
    [CVVersionId] NVARCHAR(64) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [InputSnapshotBlobPath] NVARCHAR(500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [EnrichmentAttributesJson] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL CONSTRAINT [CK_EnrichmentRuns_Attrs_IsJson] CHECK ([EnrichmentAttributesJson] IS NULL OR isjson([EnrichmentAttributesJson])=(1)),
    [ResultJson] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL CONSTRAINT [CK_EnrichmentRuns_Result_IsJson] CHECK ([ResultJson] IS NULL OR isjson([ResultJson])=(1)),
    [ErrorCode] NVARCHAR(64) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [ErrorMessage] NVARCHAR(1024) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [CompletedAt] DATETIME2(7) NULL,
    [UpdatedAt] DATETIME2(7) NULL,
    [RowVer] ROWVERSION NOT NULL,
    CONSTRAINT [PK_EnrichmentRuns] PRIMARY KEY CLUSTERED ([RunId] ASC)
);

CREATE NONCLUSTERED INDEX [IX_EnrichmentRuns_Subject_Latest]
    ON [dbo].[EnrichmentRuns] ([EnricherType] ASC, [SubjectKey] ASC, [RequestedAt] DESC)
    INCLUDE ([RunId], [Status], [CompletedAt], [ErrorCode], [ErrorMessage]);

CREATE UNIQUE NONCLUSTERED INDEX [UX_EnrichmentRuns_Active]
    ON [dbo].[EnrichmentRuns] ([EnricherType] ASC, [SubjectKey] ASC)
    WHERE ([Status] IN ('Pending', 'Queued', 'Leased'));

CREATE NONCLUSTERED INDEX [IX_EnrichmentRuns_JobUser]
    ON [dbo].[EnrichmentRuns] ([JobOfferingId] ASC, [UserId] ASC, [RequestedAt] DESC)
    INCLUDE ([RunId], [EnricherType], [Status], [CompletedAt]);

CREATE TABLE [dbo].[EnrichmentOutbox] (
    [OutboxId] UNIQUEIDENTIFIER NOT NULL,
    [EventType] NVARCHAR(128) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [AggregateId] UNIQUEIDENTIFIER NOT NULL,
    [CreatedAt] DATETIMEOFFSET(7) NOT NULL,
    [PayloadJson] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL CONSTRAINT [CK_EnrichmentOutbox_Payload_IsJson] CHECK (isjson([PayloadJson])=(1)),
    [PublishedAt] DATETIMEOFFSET(7) NULL,
    [PublishAttempts] INT NOT NULL CONSTRAINT [DF_EnrichmentOutbox_Attempts] DEFAULT ((0)),
    [LastPublishError] NVARCHAR(2000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [LockedUntil] DATETIMEOFFSET(7) NULL,
    [LockToken] UNIQUEIDENTIFIER NULL,
    CONSTRAINT [PK_EnrichmentOutbox] PRIMARY KEY CLUSTERED ([OutboxId] ASC)
);

CREATE NONCLUSTERED INDEX [IX_EnrichmentOutbox_Unpublished]
    ON [dbo].[EnrichmentOutbox] ([PublishedAt] ASC, [CreatedAt] ASC)
    INCLUDE ([EventType], [AggregateId], [PublishAttempts], [LockedUntil]);

CREATE TABLE [dbo].[EnrichmentProjectionDispatch] (
    [DispatchId] UNIQUEIDENTIFIER NOT NULL,
    [RunId] UNIQUEIDENTIFIER NOT NULL,
    [EnricherType] NVARCHAR(128) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [ProjectionType] NVARCHAR(128) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [TargetDomain] NVARCHAR(64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [TargetKey] NVARCHAR(256) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [Status] NVARCHAR(32) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL CONSTRAINT [CK_EnrichmentProjectionDispatch_Status] CHECK ([Status]='Skipped' OR [Status]='DeadLetter' OR [Status]='Failed' OR [Status]='Delivered' OR [Status]='Pending'),
    [AttemptCount] INT NOT NULL CONSTRAINT [DF_EnrichmentProjectionDispatch_AttemptCount] DEFAULT ((0)),
    [LastAttemptAt] DATETIMEOFFSET(7) NULL,
    [NextAttemptAt] DATETIMEOFFSET(7) NULL,
    [PayloadJson] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [LastError] NVARCHAR(2000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [CreatedAt] DATETIMEOFFSET(7) NOT NULL,
    [UpdatedAt] DATETIMEOFFSET(7) NOT NULL,
    CONSTRAINT [PK_EnrichmentProjectionDispatch] PRIMARY KEY CLUSTERED ([DispatchId] ASC),
    CONSTRAINT [UQ_EnrichmentProjectionDispatch_Run_ProjectionType] UNIQUE NONCLUSTERED ([RunId] ASC, [ProjectionType] ASC)
);

CREATE NONCLUSTERED INDEX [IX_EnrichmentProjectionDispatch_Status_NextAttemptAt]
    ON [dbo].[EnrichmentProjectionDispatch] ([Status] ASC, [NextAttemptAt] ASC);

CREATE NONCLUSTERED INDEX [IX_EnrichmentProjectionDispatch_TargetDomain_Status_NextAttemptAt]
    ON [dbo].[EnrichmentProjectionDispatch] ([TargetDomain] ASC, [Status] ASC, [NextAttemptAt] ASC);

CREATE TABLE [dbo].[EnrichmentResults] (
    [Id] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF__EnrichmentRe__Id__09A971A2] DEFAULT (newid()),
    [JobOfferingId] UNIQUEIDENTIFIER NOT NULL,
    [EnricherName] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [ResultJson] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [Status] NVARCHAR(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [ExecutedAt] DATETIME2(7) NULL CONSTRAINT [DF__Enrichmen__Execu__0B91BA14] DEFAULT (sysdatetime()),
    CONSTRAINT [PK__Enrichme__3214EC07C39674CB] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UX_Enrichment_Uniqueness] UNIQUE NONCLUSTERED ([JobOfferingId] ASC, [EnricherName] ASC, [ExecutedAt] ASC)
);

CREATE NONCLUSTERED INDEX [IX_Enrichment_LatestPerEnricher]
    ON [dbo].[EnrichmentResults] ([JobOfferingId] ASC, [EnricherName] ASC, [ExecutedAt] DESC);
