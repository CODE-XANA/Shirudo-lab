-- Lab Shirudo - DEMO 5 : vue "SOC" = regles de detection simples sur les tables kernel-obs
-- Parametres : {start:Float64} {end:Float64}
WITH
recs AS (
	SELECT LogAttributes['shirudo.map.name'] AS tbl, r
	FROM shirudo.otel_logs ARRAY JOIN JSONExtractArrayRaw(Body, 'records') AS r
	WHERE EventName = 'shirudo.bpf.map.snapshot'
),
exe AS (
	SELECT concat(JSONExtractRaw(r, 'executable', 'dev'), ':', JSONExtractString(r, 'executable', 'ino')) AS id,
	       any(JSONExtractString(r, 'name')) AS name
	FROM recs WHERE tbl = 'exec' GROUP BY id
),
ev AS (
	SELECT toFloat64(toUInt64(JSONExtractString(r, 'first_seen_unix_nano'))) / 1e9 AS ts, tbl, r,
	       concat(JSONExtractRaw(r, 'executable', 'dev'), ':', JSONExtractString(r, 'executable', 'ino')) AS id
	FROM recs
),
det AS (
	SELECT ts, id,
	multiIf(
		tbl = 'exec' AND JSONExtractUInt(r, 'uid') = 2002 AND JSONExtractString(r, 'name') IN ('id', 'ps', 'whoami', 'uname'),
		                                                                   'T1033 Reconnaissance',
		tbl = 'watch',                                                     'T1552.005 Metadonnees cloud',
		tbl = 'dns' AND JSONExtractString(r, 'names', 1, 'name') NOT IN ('quickstart', 'localhost'),
		                                                                   'T1071 Command & Control',
		tbl = 'exec' AND JSONExtractUInt(r, 'uid') = 2002 AND JSONExtractString(r, 'name') IN ('curl', 'wget'),
		                                                                   'T1105 Telechargement d''outil',
		tbl = 'priv' AND JSONExtractString(r, 'kind') = 'cred_anomaly',    'T1548 Elevation de privileges',
		tbl = 'file' AND match(JSONExtractString(r, 'path'), '/(shadow|id_rsa|id_ed25519)$') AND JSONExtractString(r, 'mode') = 'r',
		                                                                   'T1003 Vol d''identifiants',
		tbl = 'file' AND match(JSONExtractString(r, 'path'), '/cron') AND JSONExtractString(r, 'mode') != 'r',
		                                                                   'T1053 Persistance (cron)',
		tbl = 'file' AND match(JSONExtractString(r, 'path'), 'authorized_keys$') AND JSONExtractString(r, 'mode') != 'r',
		                                                                   'T1098 Persistance (cle SSH)',
		tbl = 'listen' AND JSONExtractUInt(r, 'port') NOT IN (22, 53),     'T1571 Port non standard (ecoute)',
		tbl = 'priv' AND JSONExtractString(r, 'kind') = 'userns_create',   'T1611 Evasion (namespace)',
		'') AS technique,
	multiIf(
		tbl = 'exec',   JSONExtractString(r, 'path'),
		tbl = 'watch',  concat(JSONExtractString(r, 'address'), ':', toString(JSONExtractUInt(r, 'port'))),
		tbl = 'dns',    concat(JSONExtractString(r, 'names', 1, 'name'), ' -> ', JSONExtractString(r, 'address')),
		tbl = 'priv',   concat('uid ', toString(JSONExtractUInt(r, 'uid')), ' -> euid ', toString(JSONExtractUInt(r, 'euid'))),
		tbl = 'file',   concat(JSONExtractString(r, 'path'), ' [', JSONExtractString(r, 'mode'), ']'),
		tbl = 'listen', concat(JSONExtractString(r, 'proto'), ' ', JSONExtractString(r, 'address'), ':', toString(JSONExtractUInt(r, 'port'))),
		'') AS preuve,
	tbl AS source
	FROM ev
)
SELECT formatDateTime(toDateTime64(min(ts), 3), '%H:%i:%S.%f') AS heure, technique,
       any(coalesce(nullIf(exe.name, ''), '?')) AS processus, preuve, any(source) AS table_
FROM det LEFT JOIN exe ON det.id = exe.id
WHERE technique != '' AND ts BETWEEN {start:Float64} AND {end:Float64}
GROUP BY technique, preuve
ORDER BY min(ts)
FORMAT PrettyCompactMonoBlock
