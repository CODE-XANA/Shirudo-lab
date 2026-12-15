SELECT LogAttributes['shirudo.map.name'] AS table_, count() AS records,
       round(quantile(0.5)(toFloat64(toUnixTimestamp64Nano(Timestamp)) / 1e9 - toFloat64(toUInt64(JSONExtractString(r,'first_seen_unix_nano'))) / 1e9), 1) AS delai_median_s,
       round(max(toFloat64(toUnixTimestamp64Nano(Timestamp)) / 1e9 - toFloat64(toUInt64(JSONExtractString(r,'first_seen_unix_nano'))) / 1e9), 1) AS delai_max_s
FROM shirudo.otel_logs ARRAY JOIN JSONExtractArrayRaw(Body,'records') AS r
WHERE EventName='shirudo.bpf.map.snapshot'
  AND toFloat64(toUInt64(JSONExtractString(r,'first_seen_unix_nano')))/1e9 BETWEEN {start:Float64} AND {end:Float64}
GROUP BY table_ WITH TOTALS ORDER BY records DESC FORMAT PrettyCompactMonoBlock
