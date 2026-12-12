using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using WinPulse.Shared;

namespace WinPulse.Engine;

public static class TriageEngine
{
    private static readonly Regex QuotedSecret = new(
        "(?i)(password|passwd|pwd|token|secret|api[_-]?key|client_secret|access_token)(\\s*[:=]\\s*|\\s+)([\"'])(?:\\\\.|(?!\\3).)*\\3",
        RegexOptions.Compiled);
    private static readonly Regex BareSecret = new(
        "(?i)(password|passwd|pwd|token|secret|api[_-]?key|client_secret|access_token|-p)(\\s*[:=]\\s*|\\s+)([^\\s\"';&|]+)",
        RegexOptions.Compiled);

    public static string Redact(string? value)
    {
        if (string.IsNullOrEmpty(value)) return value ?? "";
        var v = QuotedSecret.Replace(value, "$1$2$3[REDACTED]$3");
        v = BareSecret.Replace(v, "$1$2[REDACTED]");
        return v;
    }

    public static IReadOnlyList<UnifiedDfirEvent> BuildVolatileSnapshot(IEnumerable<(int Pid, string Name, string? CommandLine)> processes)
    {
        var now = DateTime.UtcNow.ToString("o");
        var list = new List<UnifiedDfirEvent>();
        foreach (var p in processes)
        {
            var cmd = Redact(p.CommandLine);
            list.Add(new UnifiedDfirEvent(
                VaultEngine.NewId(),
                now,
                "Volatile",
                "process",
                p.Name,
                "info",
                "collected",
                new[] { "T1059" },
                null,
                null,
                new Dictionary<string, object> { ["pid"] = p.Pid, ["commandLine"] = cmd }));
        }
        return list;
    }

    public static string ExportCase(string caseId, IReadOnlyList<UnifiedDfirEvent> events, IReadOnlyDictionary<string, string> extraFiles)
    {
        VaultEngine.EnsureDirectories();
        var safeId = string.Concat(caseId.Where(ch => char.IsLetterOrDigit(ch) || ch is '-' or '_'));
        if (string.IsNullOrWhiteSpace(safeId)) safeId = "case";
        var dir = Path.Combine(VaultEngine.DfirRoot, "Cases", safeId);
        Directory.CreateDirectory(dir);
        var eventsPath = Path.Combine(dir, "events.json");
        var timelinePath = Path.Combine(dir, "DFIR_Timeline.csv");
        File.WriteAllText(eventsPath, JsonSerializer.Serialize(events, new JsonSerializerOptions { WriteIndented = true }));
        var csv = new StringBuilder();
        csv.AppendLine("timestampUtc,engine,type,severity,title,status,sha256,path");
        foreach (var ev in events)
        {
            csv.Append(Csv(ev.TimestampUtc)).Append(',')
               .Append(Csv(ev.Engine)).Append(',')
               .Append(Csv(ev.Type)).Append(',')
               .Append(Csv(ev.Severity)).Append(',')
               .Append(Csv(ev.Title)).Append(',')
               .Append(Csv(ev.Status)).Append(',')
               .Append(Csv(ev.Sha256)).Append(',')
               .Append(Csv(ev.Path)).AppendLine();
        }
        File.WriteAllText(timelinePath, csv.ToString());
        var hashes = new Dictionary<string, string>
        {
            ["events.json"] = VaultEngine.ComputeSha256(eventsPath),
            ["DFIR_Timeline.csv"] = VaultEngine.ComputeSha256(timelinePath)
        };
        foreach (var pair in extraFiles)
        {
            if (File.Exists(pair.Value))
                hashes[pair.Key] = VaultEngine.ComputeSha256(pair.Value);
        }
        var hashPath = Path.Combine(dir, "artifact-hashes.json");
        File.WriteAllText(hashPath, JsonSerializer.Serialize(hashes, new JsonSerializerOptions { WriteIndented = true }));
        hashes["artifact-hashes.json"] = VaultEngine.ComputeSha256(hashPath);
        File.WriteAllText(hashPath, JsonSerializer.Serialize(hashes, new JsonSerializerOptions { WriteIndented = true }));
        return dir;
    }

    private static string Csv(string? value)
    {
        var v = value ?? "";
        if (v.Contains('"') || v.Contains(',') || v.Contains('\n'))
            return "\"" + v.Replace("\"", "\"\"") + "\"";
        return v;
    }
}
