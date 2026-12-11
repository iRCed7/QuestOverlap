import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { spawnSync } from 'node:child_process';
const require = createRequire(import.meta.url);
const parser = require('luaparse');
const lua = require.resolve('fengari-node-cli/src/lua-cli.js');
for (const file of fs.readdirSync('QuestOverlap').filter(name => name.endsWith('.lua'))) {
  parser.parse(fs.readFileSync(path.join('QuestOverlap', file), 'utf8'), { luaVersion: '5.1' });
  console.log(`Lua 5.1 syntax OK: ${file}`);
}
function run(args, marker) {
  const result = spawnSync(process.execPath, args, { encoding: 'utf8' });
  const output = `${result.stdout || ''}${result.stderr || ''}`;
  process.stdout.write(output);
  // Fengari can print a Lua assertion failure while returning exit status zero.
  if (result.error || result.status !== 0 || (marker && !marker.test(output))) {
    throw new Error(`Validation failed: ${args.join(' ')}`);
  }
}
run([lua, 'tests/questoverlap-ui.lua'], /^QuestOverlap UI: \d+ checks passed/m);
run([lua, 'tests/questoverlap-rewards.lua'], /^QuestOverlap rewards: \d+ checks passed/m);
run([lua, 'tests/questoverlap-guides.lua'], /^QuestOverlap guides: \d+ checks passed/m);
run([lua, 'tests/questoverlap-tooltip.lua'], /^QuestOverlap tooltip: \d+ checks passed/m);
if (process.argv[2] === '--forever') {
  const addons = process.argv[3];
  if (!addons || !fs.existsSync(path.join(addons, 'QuestieDB'))) {
    throw new Error('Pass the path to a Forever Interface/AddOns folder containing Questie and QuestieDB.');
  }
  run(['tests/questoverlap-fixtures.cjs', addons]);
  run([lua, 'tests/questoverlap.lua'], /^QuestOverlap: \d+ checks passed/m);
}
