using System.Text.Json;
using WinPulse.Shared;

namespace WinPulse.Engine;

public static class EngineHost
{
    public static IRegistryStore Registry { get; set; } = new WindowsRegistryStore();
    public static IServiceStore Services { get; set; } = new WindowsServiceStore();

    public static PipeResponse Dispatch(PipeRequest req)
    {
        try
        {
            return req.Action switch
            {
                "health" => Ok("v9.1.0 Engine Online", new { version = "9.1.0", engine = "NET8-NamedPipe" }),
                "vault.status" => Ok("Vault status", VaultEngine.GetVaultStatus()),
                "lock.get" => Ok("Forensic lock state", VaultEngine.GetForensicLockState()),
                "lock.on" or "lock" => Ok("Forensic Lock ACTIVE", VaultEngine.SetForensicLock(true, Reason(req.PayloadJson))),
                "lock.off" or "unlock" => Ok("Forensic Lock Released", VaultEngine.SetForensicLock(false, Reason(req.PayloadJson) ?? "Released by user")),
                "lock.set" => LockSet(req.PayloadJson),
                "measure" => Ok("Measurement captured", MeasurementEngine.Capture()),
                "measure.compare" => Compare(req.PayloadJson),
                "hardware" => Ok("Hardware profiled", HardwareProfileEngine.Detect()),
                "recommend" => Ok("Recommendations", RecommendationEngine.Rank(HardwareProfileEngine.Detect())),
                "catalog.list" => Ok("Catalog", TweakEngine.Catalog),
                "tweak" => Tweak(req),
                "tweak.undo" => Undo(req.PayloadJson),
                "triage.redact" => Ok("Redacted", new { text = TriageEngine.Redact(ReadString(req.PayloadJson, "text")) }),
                "triage.export" => Export(req.PayloadJson),
                _ => new PipeResponse(false, "Unknown action: " + req.Action, "{}")
            };
        }
        catch (Exception ex)
        {
            return new PipeResponse(false, ex.Message, "{}");
        }
    }

    private static PipeResponse Tweak(PipeRequest req)
    {
        var id = ReadString(req.PayloadJson, "id");
        if (string.IsNullOrWhiteSpace(id)) id = req.PayloadJson.Trim().Trim('"');
        bool enable = true;
        if (!string.IsNullOrWhiteSpace(req.PayloadJson) && req.PayloadJson.TrimStart().StartsWith("{"))
        {
            using var doc = JsonDocument.Parse(req.PayloadJson);
            if (doc.RootElement.TryGetProperty("enable", out var en)) enable = en.GetBoolean();
        }
        var result = TweakEngine.Apply(id, enable, req.DryRun, Registry, Services, HardwareProfileEngine.Detect());
        return new PipeResponse(result.Ok, result.Message, JsonSerializer.Serialize(result, VaultEngine.SerializerOptions));
    }

    private static PipeResponse Undo(string payload)
    {
        var id = ReadString(payload, "journalId");
        if (string.IsNullOrWhiteSpace(id)) id = ReadString(payload, "id");
        var ok = VaultEngine.TryUndo(id, Registry, Services, out var message);
        return new PipeResponse(ok, message, JsonSerializer.Serialize(new { journalId = id }));
    }

    private static PipeResponse Compare(string payload)
    {
        var before = JsonSerializer.Deserialize<MeasurementSnapshot>(Extract(payload, "before"), VaultEngine.SerializerOptions);
        var after = JsonSerializer.Deserialize<MeasurementSnapshot>(Extract(payload, "after"), VaultEngine.SerializerOptions);
        if (before == null || after == null) return new PipeResponse(false, "before/after required", "{}");
        return Ok("Delta", MeasurementEngine.Compare(before, after));
    }

    private static PipeResponse Export(string payload)
    {
        var caseId = ReadString(payload, "caseId");
        if (string.IsNullOrWhiteSpace(caseId)) caseId = "live-" + DateTime.UtcNow.ToString("yyyyMMddHHmmss");
        var events = TriageEngine.BuildVolatileSnapshot(new (int, string, string?)[] { (Environment.ProcessId, "WinPulse.Engine", "engine --pipe") });
        var dir = TriageEngine.ExportCase(caseId, events, new Dictionary<string, string>());
        return Ok("Case exported", new { caseId, directory = dir });
    }

    private static PipeResponse LockSet(string payload)
    {
        using var doc = JsonDocument.Parse(string.IsNullOrWhiteSpace(payload) ? "{}" : payload);
        bool locked = doc.RootElement.TryGetProperty("locked", out var lp) && lp.GetBoolean();
        string? reason = doc.RootElement.TryGetProperty("reason", out var rp) ? rp.GetString() : null;
        return Ok(locked ? "Forensic Lock ACTIVE" : "Forensic Lock Released", VaultEngine.SetForensicLock(locked, reason));
    }

    private static PipeResponse Ok(string message, object data) =>
        new(true, message, JsonSerializer.Serialize(data, VaultEngine.SerializerOptions));

    private static string? Reason(string payload) =>
        string.IsNullOrWhiteSpace(payload) || !payload.TrimStart().StartsWith("{") ? null : ReadString(payload, "reason");

    private static string ReadString(string payload, string name)
    {
        if (string.IsNullOrWhiteSpace(payload) || !payload.TrimStart().StartsWith("{")) return "";
        using var doc = JsonDocument.Parse(payload);
        return doc.RootElement.TryGetProperty(name, out var p) ? p.GetString() ?? "" : "";
    }

    private static string Extract(string payload, string name)
    {
        using var doc = JsonDocument.Parse(payload);
        return doc.RootElement.GetProperty(name).GetRawText();
    }
}
