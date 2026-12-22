-- Bootstrap only: current application schema captured 2026-12-22.

CREATE TABLE [dbo].[Users] (
    [Id] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF__Users__Id__7B5B524B] DEFAULT (newid()),
    [B2CObjectId] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [TelegramId] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [Email] NVARCHAR(256) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [Role] NVARCHAR(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL CONSTRAINT [DF__Users__Role__7C4F7684] DEFAULT ('user'),
    [Username] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [CreatedAt] DATETIME2(7) NULL CONSTRAINT [DF__Users__CreatedAt__7D439ABD] DEFAULT (sysdatetime()),
    [TelegramUserId] BIGINT NULL,
    [TelegramLinkedAt] DATETIME2(7) NULL,
    [TelegramLinkCode] NVARCHAR(16) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    CONSTRAINT [PK__Users__3214EC0731A6FE9C] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UQ__Users__B14A0500153E7ED5] UNIQUE NONCLUSTERED ([B2CObjectId] ASC)
);

CREATE UNIQUE NONCLUSTERED INDEX [IX_Users_TelegramUserId]
    ON [dbo].[Users] ([TelegramUserId] ASC)
    WHERE ([TelegramUserId] IS NOT NULL);

CREATE UNIQUE NONCLUSTERED INDEX [IX_Users_TelegramLinkCode]
    ON [dbo].[Users] ([TelegramLinkCode] ASC)
    WHERE ([TelegramLinkCode] IS NOT NULL);

CREATE TABLE [dbo].[UserPreferences] (
    [UserId] UNIQUEIDENTIFIER NOT NULL,
    [CVBlobPath] NVARCHAR(500) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [LastUpdated] DATETIME2(7) NULL CONSTRAINT [DF__UserPrefe__LastU__01142BA1] DEFAULT (sysdatetime()),
    [CVTextBlobPath] NVARCHAR(500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [CVVersionId] NVARCHAR(64) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    CONSTRAINT [PK__UserPref__1788CC4CD999E070] PRIMARY KEY CLUSTERED ([UserId] ASC)
);

CREATE TABLE [dbo].[UserPreferenceFilters] (
    [Id] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF__UserPreferen__Id__03F0984C] DEFAULT (newid()),
    [UserId] UNIQUEIDENTIFIER NULL,
    [FilterText] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [NormalizedJson] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [CreatedAt] DATETIME2(7) NULL CONSTRAINT [DF__UserPrefe__Creat__05D8E0BE] DEFAULT (sysdatetime()),
    [LastUsedAt] DATETIME2(7) NULL,
    CONSTRAINT [PK__UserPref__3214EC0734FA56F6] PRIMARY KEY CLUSTERED ([Id] ASC)
);

CREATE TABLE [dbo].[UserDiscoveryPreferences] (
    [UserId] UNIQUEIDENTIFIER NOT NULL,
    [SchemaVersion] INT NOT NULL CONSTRAINT [CK_UserDiscoveryPreferences_SchemaVersion] CHECK ([SchemaVersion]>=(1)),
    [PreferencesJson] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL CONSTRAINT [CK_UserDiscoveryPreferences_Json] CHECK (isjson([PreferencesJson])=(1)),
    [LastUpdated] DATETIME2(3) NOT NULL CONSTRAINT [DF_UserDiscoveryPreferences_LastUpdated] DEFAULT (sysutcdatetime()),
    CONSTRAINT [PK_UserDiscoveryPreferences] PRIMARY KEY CLUSTERED ([UserId] ASC)
);
