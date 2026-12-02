# QuestOverlap maintenance

- Keep the addon compatible with the Forever client and installed Forever Questie adapters; inspect those sources before introducing APIs or data fields.
- Preserve session caching, bounded processing and the lack of idle polling. Reward requests belong only to an explicitly opened chain or the user's Load rewards action in Best zones; never start bulk client requests automatically.
- Do not bundle Questie data or libraries. Full integration fixtures must be generated locally from the user's installed addons.
- For each user-requested new version, maintain the changelog and release notes and follow PUBLISHING.md to publish the source and installable release ZIP. Do not fabricate historical source revisions for versions 1.0.0–1.6.0.
- Run relevant checks and describe live-client testing limits honestly. CI's standalone mocks are not in-game verification.
