- source_plan: `_bmad-output/backlog/story-daylio-import-plan.md`
  summary: Run the Daylio import off the main thread with a progress indicator.
  evidence: A real backup of about 1,600 entries parses in 0.18 s, so the freeze is short today; very large backups could block longer.
- source_plan: `_bmad-output/backlog/story-daylio-import-plan.md`
  summary: Let the person remove imported Daylio entries without deleting all data.
  evidence: Today only "delete all data" removes them; not in the story's requirements.
- source_plan: `_bmad-output/backlog/story-daylio-import-plan.md`
  summary: Edited Daylio entries re-import as new entries, and renamed tags split activity stats.
  evidence: The id includes the mood id; Daylio has no stable entry id in the backup.
- source_plan: `_bmad-output/backlog/story-daylio-import-plan.md`
  summary: Declare a `.daylio` UTType so the picker filters backups and Files can "Open in" the app.
  evidence: The picker accepts any file today; bad files get an error.
- source_plan: `_bmad-output/backlog/story-daylio-import-plan.md`
  summary: Cache the Daylio report instead of rebuilding it on every view update; add per-value chart accessibility.
  evidence: The report is computed in a view property; fine at 1.6k entries, wasteful at scale.
- source_plan: `_bmad-output/backlog/story-daylio-import-plan.md`
  summary: Test against a real Daylio Android export.
  evidence: The Android path is tested only with the app's own synthetic sample (maybe-false, medium).
- source_plan: `_bmad-output/backlog/story-encrypt-saved-data-plan.md`
  summary: Re-lock with Face ID when the app returns from the background, and hide content in the app-switcher snapshot.
  evidence: The story asks for a lock at launch only; whether Basic Bodice re-locks on resume was not checked.
- source_plan: `_bmad-output/backlog/story-encrypt-saved-data-plan.md`
  summary: Move DataKeyStore's key-choice logic into the kit behind a Keychain protocol so setLock/openCipher get unit tests.
  evidence: The app has no unit-test target; these paths are covered only by inspection and the lock-off UI test.
- source_plan: `_bmad-output/backlog/story-encrypt-saved-data-plan.md`
  summary: Re-seal or remove older plaintext `data.unreadable-*.json` backups and the export temp file.
  evidence: They predate encryption or are user-requested exports; not part of the saved data file.
