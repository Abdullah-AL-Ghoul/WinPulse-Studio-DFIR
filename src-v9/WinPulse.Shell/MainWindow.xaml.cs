using System;
using System.Diagnostics;
using System.IO;
using System.Text.Json;
using System.Threading.Tasks;
using System.Windows;
using Microsoft.Web.WebView2.Core;

namespace WinPulse.Shell;

public partial class MainWindow : Window
{
    private Process? _serverProcess;
    private Process? _engineProcess;
    private string? _tokenFilePath;

    public MainWindow()
    {
        InitializeComponent();
        Loaded += OnLoaded;
        Closed += OnClosed;
    }

    private static string? FindStudioRoot()
    {
        string? dir = AppContext.BaseDirectory;
        for (int i = 0; i < 7 && !string.IsNullOrEmpty(dir); i++)
        {
            if (File.Exists(Path.Combine(dir, "Start-WinPulseServer.ps1")))
                return dir;
            dir = Directory.GetParent(dir)?.FullName;
        }
        return null;
    }

    private void TryStartEngine(string? studioRoot)
    {
        try
        {
            string? exe = Path.Combine(AppContext.BaseDirectory, "WinPulse.Engine.exe");
            if (!File.Exists(exe) && studioRoot != null)
            {
                string candidate = Path.Combine(studioRoot, "src-v9", "WinPulse.Engine", "bin", "Release", "net8.0-windows", "WinPulse.Engine.exe");
                if (File.Exists(candidate)) exe = candidate;
                else
                {
                    candidate = Path.Combine(studioRoot, "src-v9", "WinPulse.Engine", "bin", "Debug", "net8.0-windows", "WinPulse.Engine.exe");
                    exe = File.Exists(candidate) ? candidate : null;
                }
            }
            if (!string.IsNullOrEmpty(exe) && File.Exists(exe))
            {
                _engineProcess = Process.Start(new ProcessStartInfo
                {
                    FileName = exe,
                    UseShellExecute = false,
                    CreateNoWindow = true
                });
            }
        }
        catch { }
    }

    private async Task<string?> StartBackendServerAsync(string studioRoot)
    {
        string scriptPath = Path.Combine(studioRoot, "Start-WinPulseServer.ps1");
        _tokenFilePath = Path.Combine(Path.GetTempPath(), $"winpulse_shell_{Guid.NewGuid():N}.json");

        _serverProcess = Process.Start(new ProcessStartInfo
        {
            FileName = "powershell.exe",
            Arguments = $"-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"{scriptPath}\" -NoBrowser -TokenFile \"{_tokenFilePath}\"",
            WorkingDirectory = studioRoot,
            UseShellExecute = false,
            CreateNoWindow = true
        });

        for (int i = 0; i < 60; i++)
        {
            if (File.Exists(_tokenFilePath))
            {
                try
                {
                    string raw = File.ReadAllText(_tokenFilePath);
                    using var doc = JsonDocument.Parse(raw);
                    if (doc.RootElement.TryGetProperty("LaunchUrl", out var urlProp))
                    {
                        string? url = urlProp.GetString();
                        if (!string.IsNullOrWhiteSpace(url)) return url;
                    }
                }
                catch { }
            }
            await Task.Delay(250);
        }
        return null;
    }

    private async void OnLoaded(object sender, RoutedEventArgs e)
    {
        await WebView.EnsureCoreWebView2Async();
        WebView.CoreWebView2.AddHostObjectToScript("winpulseBridge", new BridgeHostObject());

        string? studioRoot = FindStudioRoot();
        TryStartEngine(studioRoot);

        if (studioRoot != null)
        {
            string? liveUrl = await StartBackendServerAsync(studioRoot);
            if (!string.IsNullOrWhiteSpace(liveUrl))
            {
                WebView.Source = new Uri(liveUrl);
                return;
            }
        }

        string uiDir = Path.Combine(AppContext.BaseDirectory, "ui");
        if (!Directory.Exists(uiDir) && studioRoot != null)
            uiDir = Path.Combine(studioRoot, "ui");

        if (Directory.Exists(uiDir))
        {
            WebView.CoreWebView2.SetVirtualHostNameToFolderMapping(
                "winpulse.local", uiDir, CoreWebView2HostResourceAccessKind.Allow);
            WebView.Source = new Uri("https://winpulse.local/index.html");
        }
    }

    private void OnClosed(object? sender, EventArgs e)
    {
        try { if (_serverProcess is { HasExited: false }) _serverProcess.Kill(true); } catch { }
        try { if (_engineProcess is { HasExited: false }) _engineProcess.Kill(true); } catch { }
        try { if (!string.IsNullOrEmpty(_tokenFilePath) && File.Exists(_tokenFilePath)) File.Delete(_tokenFilePath); } catch { }
    }
}
