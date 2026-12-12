using System.Text.Json;
using WinPulse.Shared;

namespace WinPulse.Engine;

public sealed class ScoringModel
{
    public Dictionary<string, double> RiskWeight { get; init; } = new(StringComparer.OrdinalIgnoreCase);
    public Dictionary<string, Dictionary<string, double>> TierBoost { get; init; } = new(StringComparer.OrdinalIgnoreCase);
    public double RamFitBelowMin { get; init; } = 0.25;
    public double RamFitAboveMax { get; init; } = 0.4;
}

public static class CatalogLoader
{
    public static string ResolveCatalogDir()
    {
        var candidates = new[]
        {
            Path.Combine(AppContext.BaseDirectory, "catalog"),
            Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "..", "..", "..", "..", "catalog")),
            Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "..", "..", "..", "catalog"))
        };
        foreach (var dir in candidates)
        {
            if (File.Exists(Path.Combine(dir, "safe-tweaks.json"))) return dir;
        }
        throw new DirectoryNotFoundException("safe-tweaks.json catalog was not found next to the engine.");
    }

    public static IReadOnlyList<TweakDefinition> LoadTweaks(string? dir = null)
    {
        dir ??= ResolveCatalogDir();
        using var doc = JsonDocument.Parse(File.ReadAllText(Path.Combine(dir, "safe-tweaks.json")));
        var list = new List<TweakDefinition>();
        foreach (var el in doc.RootElement.EnumerateArray())
        {
            list.Add(new TweakDefinition(
                el.GetProperty("id").GetString() ?? "",
                el.GetProperty("risk").GetString() ?? "Safe",
                el.GetProperty("category").GetString() ?? "ram",
                el.GetProperty("kind").GetString() ?? "RegistryDword",
                el.GetProperty("title").GetString() ?? "",
                el.GetProperty("gain").GetInt32(),
                el.TryGetProperty("minRamGb", out var min) ? min.GetDouble() : 0,
                el.TryGetProperty("maxRamGb", out var max) ? max.GetDouble() : 0,
                el.TryGetProperty("service", out var svc) && svc.ValueKind == JsonValueKind.String ? svc.GetString() : null,
                el.TryGetProperty("valueOn", out var von) ? von.GetInt32() : 0,
                el.TryGetProperty("valueOff", out var voff) ? voff.GetInt32() : 0,
                el.TryGetProperty("guard", out var guard) && guard.ValueKind == JsonValueKind.String ? guard.GetString() ?? "" : "",
                ReadOps(el)));
        }
        return list;
    }

    public static ScoringModel LoadScoring(string? dir = null)
    {
        dir ??= ResolveCatalogDir();
        using var doc = JsonDocument.Parse(File.ReadAllText(Path.Combine(dir, "scoring.json")));
        var root = doc.RootElement;
        var risk = new Dictionary<string, double>(StringComparer.OrdinalIgnoreCase);
        foreach (var p in root.GetProperty("riskWeight").EnumerateObject())
            risk[p.Name] = p.Value.GetDouble();
        var tiers = new Dictionary<string, Dictionary<string, double>>(StringComparer.OrdinalIgnoreCase);
        foreach (var tier in root.GetProperty("tierBoost").EnumerateObject())
        {
            var map = new Dictionary<string, double>(StringComparer.OrdinalIgnoreCase);
            foreach (var cat in tier.Value.EnumerateObject())
                map[cat.Name] = cat.Value.GetDouble();
            tiers[tier.Name] = map;
        }
        return new ScoringModel
        {
            RiskWeight = risk,
            TierBoost = tiers,
            RamFitBelowMin = root.GetProperty("ramFitBelowMin").GetDouble(),
            RamFitAboveMax = root.GetProperty("ramFitAboveMax").GetDouble()
        };
    }

    private static IReadOnlyList<TweakOp> ReadOps(JsonElement el)
    {
        var ops = new List<TweakOp>();
        if (el.TryGetProperty("operations", out var arr) && arr.ValueKind == JsonValueKind.Array)
        {
            foreach (var op in arr.EnumerateArray())
            {
                ops.Add(new TweakOp(
                    op.GetProperty("hive").GetString() ?? "HKLM",
                    op.GetProperty("path").GetString() ?? "",
                    op.GetProperty("name").GetString() ?? "",
                    op.GetProperty("valueOn").GetInt32(),
                    op.GetProperty("valueOff").GetInt32()));
            }
        }
        return ops;
    }
}
