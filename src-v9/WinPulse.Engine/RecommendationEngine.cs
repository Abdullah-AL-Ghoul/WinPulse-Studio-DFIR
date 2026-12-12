using WinPulse.Shared;

namespace WinPulse.Engine;

public static class RecommendationEngine
{
    public static ScoringModel Model { get; private set; } = CatalogLoader.LoadScoring();

    public static void Reload() => Model = CatalogLoader.LoadScoring();

    public static double Score(TweakDefinition tweak, HardwareProfile profile, ScoringModel? model = null)
    {
        model ??= Model;
        double risk = model.RiskWeight.TryGetValue(tweak.Risk, out var rw) ? rw : 0.5;
        double boost = 1;
        if (model.TierBoost.TryGetValue(profile.RecommendedTier, out var map) &&
            map.TryGetValue(tweak.Category, out var b))
            boost = b;
        double ramFit = 1;
        if (tweak.MinRamGb > 0 && profile.TotalRamGb < tweak.MinRamGb) ramFit = model.RamFitBelowMin;
        else if (tweak.MaxRamGb > 0 && profile.TotalRamGb > tweak.MaxRamGb) ramFit = model.RamFitAboveMax;
        return Math.Round(tweak.Gain * (1 - risk) * boost * ramFit, 4);
    }

    public static IReadOnlyList<ScoredTweak> Rank(HardwareProfile profile, IEnumerable<string>? onlyIds = null)
    {
        var ids = onlyIds?.ToHashSet(StringComparer.OrdinalIgnoreCase);
        return TweakEngine.Catalog
            .Where(t => ids == null || ids.Contains(t.Id))
            .Select(t =>
            {
                var score = Score(t, profile);
                return new ScoredTweak(t.Id, t.Title, t.Risk, t.Category, score,
                    $"{t.Risk} · {t.Category} · score {score}");
            })
            .OrderByDescending(s => s.Score)
            .ThenBy(s => s.Id, StringComparer.Ordinal)
            .ToList();
    }
}
