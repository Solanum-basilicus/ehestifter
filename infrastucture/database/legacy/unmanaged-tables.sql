-- Reference only: excluded from Ehestifter application bootstrap.
-- Do not run these statements against production.

CREATE TABLE [dbo].[JobOfferingsOld] (
    [Id] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF__JobOfferings__Id__6FE99F9F] DEFAULT (newid()),
    [Source] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [ExternalId] NVARCHAR(200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [Url] NVARCHAR(1000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [ApplyUrl] NVARCHAR(1000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [HiringCompanyName] NVARCHAR(300) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [PostingCompanyName] NVARCHAR(300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [Title] NVARCHAR(300) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [Country] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [Locality] NVARCHAR(300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [RemoteType] NVARCHAR(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [Description] TEXT COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [PostedDate] DATETIME2(7) NULL,
    [FirstSeenAt] DATETIME2(7) NULL CONSTRAINT [DF__JobOfferi__First__70DDC3D8] DEFAULT (sysdatetime()),
    [LastSeenAt] DATETIME2(7) NULL,
    [RepostCount] INT NULL CONSTRAINT [DF__JobOfferi__Repos__71D1E811] DEFAULT ((0)),
    [CreatedAt] DATETIME2(7) NULL CONSTRAINT [DF__JobOfferi__Creat__72C60C4A] DEFAULT (sysdatetime()),
    [UpdatedAt] DATETIME2(7) NULL,
    [IsDeleted] BIT NOT NULL CONSTRAINT [DF_JobOfferingsOld_IsDeleted] DEFAULT ((0)),
    CONSTRAINT [PK__JobOffer__3214EC076926F0B9] PRIMARY KEY CLUSTERED ([Id] ASC)
);

CREATE UNIQUE NONCLUSTERED INDEX [UX_JobOfferings_Source_ExternalId]
    ON [dbo].[JobOfferingsOld] ([Source] ASC, [ExternalId] ASC);

CREATE TABLE [dbo].[news_items] (
    [id] UNIQUEIDENTIFIER NOT NULL,
    [headline] NVARCHAR(500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [url] NVARCHAR(1000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [publish_date] DATETIME NULL,
    [comment] NVARCHAR(500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [source] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [status] NVARCHAR(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [inserted_at] DATETIME NULL CONSTRAINT [DF__news_item__inser__5CD6CB2B] DEFAULT (getdate()),
    [updated_at] DATETIME NULL,
    CONSTRAINT [PK__news_ite__3213E83FD1283664] PRIMARY KEY CLUSTERED ([id] ASC)
);
