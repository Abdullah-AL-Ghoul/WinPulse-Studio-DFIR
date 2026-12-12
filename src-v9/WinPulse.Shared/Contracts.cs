using System;
using System.Collections.Generic;

namespace WinPulse.Shared;

public sealed record PipeRequest(string Action, string PayloadJson, bool DryRun = false);
public sealed record PipeResponse(bool Ok, string Message, string DataJson);

public sealed record UnifiedDfirEvent(
    string Id,
    string TimestampUtc,
    string Engine,
    string Type,
    string Title,
    string Severity,
    string Status,
    string[] MitreTags,
    string? Sha256,
    string? Path,
    Dictionary<string, object>? Data);

public sealed record MeasurementSnapshot(
    string CapturedUtc,
    double CpuPercent,
    long WorkingSetMb,
    long StandbyMb,
    int ProcessCount,
    int LastBootDurationMs);

public sealed record HardwareProfile(
    string CpuName,
    int LogicalCores,
    double TotalRamGb,
    bool IsSsd,
    bool IsLaptop,
    string RecommendedTier);
