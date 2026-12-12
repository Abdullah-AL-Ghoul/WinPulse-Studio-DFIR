using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.AccessControl;
using System.Security.Cryptography;
using System.Security.Principal;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Win32;

namespace WinPulseStudio
{
    internal static class Program
    {
        private const string SingleInstanceMutexName = "Local\\WinPulseStudio_Sovereign_SingleInstance";

        [DllImport("user32.dll", SetLastError = true)]
        private static extern bool DestroyIcon(IntPtr hIcon);

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct STARTUPINFO
        {
            public uint cb;
            public string lpReserved;
            public string lpDesktop;
            public string lpTitle;
            public uint dwX;
            public uint dwY;
            public uint dwXSize;
            public uint dwYSize;
            public uint dwXCountChars;
            public uint dwYCountChars;
            public uint dwFillAttribute;
            public uint dwFlags;
            public ushort wShowWindow;
            public ushort cbReserved2;
            public IntPtr lpReserved2;
            public IntPtr hStdInput;
            public IntPtr hStdOutput;
            public IntPtr hStdError;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct PROCESS_INFORMATION
        {
            public IntPtr hProcess;
            public IntPtr hThread;
            public uint dwProcessId;
            public uint dwThreadId;
        }

        [DllImport("user32.dll")]
        private static extern IntPtr GetShellWindow();

        [DllImport("user32.dll", SetLastError = true)]
        private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern IntPtr OpenProcess(uint dwDesiredAccess, bool bInheritHandle, uint dwProcessId);

        [DllImport("advapi32.dll", SetLastError = true)]
        private static extern bool OpenProcessToken(IntPtr processHandle, uint desiredAccess, out IntPtr tokenHandle);

        [DllImport("advapi32.dll", SetLastError = true)]
        private static extern bool DuplicateTokenEx(IntPtr existingToken, uint desiredAccess, IntPtr tokenAttributes, int impersonationLevel, int tokenType, out IntPtr newToken);

        [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        private static extern bool CreateProcessWithTokenW(IntPtr token, uint logonFlags, string applicationName, string commandLine, uint creationFlags, IntPtr environment, string currentDirectory, ref STARTUPINFO startupInfo, out PROCESS_INFORMATION processInformation);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool CloseHandle(IntPtr hObject);

        [STAThread]
        private static int Main(string[] args)
        {
            ServicePointManager.Expect100Continue = false;
            bool dryRun = HasArg(args, "-DryRun");
            bool noBrowser = HasArg(args, "-NoBrowser");
            bool noElevate = HasArg(args, "-NoElevate");
            bool verifyLaunch = HasArg(args, "-VerifyLaunch");

            if (!dryRun && !noElevate && !verifyLaunch && !IsAdministrator())
            {
                try
                {
                    var psi = new ProcessStartInfo();
                    psi.FileName = Assembly.GetExecutingAssembly().Location;
                    psi.Arguments = BuildQuotedArgs(args);
                    psi.UseShellExecute = true;
                    psi.Verb = "runas";
                    Process.Start(psi);
                    return 0;
                }
                catch
                {
                    // User cancelled UAC; proceed cleanly in non-admin read-only mode
                }
            }

            // Single-instance Mutex (skipped only in -VerifyLaunch self-tests)
            Mutex mutex = null;
            bool createdNew = true;
            if (!verifyLaunch)
            {
                mutex = new Mutex(true, SingleInstanceMutexName, out createdNew);
                if (!createdNew)
                {
                    string existingUrl = TryReadActiveInstanceUrl();
                    if (!string.IsNullOrEmpty(existingUrl))
                    {
                        LaunchAppWindowDeElevated(existingUrl);
                        return 0;
                    }
                    // Stale mutex owner exited; wait briefly and take over
                    try { if (!mutex.WaitOne(1500)) return 0; } catch { }
                }
            }

            string workRoot;
            string vaultDir;
            try
            {
                workRoot = ResolveOrExtractRoot(out vaultDir);
            }
            catch (Exception ex)
            {
                if (!verifyLaunch)
                    MessageBox.Show("Failed to unpack WinPulse Studio payload:\n" + ex.Message, "WinPulse Studio", MessageBoxButtons.OK, MessageBoxIcon.Error);
                if (mutex != null) { try { mutex.ReleaseMutex(); mutex.Dispose(); } catch { } }
                return 2;
            }

            string version = BuildMeta.AppVersion;
            if (verifyLaunch)
            {
                vaultDir = Path.Combine(Path.GetTempPath(), "wp_verify_vault_" + Guid.NewGuid().ToString("N").Substring(0, 8));
            }

            WinPulseCoreHost host = null;
            try
            {
                host = new WinPulseCoreHost(workRoot, vaultDir, 0, dryRun || verifyLaunch, version);
                host.Start();

                if (verifyLaunch)
                {
                    bool ok = false;
                    try
                    {
                        using (var wc = new WebClient())
                        {
                            string h = wc.DownloadString(host.Url.TrimEnd('/') + "/api/health");
                            ok = h.Contains("\"Version\":\"" + version + "\"") && h.Contains("\"OK\":true");
                        }
                    }
                    catch { ok = false; }
                    finally
                    {
                        host.Stop();
                        host.Dispose();
                        try { if (Directory.Exists(vaultDir)) Directory.Delete(vaultDir, true); } catch { }
                    }
                    return ok ? 0 : 4;
                }

                WriteActiveInstanceFile(host.Url);
                if (!noBrowser) LaunchAppWindowDeElevated(host.CreateLaunchUrl());

                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                Application.Run(new TrayHost(host));
                return 0;
            }
            catch (Exception ex)
            {
                if (!verifyLaunch)
                    MessageBox.Show("WinPulse Studio core engine failed to start:\n" + ex.Message, "WinPulse Studio", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return 3;
            }
            finally
            {
                DeleteActiveInstanceFile();
                if (host != null) { try { host.Stop(); host.Dispose(); } catch { } }
                if (mutex != null) { try { mutex.ReleaseMutex(); mutex.Dispose(); } catch { } }
            }
        }

        private static bool HasArg(string[] args, string flag)
        {
            foreach (string a in args)
                if (string.Equals(a, flag, StringComparison.OrdinalIgnoreCase)) return true;
            return false;
        }

        private static string BuildQuotedArgs(string[] args)
        {
            if (args == null || args.Length == 0) return "";
            var sb = new StringBuilder();
            for (int i = 0; i < args.Length; i++)
            {
                if (i > 0) sb.Append(' ');
                sb.Append('"').Append(args[i].Replace("\"", "\\\"")).Append('"');
            }
            return sb.ToString();
        }

        private static bool IsAdministrator()
        {
            try
            {
                using (var id = WindowsIdentity.GetCurrent())
                    return new WindowsPrincipal(id).IsInRole(WindowsBuiltInRole.Administrator);
            }
            catch { return false; }
        }

        private static string GetAppDataBase()
        {
            return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "WinPulseStudio");
        }

        private static string GetPayloadBase()
        {
            if (IsAdministrator())
                return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), "WinPulseStudio");
            return GetAppDataBase();
        }

