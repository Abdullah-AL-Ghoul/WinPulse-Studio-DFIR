using System;
using System.IO;
using System.Windows;
using Microsoft.Web.WebView2.Core;

namespace WinPulse.Shell;

public partial class MainWindow : Window
{
    public MainWindow()
    {
        InitializeComponent();
        Loaded += OnLoaded;
    }

    private async void OnLoaded(object sender, RoutedEventArgs e)
    {
        await WebView.EnsureCoreWebView2Async();
        string uiDir = Path.Combine(AppContext.BaseDirectory, "ui");
        if (Directory.Exists(uiDir))
        {
            WebView.CoreWebView2.SetVirtualHostNameToFolderMapping(
                "winpulse.local", uiDir, CoreWebView2HostResourceAccessKind.Allow);
            WebView.CoreWebView2.AddHostObjectToScript("winpulseBridge", new BridgeHostObject());
            WebView.Source = new Uri("https://winpulse.local/index.html");
        }
    }
}
