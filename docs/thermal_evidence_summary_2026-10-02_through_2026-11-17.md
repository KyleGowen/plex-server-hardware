# Thermal Evidence Summary Log

## Purpose And Disposition

This compact record preserves useful findings from raw thermal evidence before processed files are removed. The baseline review was performed on 2026-12-02 and covered every available capture dated on or after 2026-10-02 through the last capture on 2026-11-17. Later biweekly findings are appended below.

The raw files were **not deleted, moved, compressed, or modified** during this review. They remain under `docs/crash_logs/thermal/` and are still excluded from git.

## Evidence Reviewed

- 22 raw CSV/JSONL files totaling about 20.09 GiB.
- CSV and JSONL contain the same sensor readings in different formats. Statistics below use CSV only so readings are not double-counted.
- Three substantive logger sessions provided about 215 hours 26 minutes of coverage:
  - 2026-10-14 09:47 PDT through 2026-10-17 09:47 PDT.
  - 2026-11-11 08:00 PST through 2026-11-14 07:25 PST.
  - 2026-11-14 20:21 PST through 2026-11-17 20:21 PST.
- There was no usable capture from 2026-10-02 through 2026-10-14, and coverage was not continuous between the three sessions.
- CPU temperatures came from Core Temp shared memory, GPU readings from LibreHardwareMonitor, and serial-specific drive temperatures from `smartctl`.
- `smartctl` was polled every 30 seconds and its most recent result was repeated in the two-second combined stream. Drive threshold percentages therefore approximate time exposure, not independent SMART polls.

## Executive Finding

The captured system was operating in a sustained high-temperature state across CPU, GPU, SSD, and HDD sensors. This was not a handful of transient outliers:

- The hottest CPU core averaged 90.9 C and was at or above 90 C for approximately 63.1% of captured samples.
- The GPU hotspot averaged 82.2 C and was at or above 80 C for approximately 75.8% of captured samples.
- Every monitored drive averaged at least 66.6 C. Four HDDs averaged between 76.7 C and 79.7 C, with observed peaks from 82 C through 85 C.
- The Samsung OS SSD averaged 72.1 C and peaked at 81 C.
- Average CPU load was only 8.9%, so the sustained CPU heat cannot be explained by continuously high reported CPU utilization alone.

These readings establish a serious cooling/airflow condition during the captured periods. They do **not** establish that heat caused the historical hard resets: the current Windows System log contains no matching Kernel-Power 41, EventLog 6008, fatal WHEA-Logger, or HAL IOMMU event inside any of the three capture windows.

## CPU And GPU Summary

| Sensor | Minimum | Average | Maximum | Threshold exposure |
|---|---:|---:|---:|---|
| CPU hottest core | 51.5 C | 90.9 C | 100.5 C | 85.4% at/above 80 C; 63.1% at/above 90 C |
| CPU package power | 2.3 W | 39.8 W | 141.2 W | 263 samples at/above 80 W |
| CPU total load | 1.7% | 8.9% | 93.5% | 66 samples at/above 80% |
| GPU core | 55.0 C | 71.7 C | 89.0 C | 1.6% at/above 80 C |
| GPU hotspot | 65.8 C | 82.2 C | 99.9 C | 75.8% at/above 80 C; 1.6% at/above 90 C |
| GPU fan | 1,734 RPM | 2,090 RPM | 2,713 RPM | No stopped-fan sample observed |

The CPU peak was verified at 2026-10-14 10:11:39 PDT: core 3 reported 100.5 C while the other cores ranged from 76.5 C to 87.5 C. Each of the three sessions independently reached a 100.5 C hottest-core maximum.

Temperatures improved modestly between sessions but remained excessive:

| Session | Hottest-core average | GPU-hotspot average | Hottest-drive average |
|---|---:|---:|---:|
| 2026-10-14 through 2026-10-17 | 93.1 C | 84.1 C | 81.1 C |
| 2026-11-11 through 2026-11-14 | 90.1 C | 81.4 C | 79.4 C |
| 2026-11-14 through 2026-11-17 | 89.6 C | 81.3 C | 78.5 C |

