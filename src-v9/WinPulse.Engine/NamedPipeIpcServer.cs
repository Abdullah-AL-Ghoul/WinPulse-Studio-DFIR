using System.IO.Pipes;
using System.Security.AccessControl;
using System.Security.Principal;
using System.Text;
using System.Text.Json;
using WinPulse.Shared;

namespace WinPulse.Engine;

public static class NamedPipeIpcServer
{
    public const string PipeName = "WinPulseStudio_v9_IPC";

    public static void RunLoop()
    {
        var ps = new PipeSecurity();
        var user = WindowsIdentity.GetCurrent().User;
        if (user != null)
            ps.AddAccessRule(new PipeAccessRule(user, PipeAccessRights.FullControl, AccessControlType.Allow));

        while (true)
        {
            using var server = NamedPipeServerStreamAcl.Create(
                PipeName, PipeDirection.InOut, 4, PipeTransmissionMode.Message, PipeOptions.None, 65536, 65536, ps);
            server.WaitForConnection();
            try
            {
                using var reader = new StreamReader(server, Encoding.UTF8, leaveOpen: true);
                using var writer = new StreamWriter(server, Encoding.UTF8, leaveOpen: true) { AutoFlush = true };
                var line = reader.ReadLine();
                if (string.IsNullOrWhiteSpace(line)) continue;
                var req = JsonSerializer.Deserialize<PipeRequest>(line, VaultEngine.SerializerOptions);
                var resp = req == null
                    ? new PipeResponse(false, "Bad request", "{}")
                    : EngineHost.Dispatch(req);
                writer.WriteLine(JsonSerializer.Serialize(resp, VaultEngine.SerializerOptions));
            }
            catch { }
        }
    }
}
