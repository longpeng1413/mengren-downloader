// Copies only the YouTube sign-in into a temporary browser profile that yt-dlp can
// read. The dedicated Edge keeps every site's login, so copying its whole cookie
// database would hand yt-dlp logins it never needs; this keeps *.youtube.com,
// youtu.be and google.com rows only. Values stay encrypted exactly as stored
// (yt-dlp decrypts them locally with the copied "Local State" key), and the
// original profile is only opened read-only.
import {DatabaseSync} from 'node:sqlite';
import {copyFileSync, existsSync, mkdirSync, rmSync} from 'node:fs';
import {join} from 'node:path';

const args = process.argv.slice(2);
const value = name => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : null; };

export function copyYouTubeProfile({profile, target}) {
  const source = join(profile, 'Default', 'Network', 'Cookies');
  if (!existsSync(source)) throw Object.assign(new Error('专用 Edge 里还没有 Cookie 数据库'), {reason: 'missing'});
  const network = join(target, 'Default', 'Network');
  rmSync(target, {recursive: true, force: true});
  mkdirSync(network, {recursive: true});
  // creation_utc/expires_utc are microseconds and exceed Number.MAX_SAFE_INTEGER.
  const origin = new DatabaseSync(source, {readOnly: true, readBigInts: true});
  const copy = new DatabaseSync(join(network, 'Cookies'));
  try {
    const schema = origin.prepare("SELECT sql FROM sqlite_master WHERE type='table' AND name='cookies'").get()?.sql;
    if (!schema) throw Object.assign(new Error('Cookie 数据库结构无法识别'), {reason: 'database'});
    copy.exec(schema);
    copy.exec('CREATE TABLE meta(key LONGVARCHAR NOT NULL UNIQUE PRIMARY KEY, value LONGVARCHAR)');
    const putMeta = copy.prepare('INSERT INTO meta(key, value) VALUES (?, ?)');
    for (const row of origin.prepare('SELECT key, value FROM meta').all()) putMeta.run(row.key, row.value);
    const columns = origin.prepare("SELECT name FROM pragma_table_info('cookies')").all().map(row => row.name);
    const rows = origin.prepare("SELECT * FROM cookies WHERE host_key LIKE '%youtube.com' OR host_key LIKE '%youtu.be' OR host_key LIKE '%google.com%'").all();
    if (!rows.length) throw Object.assign(new Error('专用 Edge 里还没有登录 YouTube'), {reason: 'nologin'});
    const insert = copy.prepare('INSERT INTO cookies(' + columns.join(',') + ') VALUES (' + columns.map(() => '?').join(',') + ')');
    for (const row of rows) insert.run(...columns.map(column => row[column] ?? null));
    const state = join(profile, 'Local State');
    if (existsSync(state)) copyFileSync(state, join(target, 'Local State'));
    return {ok: true, path: join(target, 'Default'), rows: rows.length};
  } finally { copy.close(); origin.close(); }
}

if (process.argv[1] && process.argv[1].replace(/\\/g, '/').endsWith('youtube-profile.mjs')) {
  const result = (() => {
    try {
      const profile = value('--profile'), target = value('--target');
      if (!profile || !target) return {ok: false, reason: 'args', error: '缺少 --profile 或 --target'};
      return copyYouTubeProfile({profile, target});
    } catch (error) {
      const text = String(error?.message || error);
      const busy = /locked|busy|EBUSY|SQLITE_BUSY|SQLITE_CANTOPEN|unable to open database|access is denied/i.test(text);
      return {ok: false, reason: error?.reason || (busy ? 'locked' : 'database'), error: text.slice(0, 200)};
    }
  })();
  console.log(JSON.stringify(result));
  process.exitCode = result.ok ? 0 : 1;
}
