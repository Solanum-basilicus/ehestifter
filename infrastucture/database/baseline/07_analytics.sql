-- Bootstrap only: current application schema captured 2026-12-22.

CREATE TABLE [dbo].[AnalyticsEvents] (
    [EventId] UNIQUEIDENTIFIER NOT NULL,
    [OccurredAtUtc] DATETIME2(3) NOT NULL,
    [ReceivedAtUtc] DATETIME2(3) NOT NULL CONSTRAINT [DF_AnalyticsEvents_ReceivedAtUtc] DEFAULT (sysutcdatetime()),
    [SourceDomain] NVARCHAR(40) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [SourceSurface] NVARCHAR(40) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [UserId] UNIQUEIDENTIFIER NULL,
    [DistinctId] NVARCHAR(128) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [EventName] NVARCHAR(80) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [SubjectType] NVARCHAR(40) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [SubjectId] NVARCHAR(80) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [CorrelationId] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [ProducerEventId] NVARCHAR(120) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [SchemaVersion] INT NOT NULL,
    [PropertiesJson] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    CONSTRAINT [PK_AnalyticsEvents] PRIMARY KEY CLUSTERED ([EventId] ASC)
);

CREATE NONCLUSTERED INDEX [IX_AnalyticsEvents_OccurredAtUtc]
    ON [dbo].[AnalyticsEvents] ([OccurredAtUtc] ASC);

CREATE NONCLUSTERED INDEX [IX_AnalyticsEvents_UserId_OccurredAtUtc]
    ON [dbo].[AnalyticsEvents] ([UserId] ASC, [OccurredAtUtc] ASC);

CREATE UNIQUE NONCLUSTERED INDEX [UX_AnalyticsEvents_SourceDomain_ProducerEventId]
    ON [dbo].[AnalyticsEvents] ([SourceDomain] ASC, [ProducerEventId] ASC)
    WHERE ([ProducerEventId] IS NOT NULL);

CREATE NONCLUSTERED INDEX [IX_AnalyticsEvents_EventName_OccurredAtUtc]
    ON [dbo].[AnalyticsEvents] ([EventName] ASC, [OccurredAtUtc] ASC);

CREATE TABLE [dbo].[AnalyticsDispatch] (
    [DispatchId] UNIQUEIDENTIFIER NOT NULL,
    [EventId] UNIQUEIDENTIFIER NOT NULL,
    [Sink] NVARCHAR(40) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL CONSTRAINT [CK_AnalyticsDispatch_Sink] CHECK ([Sink]='mixpanel'),
    [Status] NVARCHAR(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL CONSTRAINT [CK_AnalyticsDispatch_Status] CHECK ([Status]='disabled' OR [Status]='dead' OR [Status]='retry' OR [Status]='sent' OR [Status]='sending' OR [Status]='pending'),
    [AttemptCount] INT NOT NULL CONSTRAINT [DF_AnalyticsDispatch_AttemptCount] DEFAULT ((0)),
    [NextAttemptAtUtc] DATETIME2(3) NOT NULL,
    [LastAttemptAtUtc] DATETIME2(3) NULL,
    [SentAtUtc] DATETIME2(3) NULL,
    [LastErrorCode] NVARCHAR(80) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [LastErrorJson] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    CONSTRAINT [PK_AnalyticsDispatch] PRIMARY KEY CLUSTERED ([DispatchId] ASC)
);

CREATE UNIQUE NONCLUSTERED INDEX [UX_AnalyticsDispatch_Sink_EventId]
    ON [dbo].[AnalyticsDispatch] ([Sink] ASC, [EventId] ASC);

CREATE NONCLUSTERED INDEX [IX_AnalyticsDispatch_Sink_Status_NextAttemptAtUtc]
    ON [dbo].[AnalyticsDispatch] ([Sink] ASC, [Status] ASC, [NextAttemptAtUtc] ASC);

CREATE NONCLUSTERED INDEX [IX_AnalyticsDispatch_Status_LastAttemptAtUtc]
    ON [dbo].[AnalyticsDispatch] ([Status] ASC, [LastAttemptAtUtc] ASC);
