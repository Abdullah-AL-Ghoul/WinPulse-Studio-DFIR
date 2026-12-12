using System.Diagnostics;
using System.Diagnostics.Eventing.Reader;
using WinPulse.Shared;

namespace WinPulse.Engine;

public static class MeasurementEngine
{
    public static MeasurementSnapshot Capture()
    {
        int bootMs = 0;
        try
        {
            var q = new EventLogQuery("Microsoft-Windows-Diagnostics-Performance/Operational", PathType.LogName, "*[System[(EventID=100)]]")
            {
                ReverseDirection = true
            };
            using var reader = new EventLogReader(q);
            var ev = reader.ReadEvent();
            if (ev != null && ev.Properties.Count > 6 && int.TryParse(ev.Properties[6].Value?.ToString(), out int ms))
                bootMs = ms;
        }
        catch { }

        double cpu = SampleCpuPercent();
        var procs = Process.GetProcesses();
        long ws = 0;
        int count = 0;
        foreach (var p in procs)
        {
            try { ws += p.WorkingSet64; count++; }
            catch { }
            finally { p.Dispose(); }
        }
        return new MeasurementSnapshot(DateTime.UtcNow.ToString("o"), cpu, ws / (1024 * 1024), 0, count, bootMs);
    }

    public static MeasurementDelta Compare(MeasurementSnapshot before, MeasurementSnapshot after) =>
        new(
            after.WorkingSetMb - before.WorkingSetMb,
            after.ProcessCount - before.ProcessCount,
            after.LastBootDurationMs - before.LastBootDurationMs,
            Math.Round(after.CpuPercent - before.CpuPercent, 2));

    private static double SampleCpuPercent()
    {
        try
        {
            using var proc = Process.GetCurrentProcess();
            var t1 = proc.TotalProcessorTime;
            var w1 = DateTime.UtcNow;
            Thread.Sleep(120);
            var t2 = proc.TotalProcessorTime;
            var elapsed = (DateTime.UtcNow - w1).TotalMilliseconds;
            if (elapsed <= 0) return 0;
            var used = (t2 - t1).TotalMilliseconds;
            var cores = Math.Max(1, Environment.ProcessorCount);
            return Math.Round(Math.Min(100, used / (elapsed * cores) * 100.0), 2);
        }
        catch
        {
            return 0;
        }
    }
}