        private static string GetInstanceFilePath()
        {
            return Path.Combine(GetAppDataBase(), "active_instance.json");
        }

        private static void WriteActiveInstanceFile(string url)
        {
            try
            {
                Directory.CreateDirectory(GetAppDataBase());
                string json = string.Format("{{\"Pid\":{0},\"Url\":\"{1}\"}}", Process.GetCurrentProcess().Id, url);
                File.WriteAllText(GetInstanceFilePath(), json, new UTF8Encoding(false));
            }
            catch { }
        }

        private static void DeleteActiveInstanceFile()
        {
            try
            {
                string p = GetInstanceFilePath();
                if (File.Exists(p)) File.Delete(p);
            }
            catch { }
        }

        private static string TryReadActiveInstanceUrl()
        {
            try
            {
                string p = GetInstanceFilePath();
                if (!File.Exists(p)) return null;
                string raw = File.ReadAllText(p, Encoding.UTF8);
                var mPid = Regex.Match(raw, "\"Pid\"\\s*:\\s*(\\d+)");
                var mUrl = Regex.Match(raw, "\"Url\"\\s*:\\s*\"([^\"]+)\"");
                if (!mPid.Success || !mUrl.Success) return null;
                int pid = int.Parse(mPid.Groups[1].Value);
                using (var proc = Process.GetProcessById(pid))
                {
                    if (!proc.HasExited) return mUrl.Groups[1].Value;
                }
            }
            catch { }
            return null;
        }

