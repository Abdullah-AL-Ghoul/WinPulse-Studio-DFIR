using WinPulse.Shared;

namespace WinPulse.Engine;

public sealed record HardwareProbe(string CpuName, int LogicalCores, double TotalRamGb, bool IsSsd, bool IsLaptop);

public static class HardwareProfileEngine
{
    public static string ClassifyTier(double ramGb, int cores, bool isLaptop)
    {
        if (ramGb <= 8 || cores <= 4) return "Low-End";
        if (!isLaptop && (cores >= 12 || ramGb >= 32)) return "Gaming / Workstation";
        return "Balanced";
    }

    public static HardwareProfile FromProbe(HardwareProbe probe)
    {
        var tier = ClassifyTier(probe.TotalRamGb, probe.LogicalCores, probe.IsLaptop);
        return new HardwareProfile(probe.CpuName, probe.LogicalCores, probe.TotalRamGb, probe.IsSsd, probe.IsLaptop, tier);
    }

    public static HardwareProfile Detect()
    {
        int cores = Environment.ProcessorCount;
        double ramGb = Math.Round(GC.GetGCMemoryInfo().TotalAvailableMemoryBytes / (1024.0 * 1024.0 * 1024.0), 1);
        bool ssd = false;
        try
        {
            var root = DriveInfo.GetDrives().FirstOrDefault(d => d.IsReady && d.DriveType == DriveType.Fixed);
            ssd = root != null;
        }
        catch { }
        var cpu = Environment.GetEnvironmentVariable("PROCESSOR_IDENTIFIER") ?? "x64 CPU";
        bool laptop = false;
        var chassis = Environment.GetEnvironmentVariable("WINPULSE_CHASSIS");
        if (string.Equals(chassis, "laptop", StringComparison.OrdinalIgnoreCase)) laptop = true;
        return FromProbe(new HardwareProbe(cpu, cores, ramGb, ssd, laptop));
    }
}
