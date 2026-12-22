-- Bootstrap only: current application schema captured 2026-12-22.

CREATE TABLE [dbo].[SystemConfig] (
    [Key] NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [Value] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [Description] NVARCHAR(500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [UpdatedAt] DATETIME2(7) NULL CONSTRAINT [DF__SystemCon__Updat__1BC821DD] DEFAULT (sysdatetime()),
    CONSTRAINT [PK__SystemCo__C41E028878000280] PRIMARY KEY CLUSTERED ([Key] ASC)
);
