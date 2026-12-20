/**
 * Ordered schema used by SQLite and D1. Both record the filenames, so append revisions with new
 * names.
 */
export const revisions = [
  { name: '0001_initial.sql', sql: `CREATE TABLE IF NOT EXISTS challenges (
  email TEXT PRIMARY KEY, digest TEXT NOT NULL, issued INTEGER NOT NULL,
  expires INTEGER NOT NULL, attempts INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS challenges_expiry ON challenges(expires);
CREATE TABLE IF NOT EXISTS throttles (key TEXT PRIMARY KEY, hits INTEGER NOT NULL, expires INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS sessions (digest TEXT PRIMARY KEY, email TEXT NOT NULL, expires INTEGER NOT NULL);
CREATE INDEX IF NOT EXISTS sessions_expiry ON sessions(expires);
CREATE TABLE IF NOT EXISTS items (
  email TEXT NOT NULL, id TEXT NOT NULL, revision INTEGER NOT NULL, deleted INTEGER NOT NULL DEFAULT 0,
  data TEXT NOT NULL, PRIMARY KEY(email, id)
);
CREATE TABLE IF NOT EXISTS feeds (
  email TEXT PRIMARY KEY, url TEXT NOT NULL, last_refresh INTEGER NOT NULL DEFAULT 0
);
` },
  { name: '0002_google.sql', sql: `CREATE TABLE IF NOT EXISTS google_links (email TEXT PRIMARY KEY, refresh_token TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS google_flows (state TEXT PRIMARY KEY, email TEXT NOT NULL, session TEXT NOT NULL, verifier TEXT NOT NULL, expires INTEGER NOT NULL);
CREATE INDEX IF NOT EXISTS google_flows_expiry ON google_flows(expires);
` },
  { name: '0003_billing.sql', sql: `CREATE TABLE IF NOT EXISTS billing (
  email TEXT PRIMARY KEY, account_key TEXT NOT NULL, customer TEXT,
  active INTEGER NOT NULL DEFAULT 0, checked INTEGER NOT NULL DEFAULT 0,
  checkout_key TEXT, checkout_id TEXT
);
` },
  { name: '0004_journal.sql', sql: `CREATE TABLE IF NOT EXISTS journal_links (
  email TEXT NOT NULL, item_id TEXT NOT NULL, field TEXT NOT NULL,
  base TEXT NOT NULL, observed TEXT NOT NULL, conflict INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY(email,item_id,field)
);
CREATE TABLE IF NOT EXISTS journal_runs (
  email TEXT PRIMARY KEY, nonce TEXT NOT NULL, expires INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS journal_pairs (
  email TEXT NOT NULL, occurrence TEXT NOT NULL, item_id TEXT NOT NULL,
  PRIMARY KEY(email,occurrence), UNIQUE(email,item_id)
);
` },
  { name: '0005_teacher_accounts.sql', sql: `CREATE TABLE IF NOT EXISTS teacher_links(
  email TEXT PRIMARY KEY, identity TEXT NOT NULL UNIQUE, portal TEXT NOT NULL, label TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS teacher_windows(
  owner TEXT PRIMARY KEY, email TEXT NOT NULL, portal TEXT NOT NULL, handle TEXT NOT NULL,
  tag TEXT NOT NULL, verified INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS teacher_windows_by_email ON teacher_windows(email);
CREATE TABLE IF NOT EXISTS teacher_pending(
  email TEXT NOT NULL, item_id TEXT NOT NULL, field TEXT NOT NULL, handle TEXT NOT NULL, epoch REAL NOT NULL,
  PRIMARY KEY(email,item_id,field)
);
` },
  { name: '0006_teacher_course_pairs.sql', sql: `CREATE TABLE IF NOT EXISTS teacher_course_pairs(
  email TEXT NOT NULL, item_id TEXT NOT NULL, occurrence TEXT NOT NULL,
  PRIMARY KEY(email,item_id), UNIQUE(email,occurrence)
);
` },
  { name: '0007_school_calendars.sql', sql: `ALTER TABLE teacher_links RENAME TO single_teacher_links;
CREATE TABLE teacher_links (
  email TEXT NOT NULL, portal TEXT NOT NULL, identity TEXT NOT NULL UNIQUE, label TEXT NOT NULL,
  url TEXT, last_refresh INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(email,portal)
);
INSERT INTO teacher_links(email,portal,identity,label,url,last_refresh)
SELECT t.email,t.portal,t.identity,t.label,f.url,COALESCE(f.last_refresh,0)
FROM single_teacher_links t LEFT JOIN feeds f ON f.email=t.email;
DELETE FROM feeds WHERE email IN (SELECT email FROM single_teacher_links);
UPDATE items SET revision=revision+1,
  data=json_set(data,'$.schoolId',t.identity,'$.schoolPortal',t.portal)
FROM single_teacher_links t WHERE items.email=t.email AND
  (json_extract(data,'$.fromFeed')=1 OR EXISTS(SELECT 1 FROM teacher_course_pairs p
    WHERE p.email=items.email AND p.item_id=items.id));
UPDATE teacher_course_pairs SET occurrence=json_insert(occurrence,'$[#]',t.identity)
FROM single_teacher_links t WHERE teacher_course_pairs.email=t.email;
DROP TABLE single_teacher_links;

-- Retire only identical, untouched stale imports. Offline clients receive a tombstone.
WITH feed_rows AS (
  SELECT email,id,data,json_extract(data,'$.sourceStatus') AS status,
    json_array(json_extract(data,'$.schoolId'),json_extract(data,'$.start'),json_extract(data,'$.end'),
      json_extract(data,'$.title'),json_extract(data,'$.location'),json_extract(data,'$.sourceDescription')) AS slot
  FROM items WHERE deleted=0 AND json_extract(data,'$.fromFeed')=1
), pairs AS (
  SELECT email,slot,MAX(CASE WHEN status='active' THEN id END) AS survivor
  FROM feed_rows GROUP BY email,slot HAVING COUNT(*)>=2 AND SUM(status='active')=1 AND SUM(status='absent')=COUNT(*)-1
)
UPDATE items SET deleted=1,revision=revision+1,data=json_set(items.data,'$.supersededBy',p.survivor)
FROM feed_rows r JOIN pairs p ON p.email=r.email AND p.slot=r.slot
WHERE items.email=r.email AND items.id=r.id AND r.status='absent'
  AND NOT EXISTS(SELECT 1 FROM json_each(r.data) WHERE key NOT IN
    ('kind','sourceId','title','start','end','location','sourceDescription','sourceStatus','sourceSnapshot','fromFeed','schoolId','schoolPortal'))
  AND NOT EXISTS(SELECT 1 FROM json_each(r.data) field WHERE field.key IN ('title','start','end','location','sourceDescription')
    AND field.value IS NOT json_extract(r.data,'$.sourceSnapshot.'||field.key))
  AND NOT EXISTS(SELECT 1 FROM journal_links l WHERE l.email=r.email AND l.item_id=r.id)
  AND NOT EXISTS(SELECT 1 FROM teacher_course_pairs l WHERE l.email=r.email AND l.item_id=r.id)
  AND NOT EXISTS(SELECT 1 FROM journal_pairs l WHERE l.email=r.email AND l.item_id=r.id);

-- The French teacher export provides an explicit class or teaching group in DESCRIPTION.
WITH RECURSIVE lines(email,id,line,rest) AS (
  SELECT email,id,'',replace(json_extract(data,'$.sourceDescription'),char(13),'')||char(10)
  FROM items WHERE deleted=0 AND json_extract(data,'$.fromFeed')=1 AND coalesce(json_extract(data,'$.group'),'')=''
  UNION ALL SELECT email,id,substr(rest,1,instr(rest,char(10))-1),substr(rest,instr(rest,char(10))+1)
  FROM lines WHERE rest<>''
), labels AS (
  SELECT email,id,trim(substr(line,instr(line,':')+1)) AS label,
    lower(trim(substr(line,1,instr(line,':')-1))) AS kind FROM lines WHERE instr(line,':')>0
), groups AS (
  SELECT email,id,COALESCE(MAX(CASE WHEN kind IN ('groupe','groupes') THEN label END),
    MAX(CASE WHEN kind IN ('classe','classes') THEN label END)) AS label FROM labels GROUP BY email,id
)
UPDATE items SET revision=revision+1,data=json_set(data,'$.group',g.label,'$.sourceSnapshot.group',g.label)
FROM groups g WHERE items.email=g.email AND items.id=g.id AND g.label<>'';

ALTER TABLE journal_links ADD COLUMN assignments TEXT;
ALTER TABLE journal_links ADD COLUMN assignment_base TEXT;

CREATE TABLE feed_aliases (
  email TEXT NOT NULL, scope TEXT NOT NULL, item_id TEXT NOT NULL, source_id TEXT NOT NULL,
  PRIMARY KEY(email,scope,item_id), UNIQUE(email,scope,source_id)
);

ALTER TABLE teacher_windows RENAME TO single_teacher_windows;
CREATE TABLE teacher_windows (
  owner TEXT NOT NULL, email TEXT NOT NULL, portal TEXT NOT NULL, handle TEXT NOT NULL,
  tag TEXT NOT NULL, verified INTEGER NOT NULL DEFAULT 0, opened INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY(owner,portal)
);
INSERT INTO teacher_windows(owner,email,portal,handle,tag,verified)
SELECT owner,email,portal,handle,tag,verified FROM single_teacher_windows;
DROP TABLE single_teacher_windows;
CREATE INDEX teacher_windows_by_email ON teacher_windows(email);
` },
  { name: '0008_timetable_scope.sql', sql: `-- Older imports kept the PRONOTE UID but did not retain the iCal category.
-- Retain the rows and revisions for offline clients and existing private edits.
UPDATE items SET revision=revision+1, data=json_set(data,'$.sourceCalendarKind','excluded')
WHERE deleted=0 AND json_extract(data,'$.fromFeed')=1
  AND json_valid(json_extract(data,'$.sourceId'))
  AND (json_extract(json_extract(data,'$.sourceId'),'$[0]') LIKE 'Evenement-%'
    OR json_extract(json_extract(data,'$.sourceId'),'$[0]') LIKE 'Ferie-%'
    OR json_extract(json_extract(data,'$.sourceId'),'$[0]') LIKE 'Vacances-%');
` },
  { name: '0009_lesson_files.sql', sql: `CREATE TABLE lesson_file_parts (
  email TEXT NOT NULL, file_id TEXT NOT NULL, part INTEGER NOT NULL, value TEXT NOT NULL,
  created INTEGER NOT NULL, PRIMARY KEY(email,file_id,part)
);
` },
  { name: '0010_teacher_devices.sql', sql: `ALTER TABLE teacher_links ADD COLUMN device TEXT;
ALTER TABLE teacher_links ADD COLUMN native_id TEXT;
CREATE UNIQUE INDEX teacher_native_identity ON teacher_links(native_id) WHERE native_id IS NOT NULL;
CREATE TABLE teacher_challenges (
  owner TEXT PRIMARY KEY, id TEXT NOT NULL, portal TEXT NOT NULL, payload TEXT NOT NULL, expires INTEGER NOT NULL
);
CREATE INDEX teacher_challenge_expiry ON teacher_challenges(expires);
` },
  { name: '0011_remove_drive.sql', sql: `-- Old OAuth flows and refresh tokens are no longer used by the application.
DROP TABLE IF EXISTS google_flows;
DROP TABLE IF EXISTS google_links;
` },
  { name: '0012_throttle_expiry.sql', sql: `-- The periodic cleanup deletes expired rate-limit counters by date.
CREATE INDEX IF NOT EXISTS throttles_expiry ON throttles(expires);
` },
  { name: '0013_calendar_sync.sql', sql: `CREATE TABLE item_changes (
  sequence INTEGER PRIMARY KEY AUTOINCREMENT, email TEXT NOT NULL, id TEXT NOT NULL, UNIQUE(email,id)
);
CREATE INDEX item_changes_account_sequence ON item_changes(email,sequence);
INSERT INTO item_changes(email,id) SELECT email,id FROM items;
CREATE TRIGGER item_changes_insert AFTER INSERT ON items BEGIN
  INSERT INTO item_changes(email,id) VALUES(NEW.email,NEW.id);
END;
CREATE TRIGGER item_changes_update AFTER UPDATE OF revision ON items WHEN NEW.revision<>OLD.revision BEGIN
  DELETE FROM item_changes WHERE email=NEW.email AND id=NEW.id;
  INSERT INTO item_changes(email,id) VALUES(NEW.email,NEW.id);
END;
CREATE TABLE calendar_attempts(email TEXT NOT NULL, scope TEXT NOT NULL, attempted INTEGER NOT NULL, PRIMARY KEY(email,scope));
` },
  { name: '0014_native_journal.sql', sql: `ALTER TABLE journal_links ADD COLUMN native_base TEXT;
ALTER TABLE journal_links ADD COLUMN native_observed TEXT;
` },
  { name: '0015_journal_status.sql', sql: `ALTER TABLE journal_links ADD COLUMN checked_revision INTEGER NOT NULL DEFAULT 0;
ALTER TABLE journal_links ADD COLUMN native_pending INTEGER NOT NULL DEFAULT 0;
` },
  { name: '0016_revenuecat.sql', sql: `CREATE TABLE revenuecat_accounts (
  email TEXT PRIMARY KEY, account_key TEXT NOT NULL UNIQUE, checked INTEGER NOT NULL DEFAULT 0,
  valid_until INTEGER NOT NULL DEFAULT 0, cache_scope TEXT NOT NULL DEFAULT ''
);
` },
  { name: '0017_journal_references.sql', sql: `-- Recheck existing conflicts once against their cached provider observation.
UPDATE journal_links SET checked_revision=0 WHERE conflict=1 AND native_base IS NOT NULL AND native_observed IS NOT NULL;
` },
  { name: '0018_file_storage.sql', sql: `-- Attachments move to object storage. No deployment holds uploaded files yet.
DROP TABLE lesson_file_parts;
CREATE TABLE lesson_files (
  email TEXT NOT NULL, file_id TEXT NOT NULL, object_key TEXT NOT NULL UNIQUE, size INTEGER NOT NULL,
  created INTEGER NOT NULL, PRIMARY KEY(email,file_id)
);
CREATE INDEX lesson_files_created ON lesson_files(created);
-- Only one sign-in at a time may rotate a PRONOTE device token, which stays valid only once replaced.
CREATE TABLE teacher_device_leases (
  email TEXT NOT NULL, portal TEXT NOT NULL, nonce TEXT NOT NULL, expires INTEGER NOT NULL, PRIMARY KEY(email,portal)
);
` },
  { name: '0019_school_year.sql', sql: `CREATE TABLE school_year_reset (
  id INTEGER PRIMARY KEY CHECK(id=1), due TEXT NOT NULL, last_cutoff TEXT
);
CREATE INDEX items_school_year_end ON items(julianday(coalesce(json_extract(data,'$.end'),json_extract(data,'$.start'))))
WHERE json_extract(data,'$.kind') IN ('lesson','meeting','council','task');
CREATE TABLE discarded_files (object_key TEXT PRIMARY KEY);
CREATE TRIGGER queue_discarded_file AFTER DELETE ON lesson_files BEGIN
  INSERT OR IGNORE INTO discarded_files(object_key) VALUES(OLD.object_key);
END;
CREATE TRIGGER clear_annual_journal AFTER UPDATE ON items
WHEN NEW.deleted=1 AND json_extract(NEW.data,'$.annualReset')=1 BEGIN
  DELETE FROM journal_links WHERE email=NEW.email AND item_id=NEW.id;
  DELETE FROM journal_pairs WHERE email=NEW.email AND item_id=NEW.id;
  DELETE FROM teacher_course_pairs WHERE email=NEW.email AND item_id=NEW.id;
  DELETE FROM teacher_pending WHERE email=NEW.email AND item_id=NEW.id;
  DELETE FROM feed_aliases WHERE email=NEW.email AND item_id=NEW.id;
END;
` },
  { name: '0020_account_deletion.sql', sql: `CREATE TABLE notebook_accounts (
  email TEXT PRIMARY KEY, id TEXT NOT NULL UNIQUE DEFAULT (lower(hex(randomblob(16))))
);
INSERT INTO notebook_accounts(email)
  SELECT email FROM sessions UNION SELECT email FROM items UNION SELECT email FROM feeds
  UNION SELECT email FROM teacher_links UNION SELECT email FROM revenuecat_accounts;
CREATE TRIGGER notebook_account_on_login AFTER INSERT ON sessions BEGIN
  INSERT INTO notebook_accounts(email) VALUES(NEW.email) ON CONFLICT(email) DO NOTHING;
END;
CREATE TABLE erased_sessions (digest TEXT PRIMARY KEY, expires INTEGER NOT NULL);
CREATE INDEX erased_sessions_expiry ON erased_sessions(expires);
-- A failed precondition rolls back the entire write batch, including delayed uploads and calendar refreshes.
CREATE TABLE notebook_write_guard (missing INTEGER NOT NULL CHECK(missing=0));
-- Earlier pairing challenges cannot be attributed to an account once their session is gone.
DELETE FROM teacher_challenges;
CREATE TRIGGER forget_session_challenge AFTER DELETE ON sessions BEGIN
  DELETE FROM teacher_challenges WHERE owner=OLD.digest;
END;
` },
  { name: '0021_teacher_pin.sql', sql: `-- A background renewal for one school must not replace another school's PIN prompt.
DROP TRIGGER forget_session_challenge;
ALTER TABLE teacher_challenges RENAME TO single_teacher_challenge;
CREATE TABLE teacher_challenges (
  owner TEXT NOT NULL, portal TEXT NOT NULL, id TEXT NOT NULL, payload TEXT NOT NULL,
  expires INTEGER NOT NULL, device_version TEXT, PRIMARY KEY(owner,portal)
);
INSERT INTO teacher_challenges(owner,portal,id,payload,expires)
  SELECT owner,portal,id,payload,expires FROM single_teacher_challenge;
DROP TABLE single_teacher_challenge;
CREATE INDEX teacher_challenge_expiry ON teacher_challenges(expires);
CREATE TRIGGER forget_session_challenge AFTER DELETE ON sessions BEGIN
  DELETE FROM teacher_challenges WHERE owner=OLD.digest;
END;
` },
  { name: '0022_teacher_renewal.sql', sql: `ALTER TABLE teacher_links ADD COLUMN device_rejected INTEGER NOT NULL DEFAULT 0;
` },
  { name: '0023_calendar_documents.sql', sql: `-- Recheck incomplete calendar imports once against the last native observation.
-- Leave revisions with an unchecked local edit, and every established common section, alone.
UPDATE journal_links SET checked_revision=0
WHERE conflict=1 AND native_pending=0 AND base='' AND native_base='[]'
  AND native_observed IS NOT NULL AND native_observed<>'[]'
  AND EXISTS (SELECT 1 FROM items i WHERE i.email=journal_links.email AND i.id=journal_links.item_id
    AND i.deleted=0 AND i.revision=journal_links.checked_revision);
` },
  { name: '0024_calendar_export.sql', sql: `ALTER TABLE notebook_accounts ADD COLUMN calendar_id TEXT;
ALTER TABLE notebook_accounts ADD COLUMN calendar_kinds TEXT;
CREATE UNIQUE INDEX notebook_calendar_id ON notebook_accounts(calendar_id) WHERE calendar_id IS NOT NULL;
` },
  { name: '0025_journal_access.sql', sql: `-- An empty journal lookup is no longer stored as a permission.
UPDATE items SET data=json_remove(data,'$.journalAccess') WHERE data->>'journalAccess'='unavailable';
` }
] as const
