using WinPulse.Engine;

if (args.Length > 0 && args[0] == "--self-test")
{
    return EngineSelfTest.Run();
}

NamedPipeIpcServer.RunLoop();
return 0;
