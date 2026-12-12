using System.Text.Json;
using WinPulse.Shared;

namespace WinPulse.Engine;

public static class TweakEngine
{
    public static IReadOnlyList<TweakDefinition> Catalog { get; private set; } = CatalogLoader.LoadTweaks();

    public static void Reload() => Catalog = CatalogLoader.LoadTweaks();

    public static TweakDefinition? Find(string id) =>
        Catalog.FirstOrDefault(t => string.Equals(t.Id, id, StringComparison.OrdinalIgnoreCase));

    public static TweakApplyResult Apply(string id, bool enable, bool dryRun, IRegistryStore registry, IServiceStore services, HardwareProfile? profile = null)
    {
        var tweak = Find(id);
        if (tweak == null)
            return new TweakApplyResult(false, dryRun, false, id, "Unknown tweak id.", null, null, null);
        return ApplyDefinition(tweak, enable, dryRun, registry, services, profile);
    }

    public static TweakApplyResult ApplyDefinition(TweakDefinition tweak, bool enable, bool dryRun, IRegistryStore registry, IServiceStore services, HardwareProfile? profile = null)
    {
        var id = tweak.Id;
        if (VaultEngine.IsForensicLocked())
        {
            var state = VaultEngine.GetForensicLockState();
            return new TweakApplyResult(false, dryRun, false, id, "Blocked by Forensic Lock: " + state.Reason, null, null, null);
        }
        if (profile != null && !GuardAllows(tweak.Guard, profile))
            return new TweakApplyResult(false, dryRun, false, id, "Blocked by guard " + tweak.Guard, null, null, null);

        if (tweak.Kind == "ServiceStart")
        {
            if (string.IsNullOrWhiteSpace(tweak.Service) || WindowsStores.IsProtectedService(tweak.Service))
                return new TweakApplyResult(false, dryRun, false, id, "Protected or missing service.", null, null, null);
            if (!services.Exists(tweak.Service))
                return new TweakApplyResult(false, dryRun, false, id, "Service not found: " + tweak.Service, null, null, null);
            int desired = enable ? tweak.ValueOn : tweak.ValueOff;
            int before = services.GetStartMode(tweak.Service);
            if (dryRun)
                return new TweakApplyResult(true, true, true, id, $"Dry-run {tweak.Title}: {before} -> {desired}", null, before, desired);
            services.SetStartMode(tweak.Service, desired);
            int after = services.GetStartMode(tweak.Service);
            if (after != desired)
            {
                services.SetStartMode(tweak.Service, before);
                return new TweakApplyResult(false, false, false, id, "Verify failed; rolled back.", null, before, after);
            }
            var undo = new UndoPayload { Kind = "ServiceStart", Service = tweak.Service, Existed = true, Before = before };
            var entry = Journal("Tweak", tweak.Id, enable, before.ToString(), desired.ToString(), undo);
            return new TweakApplyResult(true, false, true, id, "Applied and verified " + tweak.Title, entry.Id, before, desired);
        }

        if (tweak.Operations.Count == 0)
            return new TweakApplyResult(false, dryRun, false, id, "Tweak has no operations.", null, null, null);

        var beforeOps = new List<UndoOp>();
        foreach (var op in tweak.Operations)
        {
            bool existed = registry.TryGetDword(op.Hive, op.Path, op.Name, out var cur);
            beforeOps.Add(new UndoOp { Hive = op.Hive, Path = op.Path, Name = op.Name, Existed = existed, Before = existed ? cur : null });
        }
        int desiredFirst = enable ? tweak.Operations[0].ValueOn : tweak.Operations[0].ValueOff;
        if (dryRun)
        {
            return new TweakApplyResult(true, true, true, id,
                $"Dry-run {tweak.Title}: {tweak.Operations.Count} value(s), first -> {desiredFirst}",
                null, beforeOps[0].Before, desiredFirst);
        }

        for (int i = 0; i < tweak.Operations.Count; i++)
        {
            var op = tweak.Operations[i];
            registry.SetDword(op.Hive, op.Path, op.Name, enable ? op.ValueOn : op.ValueOff);
        }
        bool verified = true;
        int? afterFirst = null;
        for (int i = 0; i < tweak.Operations.Count; i++)
        {
            var op = tweak.Operations[i];
            int want = enable ? op.ValueOn : op.ValueOff;
            bool ok = registry.TryGetDword(op.Hive, op.Path, op.Name, out var got) && got == want;
            if (i == 0) afterFirst = ok ? got : (registry.TryGetDword(op.Hive, op.Path, op.Name, out var raw) ? raw : null);
            if (!ok) verified = false;
        }
        var payload = new UndoPayload { Kind = "RegistryDword", Operations = beforeOps };
        if (!verified)
        {
            VaultEngine.ApplyUndo(payload, registry, services);
            return new TweakApplyResult(false, false, false, id, "Verify failed; rolled back.", null, beforeOps[0].Before, afterFirst);
        }
        var journal = Journal("Tweak", tweak.Id, enable, beforeOps[0].Before?.ToString(), desiredFirst.ToString(), payload);
        return new TweakApplyResult(true, false, true, id, "Applied and verified " + tweak.Title, journal.Id, beforeOps[0].Before, desiredFirst);
    }

    private static bool GuardAllows(string guard, HardwareProfile profile)
    {
        if (string.IsNullOrWhiteSpace(guard)) return true;
        if (guard.Contains("DesktopOnly", StringComparison.OrdinalIgnoreCase) && profile.IsLaptop) return false;
        if (guard.Contains("LaptopOnly", StringComparison.OrdinalIgnoreCase) && !profile.IsLaptop) return false;
        if (guard.Contains("SSDOnly", StringComparison.OrdinalIgnoreCase) && !profile.IsSsd) return false;
        return true;
    }

    private static JournalEntry Journal(string kind, string target, bool enable, string? before, string? after, UndoPayload undo)
    {
        var entry = new JournalEntry(
            VaultEngine.NewId(),
            DateTime.UtcNow.ToString("o"),
            kind,
            target,
            enable ? "Enable" : "Disable",
            before,
            after,
            "OK",
            true,
            JsonSerializer.Serialize(undo, VaultEngine.SerializerOptions));
        return VaultEngine.AppendJournal(entry);
    }
}
