# Publishing QuestOverlap

The public repository is https://github.com/iRCed7/QuestOverlap.

Each new addon version should include its source, patch notes and an installable ZIP. Historical versions 1.0.0–1.6.0 have notes only; do not create retrospective source tags or upload their old builds.

1. Make the addon changes in `QuestOverlap/` and update `QuestOverlap/QuestOverlap.toc` and `package.json`/`package-lock.json` to the same version.
2. Update both README files, `CHANGELOG.md`, and add `release-notes/<version>.md` describing behavior changes, validation and meaningful limitations.
3. Run `npm ci`, `npm test`, and the full `npm run test:forever -- "<AddOns path>"` integration suite when a compatible local database is available. The fixture cache stays local and must not be committed.
4. Build using `pwsh ./scripts/package-questoverlap.ps1` and verify the installable ZIP contains only the eight addon files (including Guides.lua).
5. Commit and push the reviewed source to `main`. Create an annotated `v<version>` tag on that commit and push the tag.
6. The Release workflow validates the version, runs standalone checks, builds the ZIP, and creates a GitHub Release using that version's notes. Verify the workflow and downloadable asset after it completes.

Do not retag a published version. Fixes get a new version. Do not include local game files, generated Questie fixtures, credentials, other addons, dependency caches, or local backups in Git or release assets.

The published addon ZIP does not include Node.js tooling, tests, historical notes or workflow files; those are repository-only development resources.
