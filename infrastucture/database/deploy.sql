-- Fresh application database only. Run SQLCMD from this directory, with -b.
-- Database creation, settings, principals and permissions are external.
:On Error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;

IF DB_NAME() IN (N'master', N'model', N'msdb', N'tempdb')
    THROW 51000, 'Do not bootstrap a system database.', 1;
IF ISNULL(HAS_PERMS_BY_NAME(DB_NAME(), 'DATABASE', 'VIEW DEFINITION'), 0) <> 1
    THROW 51003, 'Bootstrap requires full schema visibility.', 1;
IF EXISTS (SELECT 1 FROM sys.objects WHERE is_ms_shipped = 0)
    THROW 51001, 'Bootstrap requires an empty database. Use an incremental migration for existing databases.', 1;
IF NOT EXISTS (
    SELECT 1 FROM sys.databases
    WHERE database_id = DB_ID()
      AND compatibility_level = 170
      AND collation_name = N'SQL_Latin1_General_CP1_CI_AS'
      AND is_read_committed_snapshot_on = 1
      AND snapshot_isolation_state_desc = N'ON'
)
    THROW 51002, 'Configure target database compatibility, collation and snapshot options before bootstrap.', 1;

BEGIN TRANSACTION;
GO
:r ./baseline/01_users.sql
GO
:r ./baseline/02_jobs.sql
GO
:r ./baseline/03_locations.sql
GO
:r ./baseline/04_application_history.sql
GO
:r ./baseline/05_enrichment.sql
GO
:r ./baseline/06_compatibility.sql
GO
:r ./baseline/07_analytics.sql
GO
:r ./baseline/08_system_config.sql
GO
:r ./baseline/09_cross_domain_constraints.sql
GO
COMMIT TRANSACTION;
GO
PRINT 'Ehestifter consolidated application schema created.';
GO
