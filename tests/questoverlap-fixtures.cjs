// Read-only extraction from the user's installed Forever QuestieDB. Nothing is
// shipped in the addon; generated fixtures remain under .tool-cache.
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
if (!root) throw Error('Pass the Forever Interface/AddOns path');
const dbRoot = path.join(root, 'QuestieDB');
const toc = fs.readFileSync(path.join(dbRoot, 'QuestieDB_Forever.toc'), 'utf8');
const metadata = new Map([...toc.matchAll(/^## ([^:]+): (.*)$/gm)].map(m => [m[1], m[2].trim()]));
function cbor(bytes) {
    let p = 0;
    function read() {
        const initial = bytes[p++], major = initial >> 5, info = initial & 31;
        let n = info;
        if (info === 24) n = bytes[p++];
        else if (info === 25) { n = bytes.readUInt16BE(p); p += 2; }
        else if (info === 26) { n = bytes.readUInt32BE(p); p += 4; }
        else if (info === 27) { n = Number(bytes.readBigUInt64BE(p)); p += 8; }
        if (major === 0) return n;
        if (major === 1) return -1 - n;
        if (major === 2 || major === 3) { const s = bytes.subarray(p, p + n).toString('utf8'); p += n; return s; }
        if (major === 4) return Array.from({length: n}, read);
        if (major === 5) { const m = new Map(); for (let i=0;i<n;i++) { const k=read(); m.set(k,read()); } return m; }
        if (major === 6) return read();
        if (major === 7 && info === 20) return false;
        if (major === 7 && info === 21) return true;
        if (major === 7 && (info === 22 || info === 23)) return null;
        if (major === 7 && info === 25) {
            const sign = n & 32768 ? -1 : 1, exponent = (n >> 10) & 31, fraction = n & 1023;
            return sign * (exponent === 0 ? 2 ** -14 * fraction / 1024 : 2 ** (exponent - 15) * (1 + fraction / 1024));
        }
        if (major === 7 && info === 26) return bytes.readFloatBE(p - 4);
        if (major === 7 && info === 27) return bytes.readDoubleBE(p - 8);
        throw Error('Unsupported CBOR ' + initial);
    }
    const out = read();
    if (p !== bytes.length) throw Error('Unconsumed CBOR bytes');
    return out;
}
function decode(key) {
    let value = metadata.get(key);
    if (!value) return null;
    if (/^~\d+~$/.test(value)) value = Array.from({length:Number(value.slice(1,-1))},(_,i)=>metadata.get(key+'-'+(i+1))).join('');
    return cbor(Buffer.from(value,'base64'));
}
const entities = {};
for (const entity of ['Quest','Npc','Item','Object']) {
    const rows = new Map();
    for (const key of metadata.keys()) {
        const match = key.match(new RegExp('^X-'+entity+'-(\\d+)-S$'));
        if (!match) continue;
        const id = Number(match[1]), decoded = decode(key);
        const row = Array.isArray(decoded) ? new Map(decoded.map((v,i)=>[i+1,v])) : decoded;
        row.delete('p');
        for (let i=1;i<=36;i++) {
            const value = decode('X-'+entity+'-'+id+'-'+i);
            if (value !== null) row.set(i,value);
        }
        rows.set(id,row);
    }
    entities[entity] = rows;
}
const source = fs.readFileSync(path.join(root,'Questie/Database/QuestieDB.lua'),'utf8').replace(/\r/g,'');
const functions = {};
for (const name of ['GetQuest','IsDoableVerbose','IsPreQuestSingleFulfilled','IsPreQuestGroupFulfilled','IsExclusiveQuestInQuestLogOrComplete']) {
    const start = source.search(new RegExp('^function QuestieDB[.:]'+name+'\\(', 'm'));
    const end = source.indexOf('\nend',start)+4;
    if (start < 0 || end < start) throw Error('Function not found: '+name);
    functions[name] = source.slice(start,end);
}
// Newer Forever Questie resolves faction/class alternatives through this
// helper. Keep its real implementation and local dependency in one chunk.
if (source.includes('function QuestieDB.GetNextQuestInChain(')) {
    const helper = source.match(/^local function _IsForPlayersRaceAndClass\([\s\S]*?\nend/m);
    const next = source.match(/^function QuestieDB.GetNextQuestInChain\([\s\S]*?\nend/m);
    if (!helper || !next) throw Error('Next-quest helper not found');
    functions.GetNextQuestInChain = helper[0] + '\n' + next[0];
}
const metaSources = {};
for (const entity of ['Quest','Npc','Item','Object']) metaSources[entity] = fs.readFileSync(path.join(dbRoot,'src/meta/'+entity.toLowerCase()+'Meta.lua'),'utf8');
const states = source.match(/QuestieDB.DoableStates = \{[\s\S]*?\n\}/)[0];
const zoneSources = {};
for (const name of ['areaIdToUiMapId','uiMapIdToAreaId','subZoneToParentZone','dungeons']) {
    zoneSources[name] = fs.readFileSync(path.join(dbRoot,'support/Forever/Zones/'+name+'.lua'),'utf8');
}
zoneSources.enums = fs.readFileSync(path.join(dbRoot,'src/corrections/enum/zones.lua'),'utf8');
const localizationSource = fs.readFileSync(path.join(root,'Questie/Localization/lookups/lookupZones.lua'),'utf8');
const zoneDBSource = fs.readFileSync(path.join(root,'Questie/Database/Zones/zoneDB.lua'),'utf8').replace(/\r/g,'');
const zoneNameFunction = zoneDBSource.match(/^function ZoneDB.GetZoneName\([\s\S]*?\nend/m);
const zoneNameSource = zoneNameFunction ? 'local zoneNameCache = {}\n' + zoneNameFunction[0] : null;
// Lua strings use decimal escapes for control characters, not JSON \u escapes.
function lua(value) {
    if (value == null) return 'nil';
    if (typeof value === 'string') return '"'+value.replace(/[\\"\x00-\x1f]/g,c=>c==='"'?'\\"':c==='\\'?'\\\\':'\\'+String(c.charCodeAt(0)).padStart(3,'0'))+'"';
    if (typeof value === 'number' || typeof value === 'boolean') return String(value);
    const entries = value instanceof Map ? [...value] : Array.isArray(value) ? value.map((v,i)=>[i+1,v]) : Object.entries(value);
    return '{'+entries.filter(([,v])=>v!=null).map(([k,v])=>'['+lua(k)+']='+lua(v)).join(',')+'}';
}
const out = '.tool-cache/questoverlap';
fs.mkdirSync(out,{recursive:true});
fs.writeFileSync(path.join(out,'installed.lua'),'return '+lua({entities,functions,metaSources,states,zoneSources,localizationSource,zoneNameSource}));
for (const id of [6,783,92682,94489,97277,97485,98386]) {
    const q=entities.Quest.get(id);
    console.log(id, q && q.get(1), 'level',q && q.get(4), 'objectives',JSON.stringify(q&&q.get(10),(_,v)=>v instanceof Map?Object.fromEntries(v):v));
}
console.log('Decoded rows:',Object.fromEntries(Object.entries(entities).map(([k,v])=>[k,v.size])));
let examples=0;
for (const [id,row] of entities.Quest) {
    const obj=row.get(10), items=obj instanceof Map?obj.get(3):obj?.[2];
    if (id<90000 || !items) continue;
    for (const item of items) {
        const drops=entities.Item.get(item[0])?.get(2);
        if (drops?.length && examples++ < 5) console.log('Forever drop example',id,row.get(1),'item',item[0],'mob',drops[0]);
    }
}