## Drive Temperature Summary

| Drive | Minimum | Average | Maximum | At/above 60 C | At/above 80 C |
|---|---:|---:|---:|---:|---:|
| Samsung 840 EVO 250 GB `S1DDNWAF903275D` | 50 C | 72.1 C | 81 C | 99.6% | <0.1% |
| Seagate 16 TB `ZVTBPM4J` | 57 C | 77.6 C | 83 C | 99.8% | 22.5% |
| Seagate 20 TB `ZYD022FT` | 47 C | 66.6 C | 73 C | 98.3% | 0% |
| Seagate 20 TB `ZYD02EQ2` | 58 C | 79.7 C | 85 C | 100% | 60.6% |
| Seagate 20 TB `ZYD046SE` | 56 C | 76.7 C | 82 C | 99.8% | 11.6% |
| Seagate 20 TB `ZYE00444` | 58 C | 78.5 C | 84 C | 99.9% | 34.7% |
| Seagate 8 TB `ZCT0QF7Y` | 52 C | 72.0 C | 78 C | 99.1% | 0% |
| Seagate 8 TB `ZCT1AK4D` | 55 C | 74.9 C | 81 C | 99.4% | 4.7% |

The worst simultaneous drive sample was verified at 2026-10-15 21:14:22 PDT. The eight serial-specific readings were 85, 83, 78, 84, 81, 73, 81, and 78 C. Because all drives were elevated together, the evidence favors a system-wide airflow or ambient-temperature problem over a single bad temperature sensor.

## Crash Correlation And Limits

- No Kernel-Power 41, EventLog 6008, fatal WHEA-Logger 1, or HAL 15 event was present inside the three captured windows when the System log was queried on 2026-12-02.
- The sessions ended without a matching retained crash event. Their endpoints must not be treated as confirmed crashes.
- The logger does not capture PSU voltage rails, so it cannot exclude power-delivery faults.
- The capture windows are intermittent and do not cover every reported stability incident.
- This summary shows a persistent thermal problem but does not supersede the stability tracker or prove a single crash root cause.

## Preserved Conclusions

1. Cooling and airflow required attention during all three recent capture sessions; the issue affected the whole chassis, not only one component.
2. `ZYD02EQ2` was the hottest drive overall, averaging 79.7 C and spending about 60.6% of captured time at or above 80 C.
3. CPU cooling was also inadequate or its telemetry path requires validation: a hottest-core average near 91 C at only 8.9% average total CPU load is abnormal.
4. GPU cooling was active—the fan never appeared stopped—but the hotspot still remained at or above 80 C for most of the captured period.
5. A future validation pass should use a much smaller rolling or bucketed dataset after airflow remediation, preserving summaries rather than duplicate multi-gigabyte CSV and JSONL streams.

## Processed Raw Evidence Manifest

The baseline review processed the following 11 CSV files and their same-stem JSONL copies. These exact markers authorize the recurring workflow to delete only these verified raw files after this updated summary and the workflow skill are committed and pushed. Older evidence is not marked, was not included in the baseline review, and must not be deleted by this workflow.

