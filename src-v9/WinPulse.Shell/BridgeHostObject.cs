using System;
using System.IO;
using System.IO.Pipes;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using WinPulse.Shared;

namespace WinPulse.Shell;

[ClassInterface(ClassInterfaceType.AutoDual)]
[ComVisible(true)]
public class BridgeHostObject
{
    private static readonly JsonSerializerOptions JsonOpts = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase
    };

    public string InvokeEngine(string action, string payloadJson, bool dryRun)
    {
        try
        {
            using var client = new NamedPipeClientStream(".", "WinPulseStudio_v9_IPC", PipeDirection.InOut);
            client.Connect(2500);
            using var writer = new StreamWriter(client, Encoding.UTF8, leaveOpen: true) { AutoFlush = true };
            using var reader = new StreamReader(client, Encoding.UTF8, leaveOpen: true);
            writer.WriteLine(JsonSerializer.Serialize(new PipeRequest(action, payloadJson, dryRun), JsonOpts));
            return reader.ReadLine() ?? JsonSerializer.Serialize(new PipeResponse(false, "Empty response", "{}"), JsonOpts);
        }
        catch (Exception ex)
        {
            return JsonSerializer.Serialize(new PipeResponse(false, ex.Message, "{}"), JsonOpts);
        }
    }
}
