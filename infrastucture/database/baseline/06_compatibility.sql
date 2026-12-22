-- Bootstrap only: current application schema captured 2026-12-22.

CREATE TABLE [dbo].[CompatibilityScores] (
    [Id] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF__Compatibilit__Id__0F624AF8] DEFAULT (newid()),
    [JobOfferingId] UNIQUEIDENTIFIER NOT NULL,
    [UserId] UNIQUEIDENTIFIER NOT NULL,
    [Score] DECIMAL(4,1) NOT NULL CONSTRAINT [CK_CompatibilityScores_Score_Range] CHECK ([Score]>=(0.0) AND [Score]<=(10.0)),
    [Explanation] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [CalculatedAt] DATETIME2(7) NULL CONSTRAINT [DF__Compatibi__Calcu__123EB7A3] DEFAULT (sysdatetime()),
    CONSTRAINT [PK__Compatib__3214EC070A90C442] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UX_Compatibility_Job_User] UNIQUE NONCLUSTERED ([JobOfferingId] ASC, [UserId] ASC)
);

CREATE NONCLUSTERED INDEX [IX_CompatibilityScores_UserJob_Incl]
    ON [dbo].[CompatibilityScores] ([UserId] ASC, [JobOfferingId] ASC)
    INCLUDE ([Score], [CalculatedAt]);

CREATE NONCLUSTERED INDEX [IX_CompatibilityScores_JobUser_Incl]
    ON [dbo].[CompatibilityScores] ([JobOfferingId] ASC, [UserId] ASC)
    INCLUDE ([Score], [CalculatedAt]);
