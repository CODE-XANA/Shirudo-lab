SELECT JSONExtractString(r,'path') AS path, JSONExtractString(r,'name') AS name, sum(toUInt64(JSONExtractString(r,'exec_count'))) AS execs
FROM shirudo.otel_logs ARRAY JOIN JSONExtractArrayRaw(Body,'records') AS r
WHERE LogAttributes['shirudo.map.name']='exec' AND JSONExtractUInt(r,'uid')=2002
GROUP BY path, name ORDER BY execs DESC FORMAT PrettyCompactMonoBlock