        private static string ResolveOrExtractRoot(out string vaultDir)
        {
            string exeDir = AppDomain.CurrentDomain.BaseDirectory;
            // Source-tree mode is a non-elevated developer convenience only. When elevated,
            // always use the verified embedded payload so a writable folder next to the EXE
            // cannot inject scripts into the admin process.
            if (!IsAdministrator() &&
                File.Exists(Path.Combine(Path.Combine(exeDir, "core"), "WinPulseWorker.ps1")) &&
                File.Exists(Path.Combine(Path.Combine(exeDir, "ui"), "index.html")))
            {
                vaultDir = Path.Combine(exeDir, "Vault");
                return exeDir;
            }

            string appBase = GetPayloadBase();
            vaultDir = Path.Combine(GetAppDataBase(), "Vault");
            Directory.CreateDirectory(vaultDir);
            Directory.CreateDirectory(appBase);
            SecureDirectory(appBase);

            string folderName = "app_" + BuildMeta.AppVersion.Replace('.', '_') + "_" + BuildMeta.PayloadHash8;
            string target = Path.Combine(appBase, folderName);
            string sentinel = Path.Combine(target, ".extracted_ok");
            bool needExtract = !File.Exists(sentinel) ||
                               !File.Exists(Path.Combine(Path.Combine(target, "core"), "WinPulseWorker.ps1")) ||
                               !VerifyPayload(target);

            if (needExtract) ExtractPayload(target);

            if (!VerifyPayload(target))
                throw new InvalidDataException("Extracted WinPulse payload failed SHA-256 manifest verification.");

            SecureDirectory(target);
            CleanupOldPayloadDirs(appBase, target);
            string localBase = GetAppDataBase();
            if (!string.Equals(Path.GetFullPath(localBase).TrimEnd('\\'), Path.GetFullPath(appBase).TrimEnd('\\'), StringComparison.OrdinalIgnoreCase))
                CleanupOldPayloadDirs(localBase, target);

            return target;
        }

        private static void ExtractPayload(string target)
        {
            string tmpDir = target + "_tmp_" + Guid.NewGuid().ToString("N").Substring(0, 6);
            string tmpZip = Path.Combine(Path.GetTempPath(), "wp_payload_" + Guid.NewGuid().ToString("N").Substring(0, 8) + ".zip");
            try
            {
                using (Stream res = Assembly.GetExecutingAssembly().GetManifestResourceStream("WinPulsePayload.zip"))
                {
                    if (res == null) throw new InvalidOperationException("Embedded WinPulsePayload.zip resource missing.");
                    using (var fs = File.Create(tmpZip)) res.CopyTo(fs);
                }

                if (!string.Equals(HashFile(tmpZip), BuildMeta.PayloadSha256, StringComparison.OrdinalIgnoreCase))
                    throw new InvalidDataException("Embedded payload failed SHA-256 verification.");

                Directory.CreateDirectory(tmpDir);
                SecureDirectory(tmpDir);
                ZipFile.ExtractToDirectory(tmpZip, tmpDir);

                if (!VerifyPayload(tmpDir))
                    throw new InvalidDataException("Payload file manifest verification failed.");

                File.WriteAllText(Path.Combine(tmpDir, ".extracted_ok"), BuildMeta.PayloadHash8, new UTF8Encoding(false));
                if (Directory.Exists(target)) Directory.Delete(target, true);
                Directory.Move(tmpDir, target);
            }
            finally
            {
                try { if (File.Exists(tmpZip)) File.Delete(tmpZip); } catch { }
                try { if (Directory.Exists(tmpDir)) Directory.Delete(tmpDir, true); } catch { }
            }
        }

