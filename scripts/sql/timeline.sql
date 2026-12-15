-- Lab Shirudo - DEMO 5 : reconstitution de la chronologie d'une intrusion a partir des tables kernel-obs
-- Parametres : {start:Float64} {end:Float64} (secondes epoch) ; usage :
--   podman exec -i shirudo-dev-clickhouse clickhouse-client --param_start=... --param_end=... < timeline.sql
WITH
recs AS (
	SELECT LogAttributes['shirudo.map.name'] AS tbl, r
	FROM shirudo.otel_logs ARRAY JOIN JSONExtractArrayRaw(Body, 'records') AS r
	WHERE EventName = 'shirudo.bpf.map.snapshot'
),
-- identite d'executable {dev,ino} -> chemin, apprise de la table exec
exe AS (
	SELECT concat(JSONExtractRaw(r, 'executable', 'dev'), ':', JSONExtractString(r, 'executable', 'ino')) AS id,
	       any(JSONExtractString(r, 'path')) AS path
	FROM recs WHERE tbl = 'exec' GROUP BY id
),
ev AS (
	SELECT
		toFloat64(toUInt64(JSONExtractString(r, 'first_seen_unix_nano'))) / 1e9 AS ts,
		tbl,
		concat(JSONExtractRaw(r, 'executable', 'dev'), ':', JSONExtractString(r, 'executable', 'ino')) AS id,
		JSONExtractUInt(r, 'uid') AS uid,
		JSONExtractUInt(r, 'euid') AS euid,
		multiIf(
			tbl = 'exec',   concat(JSONExtractString(r, 'path'), '  (uid ', toString(JSONExtractUInt(r, 'uid')), ')'),
			tbl = 'net',    concat(JSONExtractString(r, 'proto'), ' -> ', JSONExtractString(r, 'address'), ':', toString(JSONExtractUInt(r, 'port')),
			                       '  tx ', JSONExtractString(r, 'tx_bytes'), ' o / rx ', JSONExtractString(r, 'rx_bytes'), ' o'),
			tbl = 'watch',  concat('ADRESSE SURVEILLEE ', JSONExtractString(r, 'address'), ':', toString(JSONExtractUInt(r, 'port'))),
			tbl = 'dns',    concat(JSONExtractString(r, 'names', 1, 'name'), ' -> ', JSONExtractString(r, 'address')),
			tbl = 'priv',   concat(JSONExtractString(r, 'kind'), if(JSONExtractString(r, 'name') != '', concat(' ', JSONExtractString(r, 'name')), ''),
			                       '  uid ', toString(JSONExtractUInt(r, 'uid')), ' -> euid ', toString(JSONExtractUInt(r, 'euid'))),
			tbl = 'file',   concat(JSONExtractString(r, 'path'), '  [', JSONExtractString(r, 'mode'), ']'),
			tbl = 'listen', concat('ECOUTE ', JSONExtractString(r, 'proto'), ' ', JSONExtractString(r, 'address'), ':', toString(JSONExtractUInt(r, 'port'))),
			'') AS detail
	FROM recs
	WHERE tbl IN ('exec', 'net', 'watch', 'dns', 'priv', 'file', 'listen')
)
SELECT
	formatDateTime(toDateTime64(ts, 3), '%H:%i:%S.%f') AS heure,
	multiIf(
		tbl = 'watch', 'Decouverte cloud',
		tbl = 'dns', 'Command & Control',
		tbl = 'listen', 'Porte derobee',
		tbl = 'file' AND (detail LIKE '%cron%' OR detail LIKE '%authorized_keys%[w]%'), 'Persistance',
		tbl = 'file', 'Vol d''identifiants',
		tbl = 'priv' AND detail LIKE 'userns%', 'Evasion',
		tbl = 'priv', 'Privileges',
		tbl = 'net', 'Reseau',
		'Execution') AS tactique,
	tbl AS table_,
	replaceRegexpOne(coalesce(nullIf(exe.path, ''), '?'), '^.*/', '') AS processus,
	detail
FROM ev LEFT JOIN exe ON ev.id = exe.id
WHERE ts BETWEEN {start:Float64} AND {end:Float64}
  AND NOT (tbl = 'exec' AND match(detail, '^/usr/(lib/systemd|sbin/(sshd|cron))|systemd-executor|/runuser|/sleep|/date'))
  AND NOT (tbl = 'net' AND match(detail, ':(14319|15444|22) |10\\.0\\.2\\.2'))
ORDER BY ts
FORMAT PrettyCompactMonoBlock
