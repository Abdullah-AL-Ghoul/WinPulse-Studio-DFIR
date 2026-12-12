namespace WinPulse.Engine;

public interface IRegistryStore
{
    bool TryGetDword(string hive, string path, string name, out int value);
    void SetDword(string hive, string path, string name, int value);
    void DeleteValue(string hive, string path, string name);
}

public interface IServiceStore
{
    bool Exists(string serviceName);
    int GetStartMode(string serviceName);
    void SetStartMode(string serviceName, int mode);
}

public sealed class MemoryRegistryStore : IRegistryStore
{
    private readonly Dictionary<string, int> _values = new(StringComparer.OrdinalIgnoreCase);
    public bool FailNextVerify { get; set; }

    private static string Key(string hive, string path, string name) => hive + "|" + path + "|" + name;

    public bool TryGetDword(string hive, string path, string name, out int value) =>
        _values.TryGetValue(Key(hive, path, name), out value);

    public void SetDword(string hive, string path, string name, int value)
    {
        if (FailNextVerify)
        {
            FailNextVerify = false;
            _values[Key(hive, path, name)] = value + 999;
            return;
        }
        _values[Key(hive, path, name)] = value;
    }

    public void DeleteValue(string hive, string path, string name) =>
        _values.Remove(Key(hive, path, name));
}

public sealed class MemoryServiceStore : IServiceStore
{
    private readonly Dictionary<string, int> _modes = new(StringComparer.OrdinalIgnoreCase);

    public MemoryServiceStore(IEnumerable<string>? names = null)
    {
        foreach (var n in names ?? new[] { "SysMain", "DiagTrack", "RpcSs", "WinDefend" })
            _modes[n] = 2;
    }

    public bool Exists(string serviceName) => _modes.ContainsKey(serviceName);
    public int GetStartMode(string serviceName) => _modes.TryGetValue(serviceName, out var m) ? m : 2;
    public void SetStartMode(string serviceName, int mode)
    {
        if (!_modes.ContainsKey(serviceName)) throw new InvalidOperationException("Service not found: " + serviceName);
        _modes[serviceName] = mode;
    }
}

public static class WindowsStores
{
    public static readonly string[] ProtectedServices =
    {
        "RpcSs", "RpcEptMapper", "DcomLaunch", "LSM", "SamSs", "PlugPlay", "Power", "EventLog",
        "WinDefend", "WdNisSvc", "mpssvc", "BFE", "nsi", "Dhcp", "Dnscache", "ProfSvc"
    };

    public static bool IsProtectedService(string name) =>
        ProtectedServices.Contains(name, StringComparer.OrdinalIgnoreCase);
}

public sealed class WindowsRegistryStore : IRegistryStore
{
    public bool TryGetDword(string hive, string path, string name, out int value)
    {
        value = 0;
        using var key = Open(hive, path, false);
        if (key == null) return false;
        var raw = key.GetValue(name);
        if (raw == null) return false;
        value = Convert.ToInt32(raw);
        return true;
    }

    public void SetDword(string hive, string path, string name, int value)
    {
        using var key = Open(hive, path, true) ?? throw new InvalidOperationException("Cannot open registry key.");
        key.SetValue(name, value, Microsoft.Win32.RegistryValueKind.DWord);
    }

    public void DeleteValue(string hive, string path, string name)
    {
        using var key = Open(hive, path, true);
        key?.DeleteValue(name, false);
    }

    private static Microsoft.Win32.RegistryKey? Open(string hive, string path, bool writable)
    {
        var root = hive.Equals("HKCU", StringComparison.OrdinalIgnoreCase)
            ? Microsoft.Win32.Registry.CurrentUser
            : Microsoft.Win32.Registry.LocalMachine;
        return writable ? root.CreateSubKey(path) : root.OpenSubKey(path, false);
    }
}

public sealed class WindowsServiceStore : IServiceStore
{
    private readonly WindowsRegistryStore _registry = new();
    private static string PathOf(string service) => @"SYSTEM\CurrentControlSet\Services\" + service;

    public bool Exists(string serviceName) =>
        Microsoft.Win32.Registry.LocalMachine.OpenSubKey(PathOf(serviceName)) != null;

    public int GetStartMode(string serviceName)
    {
        return _registry.TryGetDword("HKLM", PathOf(serviceName), "Start", out var mode) ? mode : 2;
    }

    public void SetStartMode(string serviceName, int mode)
    {
        if (!Exists(serviceName)) throw new InvalidOperationException("Service not found: " + serviceName);
        _registry.SetDword("HKLM", PathOf(serviceName), "Start", mode);
    }
}
