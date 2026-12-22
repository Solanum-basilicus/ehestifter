-- Bootstrap only: current application schema captured 2026-12-22.

CREATE TABLE [dbo].[JobOfferingHistory] (
    [Id] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF__JobOfferingH__Id__75A278F5] DEFAULT (newid()),
    [JobOfferingId] UNIQUEIDENTIFIER NULL,
    [Timestamp] DATETIME2(7) NULL CONSTRAINT [DF__JobOfferi__Times__778AC167] DEFAULT (sysdatetime()),
    [ActorType] NVARCHAR(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [ActorId] UNIQUEIDENTIFIER NULL,
    [Action] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [Details] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    CONSTRAINT [PK__JobOffer__3214EC07C0CB321C] PRIMARY KEY CLUSTERED ([Id] ASC)
);

CREATE NONCLUSTERED INDEX [IX_JobOfferingHistory_JobOfferingId_Timestamp]
    ON [dbo].[JobOfferingHistory] ([JobOfferingId] ASC, [Timestamp] DESC);

CREATE NONCLUSTERED INDEX [IX_JobOfferingHistory_Actor_Timestamp]
    ON [dbo].[JobOfferingHistory] ([ActorId] ASC, [Timestamp] ASC)
    INCLUDE ([JobOfferingId], [ActorType], [Action]);

CREATE TABLE [dbo].[UserJobStatus] (
    [Id] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF__UserJobStatu__Id__160F4887] DEFAULT (newid()),
    [JobOfferingId] UNIQUEIDENTIFIER NOT NULL,
    [UserId] UNIQUEIDENTIFIER NOT NULL,
    [Status] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [Comment] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [LastUpdated] DATETIME2(7) NULL CONSTRAINT [DF__UserJobSt__LastU__18EBB532] DEFAULT (sysdatetime()),
    CONSTRAINT [PK__UserJobS__3214EC07E1013079] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UX_UserJobStatus_Unique] UNIQUE NONCLUSTERED ([JobOfferingId] ASC, [UserId] ASC)
);

CREATE UNIQUE NONCLUSTERED INDEX [UX_UserJobStatus_Job_User]
    ON [dbo].[UserJobStatus] ([JobOfferingId] ASC, [UserId] ASC);

CREATE NONCLUSTERED INDEX [IX_UserJobStatus_User]
    ON [dbo].[UserJobStatus] ([UserId] ASC);

CREATE NONCLUSTERED INDEX [IX_UserJobStatus_UserJob_Incl]
    ON [dbo].[UserJobStatus] ([UserId] ASC, [JobOfferingId] ASC)
    INCLUDE ([Status], [LastUpdated]);

CREATE NONCLUSTERED INDEX [IX_UserJobStatus_JobUser_Incl]
    ON [dbo].[UserJobStatus] ([JobOfferingId] ASC, [UserId] ASC)
    INCLUDE ([Status], [LastUpdated]);
