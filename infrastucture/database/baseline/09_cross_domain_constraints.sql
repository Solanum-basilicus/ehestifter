-- Add all foreign keys after their referenced tables exist.
-- All constraints in a new empty database are checked and trusted,
-- including the two enabled but untrusted production foreign keys.

ALTER TABLE [dbo].[AnalyticsDispatch] WITH CHECK ADD CONSTRAINT [FK_AnalyticsDispatch_AnalyticsEvents]
    FOREIGN KEY ([EventId])
    REFERENCES [dbo].[AnalyticsEvents] ([EventId]);

ALTER TABLE [dbo].[CompatibilityScores] WITH CHECK ADD CONSTRAINT [FK__Compatibi__UserI__114A936A]
    FOREIGN KEY ([UserId])
    REFERENCES [dbo].[Users] ([Id]);

ALTER TABLE [dbo].[EnrichmentOutbox] WITH CHECK ADD CONSTRAINT [FK_EnrichmentOutbox_Runs]
    FOREIGN KEY ([AggregateId])
    REFERENCES [dbo].[EnrichmentRuns] ([RunId]);

ALTER TABLE [dbo].[EnrichmentProjectionDispatch] WITH CHECK ADD CONSTRAINT [FK_EnrichmentProjectionDispatch_Run]
    FOREIGN KEY ([RunId])
    REFERENCES [dbo].[EnrichmentRuns] ([RunId]);

ALTER TABLE [dbo].[EnrichmentRuns] WITH CHECK ADD CONSTRAINT [FK_EnrichmentRuns_JobOfferings]
    FOREIGN KEY ([JobOfferingId])
    REFERENCES [dbo].[JobOfferings] ([Id]);

ALTER TABLE [dbo].[EnrichmentRuns] WITH CHECK ADD CONSTRAINT [FK_EnrichmentRuns_Users]
    FOREIGN KEY ([UserId])
    REFERENCES [dbo].[Users] ([Id]);

ALTER TABLE [dbo].[JobOfferingHistory] WITH CHECK ADD CONSTRAINT [FK_JobOfferingHistory_JobOfferings]
    FOREIGN KEY ([JobOfferingId])
    REFERENCES [dbo].[JobOfferings] ([Id]);

ALTER TABLE [dbo].[JobOfferingLocationFactsV2] WITH CHECK ADD CONSTRAINT [FK_JobOfferingLocationFactsV2_DirectLocation]
    FOREIGN KEY ([DirectLocationV2Id])
    REFERENCES [dbo].[JobOfferingLocationsV2] ([Id])
    ON DELETE CASCADE;

ALTER TABLE [dbo].[JobOfferingLocations] WITH CHECK ADD CONSTRAINT [FK_JobOfferingLocations_JobOfferings]
    FOREIGN KEY ([JobOfferingId])
    REFERENCES [dbo].[JobOfferings] ([Id])
    ON DELETE CASCADE;

ALTER TABLE [dbo].[JobOfferingLocationsV2] WITH CHECK ADD CONSTRAINT [FK_JobOfferingLocationsV2_JobOfferings]
    FOREIGN KEY ([JobOfferingId])
    REFERENCES [dbo].[JobOfferings] ([Id])
    ON DELETE CASCADE;

ALTER TABLE [dbo].[JobOfferingLocationUtcOffsetsV2] WITH CHECK ADD CONSTRAINT [FK_JobOfferingLocationUtcOffsetsV2_DirectLocation]
    FOREIGN KEY ([DirectLocationV2Id])
    REFERENCES [dbo].[JobOfferingLocationsV2] ([Id])
    ON DELETE CASCADE;

ALTER TABLE [dbo].[JobOfferings] WITH CHECK ADD CONSTRAINT [FK_JobOfferings_Users]
    FOREIGN KEY ([CreatedByUserId])
    REFERENCES [dbo].[Users] ([Id]);

ALTER TABLE [dbo].[JobOfferingWorkTimeConstraintsV2] WITH CHECK ADD CONSTRAINT [FK_JobOfferingWorkTimeConstraintsV2_JobOfferings]
    FOREIGN KEY ([JobOfferingId])
    REFERENCES [dbo].[JobOfferings] ([Id])
    ON DELETE CASCADE;

ALTER TABLE [dbo].[UserDiscoveryPreferences] WITH CHECK ADD CONSTRAINT [FK_UserDiscoveryPreferences_Users]
    FOREIGN KEY ([UserId])
    REFERENCES [dbo].[Users] ([Id])
    ON DELETE CASCADE;

ALTER TABLE [dbo].[UserJobStatus] WITH CHECK ADD CONSTRAINT [FK__UserJobSt__UserI__17F790F9]
    FOREIGN KEY ([UserId])
    REFERENCES [dbo].[Users] ([Id]);

ALTER TABLE [dbo].[UserJobStatus] WITH CHECK ADD CONSTRAINT [FK_UserJobStatus_JobOfferings]
    FOREIGN KEY ([JobOfferingId])
    REFERENCES [dbo].[JobOfferings] ([Id]);

ALTER TABLE [dbo].[UserPreferenceFilters] WITH CHECK ADD CONSTRAINT [FK__UserPrefe__UserI__04E4BC85]
    FOREIGN KEY ([UserId])
    REFERENCES [dbo].[Users] ([Id]);

ALTER TABLE [dbo].[UserPreferences] WITH CHECK ADD CONSTRAINT [FK__UserPrefe__UserI__00200768]
    FOREIGN KEY ([UserId])
    REFERENCES [dbo].[Users] ([Id]);
