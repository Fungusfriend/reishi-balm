# Changelog

Changes to Reishi Balm (Vanilla Fixes) in each release, newest first. A release is a Steam Workshop upload.

How versions work:

- The version is `MAJOR.MINOR.PATCH` in the `modversion=` line of
  [`Contents/mods/ReishiBalm/42/mod.info`](Contents/mods/ReishiBalm/42/mod.info).
  The game's Mods screen shows it as the mod's version.
- Every update bumps it, before 1.0.0 too: MINOR for adding, removing, or significantly changing a feature, PATCH for
  a bug fix or a change that doesn't affect mechanics (e.g. a label typo), MAJOR only for a change that can break
  things for players (saves, sandbox options, the mod id or `require=`, a removed feature, or the multiplayer setup).
  Updates between releases add no entry here.
- A release ships the version `modversion=` has by then (the first release is 1.0.0). It adds an entry here, headed
  `## X.Y.Z (Month Day, Year)`, and tags the released commit `vX.Y.Z` in Git.
  The entry covers everything since the last release, written for players, so it can be pasted into the upload's
  change notes.

The full rules and release steps are in pz-tools'
[PZ-NOTES.md](https://github.com/Fungusfriend/pz-tools/blob/main/docs/PZ-NOTES.md#house-rules-fungusfriend).

No releases yet: the mod isn't on the Workshop. Its first upload will be version 1.0.0.
