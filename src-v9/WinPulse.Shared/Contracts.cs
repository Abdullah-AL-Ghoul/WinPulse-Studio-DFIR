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

public sealed record MeasurementDelta(
    long WorkingSetMbDelta,
    int ProcessCountDelta,
    int BootDurationMsDelta,
    double CpuPercentDelta);

public sealed record HardwareProfile(
    string CpuName,
    int LogicalCores,
    double TotalRamGb,
    bool IsSsd,
    bool IsLaptop,
    string RecommendedTier);

public sealed record ForensicLockState(
    bool Locked,
    string Reason,
    string UpdatedUtc,
    string? LockedBy);

public sealed record VaultStatus(
    bool ForensicLocked,
    string LockReason,
    string LockUpdatedUtc,
    string VaultRoot,
    string DfirRoot,
    bool JournalExists,
    int JournalEntriesApprox);

public sealed record TweakOp(string Hive, string Path, string Name, int ValueOn, int ValueOff);

public sealed record TweakDefinition(
    string Id,
    string Risk,
    string Category,
    string Kind,
    string Title,
    int Gain,
    double MinRamGb,
    double MaxRamGb,
    string? Service,
    int ValueOn,
    int ValueOff,
    string Guard,
    IReadOnlyList<TweakOp> Operations);

public sealed record TweakApplyResult(
    bool Ok,
    bool DryRun,
    bool Verified,
    string Id,
    string Message,
    string? JournalId,
    int? Before,
    int? After);

public sealed record ScoredTweak(string Id, string Title, string Risk, string Category, double Score, string Reason);

public sealed record JournalEntry(
    string Id,
    string TimestampUtc,
    string Kind,
    string Target,
    string Action,
    string? BeforeValue,
    string? AfterValue,
    string Status,
    bool Verified,
    string? UndoJson);
