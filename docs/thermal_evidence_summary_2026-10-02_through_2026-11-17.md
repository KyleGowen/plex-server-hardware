# Thermal Evidence Summary: 2026-10-02 Through 2026-11-17

## Purpose And Disposition

This compact record preserves the useful findings from recent raw thermal evidence before a separate retention process is designed. The review was performed on 2026-12-02 and covered every available capture dated on or after 2026-10-02.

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
