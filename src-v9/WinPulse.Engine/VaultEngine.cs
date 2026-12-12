using System.Security.Cryptography;
using System.Text.Json;
using WinPulse.Shared;

namespace WinPulse.Engine;

public static class VaultEngine
{
    private static readonly object Gate = new();
    public static string? RootOverride { get; set; }

    public static string VaultRoot => RootOverride ?? Path.Combine(AppContext.BaseDirectory, "Vault");
    public static string DfirRoot => Path.Combine(VaultRoot, "DFIR");
    public static string LockFile => Path.Combine(DfirRoot, "forensic_lock.json");
    public static string JournalPath => Path.Combine(VaultRoot, "undo_journal.json");
    public static string LogsDir => Path.Combine(VaultRoot, "Logs");

    public static void EnsureDirectories()
    {
        Directory.CreateDirectory(VaultRoot);
        Directory.CreateDirectory(DfirRoot);
        Directory.CreateDirectory(Path.Combine(DfirRoot, "Cases"));
        Directory.CreateDirectory(Path.Combine(DfirRoot, "Quarantine"));
        Directory.CreateDirectory(LogsDir);
        if (!File.Exists(JournalPath))
            AtomicWrite(JournalPath, "[]");
    }

    public static ForensicLockState GetForensicLockState()
    {
        EnsureDirectories();
        if (!File.Exists(LockFile))
            return new ForensicLockState(false, "", "", null);
        try
        {
            using var doc = JsonDocument.Parse(File.ReadAllText(LockFile));
            var root = doc.RootElement;
            bool locked = root.TryGetProperty("locked", out var lp) && lp.ValueKind == JsonValueKind.True;
            string reason = ReadString(root, "reason");
            string updated = ReadString(root, "updatedUtc");
            if (string.IsNullOrEmpty(updated)) updated = ReadString(root, "updatedAt");
            string? by = root.TryGetProperty("lockedBy", out var bp) ? bp.GetString() : null;
            return new ForensicLockState(locked, reason, updated, by);
        }
        catch
        {
            return new ForensicLockState(false, "Lock file corrupted", DateTime.UtcNow.ToString("o"), null);
        }
    }

    public static bool IsForensicLocked() => GetForensicLockState().Locked;

    public static ForensicLockState SetForensicLock(bool locked, string? reason = null, string? lockedBy = null)
    {
        EnsureDirectories();
        if (string.IsNullOrWhiteSpace(reason))
            reason = locked ? "Active DFIR Investigation (Read-Only)" : "Released by user";
        var payload = new
        {
            locked,
            reason,
            updatedUtc = DateTime.UtcNow.ToString("o"),
            updatedAt = DateTime.UtcNow.ToString("o"),
            lockedBy = lockedBy ?? Environment.UserName
        };
        AtomicWrite(LockFile, JsonSerializer.Serialize(payload, new JsonSerializerOptions { WriteIndented = true }));
        AppendLog($"LOCK={(locked ? "ON" : "OFF")} | {reason}");
        return GetForensicLockState();
    }

    public static string ComputeSha256(string path)
    {
        using var sha = SHA256.Create();
        using var fs = File.OpenRead(path);
        return Convert.ToHexString(sha.ComputeHash(fs));
    }

    public static VaultStatus GetVaultStatus()
    {
        var state = GetForensicLockState();
        int count = ReadJournal().Count;
        return new VaultStatus(state.Locked, state.Reason, state.UpdatedUtc, VaultRoot, DfirRoot, File.Exists(JournalPath), count);
    }

    public static IReadOnlyList<JournalEntry> ReadJournal()
    {
        EnsureDirectories();
        lock (Gate)
        {
            try
            {
                var raw = File.ReadAllText(JournalPath);
                var list = JsonSerializer.Deserialize<List<JournalEntry>>(raw, JsonOpts()) ?? new List<JournalEntry>();
                return list;
            }
            catch
            {
                return Array.Empty<JournalEntry>();
            }
        }
    }

    public static JournalEntry AppendJournal(JournalEntry entry)
    {
        EnsureDirectories();
        lock (Gate)
        {
            var list = ReadJournalUnlocked();
            list.Add(entry);
            AtomicWrite(JournalPath, JsonSerializer.Serialize(list, JsonOpts()));
            return entry;
        }
    }