        private static bool VerifyPayload(string dir)
        {
            try
            {
                if (!Directory.Exists(dir) || string.IsNullOrEmpty(BuildMeta.PayloadManifestB64)) return false;
                string manifest = new UTF8Encoding(false).GetString(Convert.FromBase64String(BuildMeta.PayloadManifestB64));
                string root = Path.GetFullPath(dir).TrimEnd('\\') + "\\";
                var expected = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

                foreach (string rawLine in manifest.Split('\n'))
                {
                    string line = rawLine.Trim();
                    if (line.Length == 0) continue;
                    // Manifest line format is "sha256<space><space>relative/path" (sha256sum style).
                    int split = line.IndexOf(' ');
                    if (split != 64) return false;
                    string expectedHash = line.Substring(0, 64);
                    string rel = line.Substring(64).Trim().Replace('\\', '/');
                    if (expectedHash.Length != 64 || rel.Length == 0) return false;
                    if (rel.Contains("..") || rel.StartsWith("/") || rel.Contains(":")) return false;

                    string full = Path.GetFullPath(Path.Combine(dir, rel.Replace('/', '\\')));
                    if (!full.StartsWith(root, StringComparison.OrdinalIgnoreCase)) return false;
                    if (!File.Exists(full)) return false;
                    if (!string.Equals(HashFile(full), expectedHash, StringComparison.OrdinalIgnoreCase)) return false;
                    expected.Add(rel);
                }

                if (expected.Count == 0) return false;
                foreach (string file in Directory.GetFiles(dir, "*", SearchOption.AllDirectories))
                {
                    string rel = Path.GetFullPath(file).Substring(root.Length).Replace('\\', '/');
                    if (string.Equals(rel, ".extracted_ok", StringComparison.OrdinalIgnoreCase)) continue;
                    if (!expected.Contains(rel)) return false;
                }
                return true;
            }
            catch { return false; }
        }

        private static string HashFile(string path)
        {
            using (var sha = SHA256.Create())
            using (var fs = File.OpenRead(path))
            {
                byte[] hash = sha.ComputeHash(fs);
                var sb = new StringBuilder(hash.Length * 2);
                for (int i = 0; i < hash.Length; i++) sb.Append(hash[i].ToString("x2"));
                return sb.ToString();
            }
        }

        private static void SecureDirectory(string dir)
        {
            if (!IsAdministrator()) return;
            try
            {
                var admins = new SecurityIdentifier(WellKnownSidType.BuiltinAdministratorsSid, null);
                var system = new SecurityIdentifier(WellKnownSidType.LocalSystemSid, null);
                var users = new SecurityIdentifier(WellKnownSidType.BuiltinUsersSid, null);
                var security = Directory.GetAccessControl(dir);
                security.SetAccessRuleProtection(true, false);
                const InheritanceFlags inherit = InheritanceFlags.ContainerInherit | InheritanceFlags.ObjectInherit;
                security.AddAccessRule(new FileSystemAccessRule(admins, FileSystemRights.FullControl, inherit, PropagationFlags.None, AccessControlType.Allow));
                security.AddAccessRule(new FileSystemAccessRule(system, FileSystemRights.FullControl, inherit, PropagationFlags.None, AccessControlType.Allow));
                security.AddAccessRule(new FileSystemAccessRule(users, FileSystemRights.ReadAndExecute, inherit, PropagationFlags.None, AccessControlType.Allow));
                Directory.SetAccessControl(dir, security);
            }
            catch { }
        }

        private static void CleanupOldPayloadDirs(string baseDir, string current)
        {
            try
            {
                string currentFull = Path.GetFullPath(current).TrimEnd('\\');
                foreach (string dir in Directory.GetDirectories(baseDir, "app_*"))
                {
                    if (string.Equals(Path.GetFullPath(dir).TrimEnd('\\'), currentFull, StringComparison.OrdinalIgnoreCase)) continue;
                    try { Directory.Delete(dir, true); } catch { }
                }
            }
            catch { }
        }