<!-- thermal-evidence-file:v1 name="libre-sensors-20261014-094748-1b268618.csv" sha256="5223FC3927D174D72066C3E4023B5089B8D28B2B2E733854548FB518711AA9C4" jsonl="libre-sensors-20261014-094748-1b268618.jsonl" jsonl_length="1467585123" jsonl_mtime_utc="2026-10-15T16:47:49.7240637Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261015-094749-1b268618.csv" sha256="395A2FEBB7F5BB5C441D04B51743EC4E24815A957D8A1CB50DCCA845EE194BB1" jsonl="libre-sensors-20261015-094749-1b268618.jsonl" jsonl_length="1475795515" jsonl_mtime_utc="2026-10-16T16:47:51.7619584Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261016-094751-1b268618.csv" sha256="5FEDCDCA5494BF7209CDF78E184DF1B79567D866AA41AD5B3582A1CA28F2C99B" jsonl="libre-sensors-20261016-094751-1b268618.jsonl" jsonl_length="1477600507" jsonl_mtime_utc="2026-10-17T16:47:53.6504600Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261017-094753-1b268618.csv" sha256="AF99558BF81B673E4EB0F223B8120D6F41EA9B6F2F763F6F0709D7ABDD063F0E" jsonl="libre-sensors-20261017-094753-1b268618.jsonl" jsonl_length="0" jsonl_mtime_utc="2026-10-17T16:47:53.6691975Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261111-080018-5334ae3b.csv" sha256="4CD53CF83A3036A0346527485E0E6C226C01AA8AE68EC1C32319A76ABE372A94" jsonl="libre-sensors-20261111-080018-5334ae3b.jsonl" jsonl_length="1642668593" jsonl_mtime_utc="2026-11-12T16:00:19.3683212Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261112-080019-5334ae3b.csv" sha256="B4208EF4E2E0E3D2A416DD5AD853A428398C537594E7D21F7172004E0C2EFF13" jsonl="libre-sensors-20261112-080019-5334ae3b.jsonl" jsonl_length="1643335923" jsonl_mtime_utc="2026-11-13T16:00:21.6796450Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261113-080021-5334ae3b.csv" sha256="682CED3FAA12856D4E77F77E174DD8C68C2FEF62EDA13B60532C38390F1CB23E" jsonl="libre-sensors-20261113-080021-5334ae3b.jsonl" jsonl_length="1603592778" jsonl_mtime_utc="2026-11-14T15:25:42.1879198Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261114-202118-f83cb189.csv" sha256="5FCDFF3202E22F899382C41938787821ACACAD8F6508FC659B5E6E320731FC59" jsonl="libre-sensors-20261114-202118-f83cb189.jsonl" jsonl_length="1477204428" jsonl_mtime_utc="2026-11-16T04:21:19.7394610Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261115-202119-f83cb189.csv" sha256="561ACB0D2BF24DC677FD521E61EC75B2305252C3CDE6AE678A3CFB44CFAA97D9" jsonl="libre-sensors-20261115-202119-f83cb189.jsonl" jsonl_length="1466410936" jsonl_mtime_utc="2026-11-17T04:21:20.3471343Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261116-202120-f83cb189.csv" sha256="5DA49730F2E322D71DD72DF9C1E6C890CE55162A93554A3016DD70DF5930CC0E" jsonl="libre-sensors-20261116-202120-f83cb189.jsonl" jsonl_length="1459420653" jsonl_mtime_utc="2026-11-18T04:21:21.9506924Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261117-202121-f83cb189.csv" sha256="5B9CA8832E41EBBA65B8B26E07729E5BD3D89F89472C89E814A4151C623064BF" jsonl="libre-sensors-20261117-202121-f83cb189.jsonl" jsonl_length="34917" jsonl_mtime_utc="2026-11-18T04:21:24.4615710Z" -->

## Biweekly Thermal Evidence Update: 2026-12-13

Processed 7 closed CSV capture file(s) and their same-stem JSONL copies (14.68 GiB total raw evidence). Active or recently modified files were excluded.

### Capture Coverage

- `2026-12-03T02:02:00.4749673-08:00` through `2026-12-06T02:01:48.3270523-08:00` (session `f01fd8e2`).
- `2026-12-09T07:37:45.6556112-08:00` through `2026-12-11T02:44:07.3495050-08:00` (session `72ef9a43`).
- `2026-12-11T02:46:26.7012802-08:00` through `2026-12-13T02:46:27.7007686-08:00` (session `2a8d457f`).

### CPU And GPU

| Sensor | Minimum | Average | Maximum | At/above 80 C | At/above 90 C |
|---|---:|---:|---:|---:|---:|
| CPU hottest core | 52.5 C | 92.3 C | 100.5 C | 85.9% | 72.2% |
| GPU core | 52 C | 72.8 C | 89 C | 10.7% | 0% |
| GPU hotspot | 62.3 C | 83.4 C | 100.1 C | 82.5% | 10.7% |

