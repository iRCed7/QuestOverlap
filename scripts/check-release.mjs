import fs from 'node:fs';
const version = fs.readFileSync('QuestOverlap/QuestOverlap.toc', 'utf8').match(/^## Version: (.+)$/m)?.[1].trim();
if (!/^\d+\.\d+\.\d+$/.test(version || '')) throw new Error('Invalid addon version');
const tag = process.env.RELEASE_TAG || `v${version}`;
if (tag !== `v${version}`) throw new Error('Tag and addon version differ');
for (const file of ['package.json', 'package-lock.json']) {
  if (JSON.parse(fs.readFileSync(file, 'utf8')).version !== version) throw new Error(`${file} version differs`);
}
if (!fs.existsSync(`release-notes/${version}.md`)) throw new Error('Version-specific release notes missing');
if (process.env.GITHUB_OUTPUT) fs.appendFileSync(process.env.GITHUB_OUTPUT, `version=${version}\n`);
console.log(`Release metadata verified: ${tag}`);