        internal static void LaunchAppWindowDeElevated(string url)
        {
            string browserExe = FindBrowserExe();
            string args = browserExe != null ? ("--app=" + url + " --window-size=1440,920") : "";

            if (!IsAdministrator())
            {
                try
                {
                    if (browserExe != null)
                        Process.Start(new ProcessStartInfo(browserExe, args) { UseShellExecute = false });
                    else
                        Process.Start(new ProcessStartInfo(url) { UseShellExecute = true });
                    return;
                }
                catch { }
                try { Process.Start(new ProcessStartInfo(url) { UseShellExecute = true }); } catch { }
                return;
            }

            // Launch through the medium-integrity shell token. Never start the browser
            // directly from this elevated process: that would inherit the admin token.
            if (browserExe != null && TryLaunchWithShellToken(browserExe, args)) return;

            string explorerExe = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "explorer.exe");
            if (TryLaunchWithShellToken(explorerExe, "\"" + url + "\"")) return;

            MessageBox.Show(
                "Could not open the browser at medium integrity.\n\nOpen this URL manually from a normal (non-admin) window:\n" + url,
                "WinPulse Studio",
                MessageBoxButtons.OK,
                MessageBoxIcon.Warning);
        }

        private static bool TryLaunchWithShellToken(string exe, string args)
        {
            IntPtr shellWnd = IntPtr.Zero;
            IntPtr process = IntPtr.Zero;
            IntPtr token = IntPtr.Zero;
            IntPtr primary = IntPtr.Zero;
            try
            {
                shellWnd = GetShellWindow();
                if (shellWnd == IntPtr.Zero) return false;

                uint pid;
                GetWindowThreadProcessId(shellWnd, out pid);
                if (pid == 0) return false;

                process = OpenProcess(0x0400, false, pid); // PROCESS_QUERY_INFORMATION
                if (process == IntPtr.Zero) return false;

                if (!OpenProcessToken(process, 0x0002 | 0x0008, out token)) return false; // DUPLICATE | QUERY
                if (!DuplicateTokenEx(token, 0xF01FF, IntPtr.Zero, 2, 1, out primary)) return false; // Impersonation, Primary

                var si = new STARTUPINFO();
                si.cb = (uint)Marshal.SizeOf(typeof(STARTUPINFO));
                si.lpDesktop = "winsta0\\default";
                var pi = new PROCESS_INFORMATION();

                string cmd = "\"" + exe + "\" " + args;
                string cwd = Path.GetDirectoryName(exe);
                if (!CreateProcessWithTokenW(primary, 0, null, cmd, 0x00000400, IntPtr.Zero, cwd, ref si, out pi))
                    return false;

                if (pi.hThread != IntPtr.Zero) CloseHandle(pi.hThread);
                if (pi.hProcess != IntPtr.Zero) CloseHandle(pi.hProcess);
                return true;
            }
            catch { return false; }
            finally
            {
                if (primary != IntPtr.Zero) CloseHandle(primary);
                if (token != IntPtr.Zero) CloseHandle(token);
                if (process != IntPtr.Zero) CloseHandle(process);
            }
        }

