# Project workflow

- After completing a user-requested implementation change, build and verify the Release package with `OKVideoMac/macOS/OKVideoMac/Scripts/package-app.sh`, then update `/Applications/MacBox.app` as the primary installed app. The user normally launches from Applications and explicitly wants that copy kept current. Keep an existing Desktop copy synchronized as well.
- Preserve the previous Applications app in a timestamped project artifact backup before replacing it. Preserve subscriptions, preferences and viewing history. Verify the installed signature and executable against the packaged Release, and launch the Applications copy to confirm startup.
- Only deliver and install the verified Release app. A Debug build may be used for a quick compile check, but it must never replace the Desktop app or be presented as the deliverable.
- Never replace either installed copy when packaging or bundle verification fails.

- Product branch: `main`; product name: MacBox. The macOS Bundle ID is `com.MacBox.MacBox`, and new data belongs in `~/Library/Application Support/MacBox`. This product starts with fresh data; do not reintroduce OKVideoMac data migration. Keep upstream attribution in source and legal notices.

## Artifact cleanup

- Follow the cleanup rules in `../AGENTS.md` after development, testing and packaging. Keep one latest verified MacBox installer (DMG by default); remove superseded installers, duplicate package formats, obsolete candidate app bundles and disposable test outputs when no task still needs them.
- The pre-install backup required above is temporary: remove superseded app/runtime backups only after the replacement has passed installation, startup and user-data checks and no unresolved regression requires rollback. Keep recovery assets while verification fails or remains incomplete.
- Preserve running Applications/Desktop copies, subscriptions, preferences, viewing history, active Android runtime/AVD data, persistent SDK/JRE paths, required native build inputs, source-release obligations and necessary failure evidence. Check references before deleting files from generated directories.
- Documentation-only changes and cleanup-policy edits do not trigger the Release packaging or app replacement workflow above.