### Drive Temperatures

| Drive | Minimum | Average | Maximum | At/above 60 C | At/above 80 C |
|---|---:|---:|---:|---:|---:|
| Samsung SSD 840 EVO 250GB [S1DDNWAF903275D] | 47 C | 72.1 C | 81 C | 93.3% | 0% |
| ST16000NE000-3UN101 [ZVTBPM4J] | 55 C | 77.6 C | 83 C | 99.7% | 40.6% |
| ST20000NM000H-3KV103 [ZYD022FT] | 45 C | 66.3 C | 74 C | 91.5% | 0% |
| ST20000NM000H-3KV103 [ZYD02EQ2] | 58 C | 79.7 C | 85 C | 99.9% | 69.5% |
| ST20000NM000H-3KV103 [ZYD046SE] | 56 C | 76.7 C | 82 C | 99.8% | 19% |
| ST20000NM000H-3KV103 [ZYE00444] | 57 C | 78.6 C | 86 C | 99.8% | 55.1% |
| ST8000DM004-2CX188 [ZCT0QF7Y] | 48 C | 72.2 C | 79 C | 93% | 0% |
| ST8000DM004-2CX188 [ZCT1AK4D] | 52 C | 75.3 C | 82 C | 93.8% | 15.2% |

### Interpretation

- Highest observed thermal reading: 100.5 in `CPU hottest core C` at `2026-12-03T02:02:32.2288162-08:00`.
- Matching retained Kernel-Power 41, EventLog 6008, fatal WHEA-Logger 1, or HAL 15 events found inside these capture windows: 0.
- Elevated temperatures establish a cooling condition but do not by themselves prove crash causation.

### Processed Raw Evidence

The following markers are the deletion authority for exact processed files after this summary is committed and verified on origin/main.

<!-- thermal-evidence-file:v1 name="libre-sensors-20261203-020200-f01fd8e2.csv" sha256="7EC5EC685445AA0B6E1D8E0A52D76864545A1F1846D775D244C0821A52ACFFA1" jsonl="libre-sensors-20261203-020200-f01fd8e2.jsonl" jsonl_length="1450602984" jsonl_mtime_utc="2026-12-04T10:02:02.0091032Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261204-020202-f01fd8e2.csv" sha256="50FAC9FCC56B50984C80963D21D144B2C5756513F8ECDD4DAEDF63A52381AC84" jsonl="libre-sensors-20261204-020202-f01fd8e2.jsonl" jsonl_length="1466060256" jsonl_mtime_utc="2026-12-05T10:02:03.9757307Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261205-020203-f01fd8e2.csv" sha256="46BAB793918AAB4285730CF69E7C3D2BB8FBD01B4592766432A3B2E3AB5887FF" jsonl="libre-sensors-20261205-020203-f01fd8e2.jsonl" jsonl_length="1454785996" jsonl_mtime_utc="2026-12-06T10:01:48.7672087Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261209-073745-72ef9a43.csv" sha256="254D337F30E8F816817E36A0DA49E6F3A5D27CA6BC53823C0A7DFA135C7F2504" jsonl="libre-sensors-20261209-073745-72ef9a43.jsonl" jsonl_length="1429731637" jsonl_mtime_utc="2026-12-10T15:37:47.5355736Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261210-073747-72ef9a43.csv" sha256="944BCDB892F1A94C9F43420C54714F985E2035FA9448E0C25B381DCA2EA88E17" jsonl="libre-sensors-20261210-073747-72ef9a43.jsonl" jsonl_length="1132259457" jsonl_mtime_utc="2026-12-11T10:44:08.2933589Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261211-024626-2a8d457f.csv" sha256="41613D20E8A2270F3673A215EA6D4F695E30452B76F2F3A9FFE9003EC82C9713" jsonl="libre-sensors-20261211-024626-2a8d457f.jsonl" jsonl_length="1618816832" jsonl_mtime_utc="2026-12-12T10:46:27.5309730Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261212-024627-2a8d457f.csv" sha256="BBA7080002701980F331AB41CC0CE5A02616F37262B0B7C95109CC820C5FABC5" jsonl="libre-sensors-20261212-024627-2a8d457f.jsonl" jsonl_length="1464621874" jsonl_mtime_utc="2026-12-13T10:46:28.5823233Z" -->

