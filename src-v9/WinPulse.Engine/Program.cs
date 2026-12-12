using WinPulse.Engine;

if (args.Length > 0 && args[0] == "--self-test")
{
    var hw = HardwareProfileEngine.Detect();
    Console.WriteLine($"WinPulse.Engine v9.0 OK | CPU Cores={hw.LogicalCores} | RAM={hw.TotalRamGb}GB | Tier={hw.RecommendedTier}");
    return;
}

NamedPipeIpcServer.RunLoop();
