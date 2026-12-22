-- Keep the history index narrow for company insights and status reports.
-- Apply this migration to the Jobs Azure SQL database during low traffic.
-- Do not copy the event payload (Details) into the index.
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @table_id int = OBJECT_ID(N'dbo.JobOfferingHistory', N'U');
DECLARE @index_id int;
DECLARE @keys nvarchar(4000);
DECLARE @includes nvarchar(4000);

IF @table_id IS NULL
    THROW 51040, 'dbo.JobOfferingHistory does not exist.', 1;

SELECT @index_id = i.index_id
FROM sys.indexes AS i
WHERE i.object_id = @table_id
  AND i.name = N'IX_JobOfferingHistory_Actor_Timestamp';

IF @index_id IS NULL
BEGIN
    -- Seek by user. Keep Timestamp as a key for date-range reports.
    CREATE NONCLUSTERED INDEX IX_JobOfferingHistory_Actor_Timestamp
        ON dbo.JobOfferingHistory (ActorId, Timestamp)
        INCLUDE (JobOfferingId, ActorType, Action);

    PRINT 'Created the narrow history actor index.';
END
ELSE
BEGIN
    -- Never replace an index that has an unexpected definition.
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes AS i
        WHERE i.object_id = @table_id
          AND i.index_id = @index_id
          AND i.type = 2
          AND i.is_unique = 0
          AND i.is_disabled = 0
          AND i.is_hypothetical = 0
          AND i.has_filter = 0
    )
        THROW 51041, 'The history actor index has an unexpected type or state.', 1;

    SELECT @keys = STRING_AGG(
        CONCAT(ic.key_ordinal, N':', c.name, N':', ic.is_descending_key), N','
    ) WITHIN GROUP (ORDER BY ic.key_ordinal)
    FROM sys.index_columns AS ic
    JOIN sys.columns AS c
        ON c.object_id = ic.object_id AND c.column_id = ic.column_id
    WHERE ic.object_id = @table_id
      AND ic.index_id = @index_id
      AND ic.key_ordinal > 0;

    SELECT @includes = STRING_AGG(c.name, N',')
        WITHIN GROUP (ORDER BY c.name)
    FROM sys.index_columns AS ic
    JOIN sys.columns AS c
        ON c.object_id = ic.object_id AND c.column_id = ic.column_id
    WHERE ic.object_id = @table_id
      AND ic.index_id = @index_id
      AND ic.is_included_column = 1;

    IF COALESCE(@keys, N'') <> N'1:ActorId:0,2:Timestamp:0'
        THROW 51042, 'The history actor index has unexpected keys.', 1;

    IF @includes = N'Action,ActorType,JobOfferingId'
    BEGIN
        PRINT 'The narrow history actor index already exists. No change made.';
    END
    ELSE IF @includes = N'Action,Details,JobOfferingId'
    BEGIN
        -- Replace the legacy index. Do not include the large Details column.
        CREATE NONCLUSTERED INDEX IX_JobOfferingHistory_Actor_Timestamp
            ON dbo.JobOfferingHistory (ActorId, Timestamp)
            INCLUDE (JobOfferingId, ActorType, Action)
            WITH (DROP_EXISTING = ON);

        PRINT 'Replaced the legacy history actor index with a narrow index.';
    END
    ELSE
        THROW 51043, 'The history actor index has unexpected included columns.', 1;
END;