        private static string FindBrowserExe()
        {
            string[] browsers = new string[]
            {
                Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86), @"Microsoft\Edge\Application\msedge.exe"),
                Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"Microsoft\Edge\Application\msedge.exe"),
                Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"Google\Chrome\Application\chrome.exe"),
                Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86), @"Google\Chrome\Application\chrome.exe")
            };
            foreach (string b in browsers)
                if (!string.IsNullOrEmpty(b) && File.Exists(b)) return b;
            return null;
        }

        internal static void SafeDestroyIcon(IntPtr hIcon)
        {
            if (hIcon != IntPtr.Zero) { try { DestroyIcon(hIcon); } catch { } }
        }
    }

    internal sealed class TrayHost : ApplicationContext
    {
        private readonly WinPulseCoreHost _host;
        private readonly NotifyIcon _tray;
        private readonly System.Windows.Forms.Timer _watchTimer;
        private IntPtr _hIcon = IntPtr.Zero;

        public TrayHost(WinPulseCoreHost host)
        {
            _host = host;

            var menu = new ContextMenuStrip();
            menu.Items.Add("Open WinPulse Studio v" + _host.Version, null, delegate { Program.LaunchAppWindowDeElevated(_host.CreateLaunchUrl()); });
            menu.Items.Add("Purge Standby RAM (ISLC)", null, delegate { RunAsyncTrayAction("/api/ram/standby-purge", "Standby Memory Purge"); });
            menu.Items.Add("Run Live Self-Test", null, delegate { RunAsyncSelfTest(); });
            menu.Items.Add(new ToolStripSeparator());
            menu.Items.Add("Stop Server & Exit", null, delegate { ShutdownAndExit(); });

            Icon icon = BuildPulseIcon(out _hIcon);
            _tray = new NotifyIcon();
            _tray.Icon = icon;
            _tray.Text = "WinPulse Studio v" + _host.Version + " — Active";
            _tray.ContextMenuStrip = menu;
            _tray.Visible = true;
            _tray.DoubleClick += delegate { Program.LaunchAppWindowDeElevated(_host.CreateLaunchUrl()); };
            _tray.ShowBalloonTip(2500, "WinPulse Studio v" + _host.Version, "Native C# Core Engine active in System Tray.", ToolTipIcon.Info);

            // Watch host.IsRunning so UI Shutdown button cleanly exits TrayHost too!
            _watchTimer = new System.Windows.Forms.Timer();
            _watchTimer.Interval = 500;
            _watchTimer.Tick += delegate
            {
                if (!_host.IsRunning) ShutdownAndExit();
            };
            _watchTimer.Start();

            SystemEvents.SessionEnding += OnSessionEnding;
        }

        private void OnSessionEnding(object sender, SessionEndingEventArgs e)
        {
            ShutdownAndExit();
        }

        private void RunAsyncTrayAction(string route, string title)
        {
            Task.Run(new Action(delegate
            {
                try
                {
                    var rep = _host.ExecuteInternalPost(route, "{}");
                    _tray.ShowBalloonTip(2200, title, rep.OK ? (string.IsNullOrEmpty(rep.Message) ? "Completed successfully!" : rep.Message) : rep.Message, rep.OK ? ToolTipIcon.Info : ToolTipIcon.Warning);
                }
                catch (Exception ex)
                {
                    _tray.ShowBalloonTip(2500, title, ex.Message, ToolTipIcon.Error);
                }
            }));
        }

        private void RunAsyncSelfTest()
        {
            Task.Run(new Action(delegate
            {
                try
                {
                    var rep = _host.ExecuteInternalGet("/api/selftest");
                    bool ok = rep.BodyJson != null && rep.BodyJson.Contains("\"OK\":true");
                    _tray.ShowBalloonTip(2500, "WinPulse Self-Test", ok ? "All system probes PASSED!" : "Check Advisor & Proof hub for details.", ok ? ToolTipIcon.Info : ToolTipIcon.Warning);
                }
                catch (Exception ex)
                {
                    _tray.ShowBalloonTip(2500, "WinPulse Self-Test", ex.Message, ToolTipIcon.Error);
                }
            }));
        }

        private void ShutdownAndExit()
        {
            try { SystemEvents.SessionEnding -= OnSessionEnding; } catch { }
            try { _watchTimer.Stop(); _watchTimer.Dispose(); } catch { }
            try { _host.Stop(); } catch { }
            try { _tray.Visible = false; _tray.Dispose(); } catch { }
            Program.SafeDestroyIcon(_hIcon);
            _hIcon = IntPtr.Zero;
            ExitThread();
        }

        private static Icon BuildPulseIcon(out IntPtr hIcon)
        {
            using (var bmp = new Bitmap(32, 32))
            using (var g = Graphics.FromImage(bmp))
            {
                g.Clear(Color.FromArgb(10, 16, 26));
                using (var pen = new Pen(Color.FromArgb(6, 182, 212), 2.5f))
                    g.DrawEllipse(pen, 2, 2, 27, 27);
                using (var brush = new SolidBrush(Color.FromArgb(34, 211, 238)))
                {
                    Point[] bolt = new Point[] { new Point(17, 5), new Point(9, 17), new Point(16, 17), new Point(14, 27), new Point(23, 14), new Point(16, 14) };
                    g.FillPolygon(brush, bolt);
                }
                hIcon = bmp.GetHicon();
                return Icon.FromHandle(hIcon);
            }
        }
    }
}