## Biweekly Thermal Evidence Update: 2026-12-21

Processed 2 closed CSV capture file(s) and their same-stem JSONL copies (2.08 GiB total raw evidence). Active or recently modified files were excluded.

### Capture Coverage

- `2026-12-13T02:46:30.6244589-08:00` through `2026-12-14T02:46:28.2160331-08:00` (session `2a8d457f`).

### CPU And GPU

| Sensor | Minimum | Average | Maximum | At/above 80 C | At/above 90 C |
|---|---:|---:|---:|---:|---:|
| CPU hottest core | 70.5 C | 91.6 C | 100.5 C | 86.4% | 67.5% |
| GPU core | 68 C | 72.6 C | 92 C | 8% | 2.9% |
| GPU hotspot | 78 C | 83.2 C | 102.7 C | 76.6% | 8% |

### Drive Temperatures

| Drive | Minimum | Average | Maximum | At/above 60 C | At/above 80 C |
|---|---:|---:|---:|---:|---:|
| Samsung SSD 840 EVO 250GB [S1DDNWAF903275D] | 68 C | 72 C | 82 C | 100% | 0.1% |
| ST16000NE000-3UN101 [ZVTBPM4J] | 75 C | 77.7 C | 81 C | 100% | 19.6% |
| ST20000NM000H-3KV103 [ZYD022FT] | 63 C | 66.1 C | 71 C | 100% | 0% |
| ST20000NM000H-3KV103 [ZYD02EQ2] | 77 C | 79.7 C | 83 C | 100% | 56.4% |
| ST20000NM000H-3KV103 [ZYD046SE] | 74 C | 76.7 C | 80 C | 100% | 0.3% |
| ST20000NM000H-3KV103 [ZYE00444] | 76 C | 78.6 C | 84 C | 100% | 24.9% |
| ST8000DM004-2CX188 [ZCT0QF7Y] | 68 C | 72 C | 77 C | 100% | 0% |
| ST8000DM004-2CX188 [ZCT1AK4D] | 71 C | 75.3 C | 81 C | 100% | 10.7% |

### Interpretation

- Highest observed thermal reading: 102.7 in `GPU hotspot C` at `2026-12-13T21:03:56.4341445-08:00`.
- Matching retained Kernel-Power 41, EventLog 6008, fatal WHEA-Logger 1, or HAL 15 events found inside these capture windows: 0.
- Elevated temperatures establish a cooling condition but do not by themselves prove crash causation.

### Processed Raw Evidence

The following markers are the deletion authority for exact processed files after this summary is committed and verified on origin/main.

<!-- thermal-evidence-file:v1 name="libre-sensors-20261213-024628-2a8d457f.csv" sha256="B6F628291BCB6E54BBFDF6AEDEC213C9D0D100502D6DF16CDCBEFB9A0D27C0CA" jsonl="libre-sensors-20261213-024628-2a8d457f.jsonl" jsonl_length="1419419217" jsonl_mtime_utc="2026-12-14T10:46:30.1782003Z" -->
<!-- thermal-evidence-file:v1 name="libre-sensors-20261214-024630-2a8d457f.csv" sha256="AF99558BF81B673E4EB0F223B8120D6F41EA9B6F2F763F6F0709D7ABDD063F0E" jsonl="libre-sensors-20261214-024630-2a8d457f.jsonl" jsonl_length="0" jsonl_mtime_utc="2026-12-14T10:46:30.2032044Z" -->
