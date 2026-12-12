using System.Text.Json;
using WinPulse.Shared;

namespace WinPulse.Engine;

public static class EngineSelfTest
{
    public static int Run()
    {
        var failures = new List<string>();
        void Check(bool cond, string name)
        {
            if (!cond) failures.Add(name);
            else Console.WriteLine("PASS " + name);
        }

        var root = Path.Combine(Path.GetTempPath(), "winpulse-selftest-" + Guid.NewGuid().ToString("N"));
        VaultEngine.RootOverride = root;
        Directory.CreateDirectory(root);
        try
        {
            TweakEngine.Reload();
            RecommendationEngine.Reload();
            var reg = new MemoryRegistryStore();
            var svc = new MemoryServiceStore();
            EngineHost.Registry = reg;
            EngineHost.Services = svc;

            Check(!VaultEngine.IsForensicLocked(), "lock starts off");
            var on = VaultEngine.SetForensicLock(true, "case-7");
            Check(on.Locked && on.Reason == "case-7" && !string.IsNullOrEmpty(on.UpdatedUtc), "lock on writes reason and timestamp");
            var legacy = """{"locked":true,"reason":"from-ps","updatedAt":"2026-01-01T00:00:00Z"}""";
            VaultEngine.AtomicWrite(VaultEngine.LockFile, legacy);
            var readLegacy = VaultEngine.GetForensicLockState();
            Check(readLegacy.Locked && readLegacy.UpdatedUtc.StartsWith("2026-01-01"), "reads PowerShell updatedAt");
            VaultEngine.SetForensicLock(false, "released");
            Check(!VaultEngine.IsForensicLocked(), "lock off");

            File.WriteAllText(VaultEngine.LockFile, "{not json");
            Check(!VaultEngine.IsForensicLocked() && VaultEngine.GetForensicLockState().Reason.Contains("corrupt"), "corrupt lock is not treated as locked");
            VaultEngine.SetForensicLock(false, "clean");

            var dry = TweakEngine.Apply("cpu_win32_priority", true, true, reg, svc);
            Check(dry.Ok && dry.DryRun && dry.After == 38, "dry-run reports desired value");
            Check(!reg.TryGetDword("HKLM", @"SYSTEM\CurrentControlSet\Control\PriorityControl", "Win32PrioritySeparation", out _), "dry-run does not write");

            var applied = TweakEngine.Apply("cpu_win32_priority", true, false, reg, svc);
            Check(applied.Ok && applied.Verified && applied.JournalId != null, "apply verifies and journals");
            Check(reg.TryGetDword("HKLM", @"SYSTEM\CurrentControlSet\Control\PriorityControl", "Win32PrioritySeparation", out var adv) && adv == 38, "registry value is 38");
            Check(VaultEngine.TryUndo(applied.JournalId!, reg, svc, out _), "undo returns ok");
            Check(!reg.TryGetDword("HKLM", @"SYSTEM\CurrentControlSet\Control\PriorityControl", "Win32PrioritySeparation", out _), "undo deletes value that did not exist");

            var svcApply = TweakEngine.Apply("services.sysmain", true, false, reg, svc);
            Check(svcApply.Verified && svc.GetStartMode("SysMain") == 4, "SysMain disabled");
            Check(VaultEngine.TryUndo(svcApply.JournalId!, reg, svc, out _) && svc.GetStartMode("SysMain") == 2, "SysMain undo restores automatic");

            VaultEngine.SetForensicLock(true, "hold");
            var blocked = TweakEngine.Apply("cpu_win32_priority", true, false, reg, svc);
            Check(!blocked.Ok && blocked.Message.Contains("Forensic Lock"), "tweak blocked while locked");
            Check(!VaultEngine.TryUndo(applied.JournalId!, reg, svc, out var undoMsg) && undoMsg.Contains("Forensic Lock"), "undo blocked while locked");
            VaultEngine.SetForensicLock(false, "go");

            reg.FailNextVerify = true;
            var multi = TweakEngine.Find("ram_bg_apps_off");
            var rolled = TweakEngine.Apply(multi!.Id, true, false, reg, svc);
            Check(!rolled.Ok && !rolled.Verified, "verify failure is reported");
            Check(multi.Operations.All(op => !reg.TryGetDword(op.Hive, op.Path, op.Name, out _)), "failed verify rolls back every operation");

            var laptop = HardwareProfileEngine.FromProbe(new HardwareProbe("cpu", 8, 16, true, true));
            var guarded = TweakEngine.Apply("cpu_power_throttling", true, true, reg, svc, laptop);
            Check(!guarded.Ok && guarded.Message.Contains("guard"), "desktop-only guard blocks laptops");

            var protectedTweak = new TweakDefinition("svc.rpc", "Expert", "services", "ServiceStart", "RpcSs", 1, 0, 0, "RpcSs", 4, 2, "", Array.Empty<TweakOp>());
            var denied = TweakEngine.ApplyDefinition(protectedTweak, true, false, reg, svc);
            Check(!denied.Ok && svc.GetStartMode("RpcSs") == 2, "protected service is refused");

            var unknown = TweakEngine.Apply("no.such", true, false, reg, svc);
            Check(!unknown.Ok, "unknown tweak id");

            Check(HardwareProfileEngine.ClassifyTier(8, 4, true) == "Low-End", "tier low-end");
            Check(HardwareProfileEngine.ClassifyTier(16, 8, true) == "Balanced", "tier balanced laptop");
            Check(HardwareProfileEngine.ClassifyTier(32, 16, false) == "Gaming / Workstation", "tier workstation");
            Check(HardwareProfileEngine.ClassifyTier(64, 4, false) == "Low-End", "few cores stay low-end");

            var dir = CatalogLoader.ResolveCatalogDir();
            using var fixDoc = JsonDocument.Parse(File.ReadAllText(Path.Combine(dir, "scoring-fixtures.json")));
            foreach (var cse in fixDoc.RootElement.GetProperty("cases").EnumerateArray())
            {
                var p = cse.GetProperty("profile");
                var profile = HardwareProfileEngine.FromProbe(new HardwareProbe("cpu", p.GetProperty("cores").GetInt32(), p.GetProperty("ramGb").GetDouble(), true, p.GetProperty("isLaptop").GetBoolean()));
                Check(profile.RecommendedTier == p.GetProperty("tier").GetString(), "tier " + cse.GetProperty("name").GetString());
                var ids = cse.GetProperty("ids").EnumerateArray().Select(x => x.GetString()!).ToArray();
                var ranked = RecommendationEngine.Rank(profile, ids);
                var expectedOrder = cse.GetProperty("expectedOrder").EnumerateArray().Select(x => x.GetString()!).ToArray();
                Check(ranked.Select(r => r.Id).SequenceEqual(expectedOrder), "order " + cse.GetProperty("name").GetString());
                foreach (var score in cse.GetProperty("scores").EnumerateObject())
                {
                    var got = ranked.First(r => r.Id == score.Name).Score;
                    Check(Math.Abs(got - score.Value.GetDouble()) < 0.0001, "score " + score.Name + " " + cse.GetProperty("name").GetString());
                }
            }

            using var redDoc = JsonDocument.Parse(File.ReadAllText(Path.Combine(dir, "redact-fixtures.json")));
            foreach (var row in redDoc.RootElement.EnumerateArray())
                Check(TriageEngine.Redact(row.GetProperty("in").GetString()) == row.GetProperty("out").GetString(), "redact " + row.GetProperty("in").GetString());

            var before = new MeasurementSnapshot("t0", 10, 1000, 0, 40, 12000);
            var after = new MeasurementSnapshot("t1", 6.5, 800, 0, 35, 9000);
            var delta = MeasurementEngine.Compare(before, after);
            Check(delta.WorkingSetMbDelta == -200 && delta.ProcessCountDelta == -5 && delta.BootDurationMsDelta == -3000 && delta.CpuPercentDelta == -3.5, "measurement delta");

            var events = TriageEngine.BuildVolatileSnapshot(new (int, string, string?)[] { (4, "cmd.exe", "cmd /c password=hunter2") });
            Check((events[0].Data!["commandLine"]?.ToString() ?? "").Contains("[REDACTED]") && !(events[0].Data["commandLine"]?.ToString() ?? "").Contains("hunter2"), "volatile command redacted");
            var caseDir = TriageEngine.ExportCase("case_1", events, new Dictionary<string, string>());
            var hashFile = Path.Combine(caseDir, "artifact-hashes.json");
            using var hashes = JsonDocument.Parse(File.ReadAllText(hashFile));
            var eventsHash = VaultEngine.ComputeSha256(Path.Combine(caseDir, "events.json"));
            Check(hashes.RootElement.GetProperty("events.json").GetString() == eventsHash, "case bundle hashes events.json");
            Check(File.ReadAllText(Path.Combine(caseDir, "DFIR_Timeline.csv")).Contains("cmd.exe"), "timeline contains process");

            var pipe = EngineHost.Dispatch(new PipeRequest("lock.on", """{"reason":"pipe"}""", false));
            Check(pipe.Ok && VaultEngine.IsForensicLocked(), "dispatch lock.on");
            var pipeTweak = EngineHost.Dispatch(new PipeRequest("tweak", """{"id":"cpu_win32_priority","enable":true}""", true));
            Check(!pipeTweak.Ok, "dispatch tweak blocked");
            EngineHost.Dispatch(new PipeRequest("unlock", "{}", false));
            var pipeOk = EngineHost.Dispatch(new PipeRequest("tweak", """{"id":"cpu_win32_priority","enable":true}""", false));
            Check(pipeOk.Ok, "dispatch tweak apply");
            var status = EngineHost.Dispatch(new PipeRequest("vault.status", "{}", false));
            Check(status.Ok && status.DataJson.Contains("journalEntriesApprox"), "vault status");
            var catalog = TweakEngine.Catalog;
            Check(catalog.Count >= 60 && catalog.All(t => !string.IsNullOrWhiteSpace(t.Id)), "catalog loaded");
            Check(catalog.Select(t => t.Id).Distinct(StringComparer.OrdinalIgnoreCase).Count() == catalog.Count, "catalog ids unique");

            Console.WriteLine(failures.Count == 0 ? "ALL PASS" : "FAILURES " + failures.Count);
            foreach (var f in failures) Console.WriteLine("FAIL " + f);
            return failures.Count == 0 ? 0 : 1;
        }
        finally
        {
            VaultEngine.RootOverride = null;
            try { Directory.Delete(root, true); } catch { }
        }
    }
}