    public static bool TryUndo(string journalId, IRegistryStore registry, IServiceStore services, out string message)
    {
        if (IsForensicLocked())
        {
            message = "Blocked by Forensic Lock.";
            return false;
        }
        JournalEntry? entry;
        lock (Gate)
        {
            entry = ReadJournalUnlocked().LastOrDefault(e => e.Id == journalId && e.Kind == "Tweak");
        }
        if (entry == null || string.IsNullOrWhiteSpace(entry.UndoJson))
        {
            message = "Undo payload not found.";
            return false;
        }
        var undo = JsonSerializer.Deserialize<UndoPayload>(entry.UndoJson, JsonOpts());
        if (undo == null)
        {
            message = "Undo payload corrupt.";
            return false;
        }
        ApplyUndo(undo, registry, services);
        AppendJournal(entry with
        {
            Id = NewId(),
            TimestampUtc = DateTime.UtcNow.ToString("o"),
            Kind = "Undo",
            Action = "Undo:" + journalId,
            Status = "OK",
            Verified = true
        });
        message = "Undone " + journalId;
        return true;
    }

    public static void ApplyUndo(UndoPayload undo, IRegistryStore registry, IServiceStore services)
    {
        if (undo.Operations is { Count: > 0 })
        {
            foreach (var op in undo.Operations)
            {
                if (op.Existed && op.Before.HasValue)
                    registry.SetDword(op.Hive, op.Path, op.Name, op.Before.Value);
                else
                    registry.DeleteValue(op.Hive, op.Path, op.Name);
            }
            return;
        }
        if (undo.Kind == "RegistryDword")
        {
            if (undo.Existed && undo.Before.HasValue && undo.Hive != null && undo.Path != null && undo.Name != null)
                registry.SetDword(undo.Hive, undo.Path, undo.Name, undo.Before.Value);
            else if (undo.Hive != null && undo.Path != null && undo.Name != null)
                registry.DeleteValue(undo.Hive, undo.Path, undo.Name);
        }
        else if (undo.Kind == "ServiceStart" && undo.Service != null && undo.Before.HasValue)
        {
            services.SetStartMode(undo.Service, undo.Before.Value);
        }
    }

    public static string NewId() => Guid.NewGuid().ToString("N")[..8];

    private static List<JournalEntry> ReadJournalUnlocked()
    {
        try
        {
            return JsonSerializer.Deserialize<List<JournalEntry>>(File.ReadAllText(JournalPath), JsonOpts()) ?? new List<JournalEntry>();
        }
        catch
        {
            return new List<JournalEntry>();
        }
    }

    private static void AppendLog(string line)
    {
        try
        {
            var file = Path.Combine(LogsDir, $"vault-{DateTime.UtcNow:yyyy-MM-dd}.log");
            File.AppendAllText(file, $"{DateTime.UtcNow:o} | {line} | User={Environment.UserName}{Environment.NewLine}");
        }
        catch { }
    }

    public static void AtomicWrite(string path, string content)
    {
        var tmp = path + ".tmp." + Guid.NewGuid().ToString("N")[..6];
        File.WriteAllText(tmp, content);
        if (File.Exists(path))
        {
            File.Copy(tmp, path, true);
            File.Delete(tmp);
        }
        else
        {
            File.Move(tmp, path);
        }
    }

    private static string ReadString(JsonElement root, string name) =>
        root.TryGetProperty(name, out var p) && p.ValueKind == JsonValueKind.String ? p.GetString() ?? "" : "";

    public static JsonSerializerOptions SerializerOptions { get; } = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        PropertyNameCaseInsensitive = true,
        WriteIndented = true
    };

    private static JsonSerializerOptions JsonOpts() => SerializerOptions;
}

public sealed class UndoPayload
{
    public string Kind { get; set; } = "";
    public string? Hive { get; set; }
    public string? Path { get; set; }
    public string? Name { get; set; }
    public string? Service { get; set; }
    public bool Existed { get; set; }
    public int? Before { get; set; }
    public List<UndoOp>? Operations { get; set; }
}

public sealed class UndoOp
{
    public string Hive { get; set; } = "";
    public string Path { get; set; } = "";
    public string Name { get; set; } = "";
    public bool Existed { get; set; }
    public int? Before { get; set; }
}
