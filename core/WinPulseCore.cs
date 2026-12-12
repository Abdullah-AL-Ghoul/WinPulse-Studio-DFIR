using System;
using System.Collections;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Security.Principal;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;

namespace WinPulseStudio
{
    internal sealed class Win32JobObject : IDisposable
    {
        private IntPtr _handle;

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern IntPtr CreateJobObject(IntPtr lpJobAttributes, string lpName);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool SetInformationJobObject(IntPtr hJob, int infoType, IntPtr lpJobObjectInfo, uint cbJobObjectInfoLength);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool AssignProcessToJobObject(IntPtr hJob, IntPtr hProcess);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool CloseHandle(IntPtr hObject);

        [StructLayout(LayoutKind.Sequential)]
        private struct JOBOBJECT_BASIC_LIMIT_INFORMATION
        {
            public long PerProcessUserTimeLimit;
            public long PerJobUserTimeLimit;
            public uint LimitFlags;
            public UIntPtr MinimumWorkingSetSize;
            public UIntPtr MaximumWorkingSetSize;
            public uint ActiveProcessLimit;
            public UIntPtr Affinity;
            public uint PriorityClass;
            public uint SchedulingClass;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct IO_COUNTERS
        {
            public ulong ReadOperationCount;
            public ulong WriteOperationCount;
            public ulong OtherOperationCount;
            public ulong ReadTransferCount;
            public ulong WriteTransferCount;
            public ulong OtherTransferCount;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct JOBOBJECT_EXTENDED_LIMIT_INFORMATION
        {
            public JOBOBJECT_BASIC_LIMIT_INFORMATION BasicLimitInformation;
            public IO_COUNTERS IoInfo;
            public UIntPtr ProcessMemoryLimit;
            public UIntPtr JobMemoryLimit;
            public UIntPtr PeakProcessMemoryUsed;
            public UIntPtr PeakJobMemoryUsed;
        }

        private const int JobObjectExtendedLimitInformation = 9;
        private const uint JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE = 0x00002000;

        public Win32JobObject()
        {
            try
            {
                _handle = CreateJobObject(IntPtr.Zero, null);
                if (_handle == IntPtr.Zero) return;
                var info = new JOBOBJECT_EXTENDED_LIMIT_INFORMATION();
                info.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
                int length = Marshal.SizeOf(typeof(JOBOBJECT_EXTENDED_LIMIT_INFORMATION));
                IntPtr ptr = Marshal.AllocHGlobal(length);
                try
                {
                    Marshal.StructureToPtr(info, ptr, false);
                    SetInformationJobObject(_handle, JobObjectExtendedLimitInformation, ptr, (uint)length);
                }
                finally
                {
                    Marshal.FreeHGlobal(ptr);
                }
            }
            catch
            {
                _handle = IntPtr.Zero;
            }
        }

        public void AddProcess(Process process)
        {
            if (_handle == IntPtr.Zero || process == null) return;
            try
            {
                AssignProcessToJobObject(_handle, process.Handle);
            }
            catch { }
        }

        public void Dispose()
        {
            if (_handle != IntPtr.Zero)
            {
                try { CloseHandle(_handle); } catch { }
                _handle = IntPtr.Zero;
            }
        }
    }

    internal sealed class CacheSlot
    {
        public string Json;
        public long Seq;
        public string UpdatedAt;
        public bool Dirty;
        public string LastError;
        public DateTime NextRetryUtc;
    }

    internal sealed class CmdLogEntry
    {
        public int Seq;
        public string Time;
        public string Cmd;
        public string Status;
        public int Ms;
        public string Output;
    }

    internal sealed class AsyncJobInfo
    {
        public string Id;
        public string Name;
        public string Status; // Queued, Running, Completed, Failed
        public string StartedAt;
        public string FinishedAt;
        public int ElapsedMs;
        public string Message;
        public string ResultJson;
    }

    public sealed class WorkerReply
    {
        public bool OK;
        public int StatusCode;
        public string BodyJson;
        public string ContentType;
        public bool RebootRequired;
        public string[] DirtyKeys;
        public string Message;
    }

    internal sealed class PsWorkerClient : IDisposable
    {
        private readonly string _name;
        private readonly string _rootDir;
        private readonly string _vaultDir;
        private readonly bool _dryRun;
        private readonly Win32JobObject _job;
        private readonly Action<string, string, int, string> _logFn;
        private readonly object _callLock = new object();
        private readonly JavaScriptSerializer _json;
        private Process _proc;
        private StreamWriter _stdin;
        private StreamReader _stdout;
        private int _reqId;
        private bool _disposed;

        private const string MagicPrefix = "@@WPJSON@@";

        public PsWorkerClient(string name, string rootDir, string vaultDir, bool dryRun, Win32JobObject job, Action<string, string, int, string> logFn)
        {
            _name = name;
            _rootDir = rootDir;
            _vaultDir = vaultDir;
            _dryRun = dryRun;
            _job = job;
            _logFn = logFn;
            _json = new JavaScriptSerializer();
            _json.MaxJsonLength = 32 * 1024 * 1024;
        }

        public bool IsAlive
        {
            get
            {
                try { return _proc != null && !_proc.HasExited; }
                catch { return false; }
            }
        }

        public void EnsureStarted()
        {
            lock (_callLock)
            {
                if (_disposed) throw new ObjectDisposedException("PsWorkerClient");
                if (IsAlive) return;
                StartInternal();
            }
        }

        private void StartInternal()
        {
            StopInternal();
            string workerScript = Path.Combine(Path.Combine(_rootDir, "core"), "WinPulseWorker.ps1");
            if (!File.Exists(workerScript))
                throw new FileNotFoundException("Worker script missing: " + workerScript);

            var sb = new StringBuilder();
            sb.Append("-NoProfile -InputFormat None -ExecutionPolicy Bypass -File \"");
            sb.Append(workerScript);
            sb.Append("\" -Root \"");
            sb.Append(_rootDir);
            sb.Append("\" -VaultDir \"");
            sb.Append(_vaultDir);
            sb.Append("\"");
            if (_dryRun) sb.Append(" -DryRun");

            var psi = new ProcessStartInfo();
            psi.FileName = "powershell.exe";
            psi.Arguments = sb.ToString();
            psi.WorkingDirectory = _rootDir;
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.RedirectStandardInput = true;
            psi.RedirectStandardOutput = true;
            psi.RedirectStandardError = true;
            psi.StandardOutputEncoding = new UTF8Encoding(false);
            psi.StandardErrorEncoding = new UTF8Encoding(false);

            _proc = new Process();
            _proc.StartInfo = psi;
            _proc.Start();
            if (_job != null) _job.AddProcess(_proc);

            _stdin = new StreamWriter(_proc.StandardInput.BaseStream, new UTF8Encoding(false));
            _stdin.AutoFlush = true;
            _stdout = _proc.StandardOutput;

            // Drain stderr asynchronously so the pipe buffer never blocks
            var errProc = _proc;
            Task.Run(new Action(delegate
            {
                try
                {
                    while (!errProc.StandardError.EndOfStream)
                    {
                        string errLine = errProc.StandardError.ReadLine();
                        if (!string.IsNullOrEmpty(errLine) && _logFn != null)
                        {
                            string clipped = errLine.Length > 260 ? errLine.Substring(0, 260) : errLine;
                            _logFn("Worker-" + _name + "-Err", "WARN", 0, clipped);
                        }
                    }
                }
                catch { }
            }));

            // Wait for ready handshake line
            string line;
            var sw = Stopwatch.StartNew();
            bool ready = false;
            while (sw.ElapsedMilliseconds < 25000 && (line = _stdout.ReadLine()) != null)
            {
                if (line.StartsWith(MagicPrefix, StringComparison.Ordinal))
                {
                    if (line.IndexOf("\"ready\":true", StringComparison.OrdinalIgnoreCase) >= 0)
                    {
                        ready = true;
                        break;
                    }
                }
            }
            if (!ready)
            {
                StopInternal();
                throw new InvalidOperationException("PowerShell worker '" + _name + "' failed to initialize within 25s.");
            }
        }

        public WorkerReply Call(string method, string route, string bodyJson, string storageOverride, int timeoutMs)
        {
            lock (_callLock)
            {
                if (_disposed)
                    return new WorkerReply { OK = false, StatusCode = 503, BodyJson = "{\"OK\":false,\"Message\":\"Worker shutting down\"}" };

                if (!IsAlive) StartInternal();

                int id = Interlocked.Increment(ref _reqId);
                var payload = new Dictionary<string, object>();
                payload["id"] = id;
                payload["method"] = method;
                payload["route"] = route;
                payload["bodyJson"] = bodyJson ?? "";
                payload["storageOverride"] = storageOverride ?? "Auto";

                string reqLine = _json.Serialize(payload);
                try
                {
                    _stdin.WriteLine(reqLine);
                    _stdin.Flush();
                }
                catch (Exception ex)
                {
                    StopInternal();
                    return new WorkerReply { OK = false, StatusCode = 500, BodyJson = _json.Serialize(new { OK = false, Message = "Worker write failed: " + ex.Message }) };
                }

                string matchedLine = null;
                var readTask = Task.Run<string>(delegate
                {
                    string ln;
                    while ((ln = _stdout.ReadLine()) != null)
                    {
                        if (ln.StartsWith(MagicPrefix, StringComparison.Ordinal))
                        {
                            string raw = ln.Substring(MagicPrefix.Length);
                            if (raw.IndexOf("\"id\":" + id + ",", StringComparison.Ordinal) >= 0 ||
                                raw.IndexOf("\"id\":" + id + "}", StringComparison.Ordinal) >= 0)
                            {
                                return raw;
                            }
                        }
                    }
                    return null;
                });

                if (!readTask.Wait(timeoutMs))
                {
                    // Timeout: restart stuck worker cleanly so future requests recover
                    StopInternal();
                    return new WorkerReply
                    {
                        OK = false,
                        StatusCode = 504,
                        BodyJson = _json.Serialize(new { OK = false, Message = "Operation timed out after " + (timeoutMs / 1000) + "s (worker recycled)." })
                    };
                }

                matchedLine = readTask.Result;
                if (string.IsNullOrEmpty(matchedLine))
                {
                    StopInternal();
                    return new WorkerReply
                    {
                        OK = false,
                        StatusCode = 500,
                        BodyJson = "{\"OK\":false,\"Message\":\"Worker closed pipe unexpectedly.\"}"
                    };
                }

                try
                {
                    var obj = _json.Deserialize<Dictionary<string, object>>(matchedLine);
                    var reply = new WorkerReply();
                    reply.OK = obj.ContainsKey("ok") && Convert.ToBoolean(obj["ok"]);
                    reply.StatusCode = obj.ContainsKey("status") ? Convert.ToInt32(obj["status"]) : (reply.OK ? 200 : 500);
                    reply.BodyJson = obj.ContainsKey("body") && obj["body"] != null ? obj["body"].ToString() : "{}";
                    reply.ContentType = obj.ContainsKey("contentType") && obj["contentType"] != null ? obj["contentType"].ToString() : "application/json; charset=utf-8";
                    reply.RebootRequired = obj.ContainsKey("rebootRequired") && Convert.ToBoolean(obj["rebootRequired"]);
                    reply.Message = obj.ContainsKey("msg") && obj["msg"] != null ? obj["msg"].ToString() : "";
                    if (obj.ContainsKey("dirty") && obj["dirty"] is ArrayList)
                    {
                        var al = (ArrayList)obj["dirty"];
                        var list = new List<string>();
                        foreach (object item in al) if (item != null) list.Add(item.ToString());
                        reply.DirtyKeys = list.ToArray();
                    }
                    else
                    {
                        reply.DirtyKeys = new string[0];
                    }
                    return reply;
                }
                catch (Exception ex)
                {
                    return new WorkerReply
                    {
                        OK = false,
                        StatusCode = 500,
                        BodyJson = _json.Serialize(new { OK = false, Message = "Worker reply parse error: " + ex.Message })
                    };
                }
            }
        }

        private void StopInternal()
        {
            try { if (_stdin != null) { _stdin.WriteLine("{\"op\":\"exit\"}"); _stdin.Flush(); } } catch { }
            try { if (_proc != null && !_proc.HasExited) { if (!_proc.WaitForExit(1200)) _proc.Kill(); } } catch { }
            try { if (_stdin != null) _stdin.Dispose(); } catch { }
            try { if (_proc != null) _proc.Dispose(); } catch { }
            _stdin = null;
            _stdout = null;
            _proc = null;
        }

        public void Dispose()
        {
            if (_disposed) return;
            _disposed = true;
            StopInternal();
        }
    }

    internal sealed class NativeTelemetryEngine : IDisposable
    {
        [StructLayout(LayoutKind.Sequential)]
        private struct FILETIME
        {
            public uint LowDateTime;
            public uint HighDateTime;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
        private struct MEMORYSTATUSEX
        {
            public uint dwLength;
            public uint dwMemoryLoad;
            public ulong ullTotalPhys;
            public ulong ullAvailPhys;
            public ulong ullTotalPageFile;
            public ulong ullAvailPageFile;
            public ulong ullTotalVirtual;
            public ulong ullAvailVirtual;
            public ulong ullAvailExtendedVirtual;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct PERFORMANCE_INFORMATION
        {
            public uint cb;
            public UIntPtr CommitTotal;
            public UIntPtr CommitLimit;
            public UIntPtr CommitPeak;
            public UIntPtr PhysicalTotal;
            public UIntPtr PhysicalAvailable;
            public UIntPtr SystemCache;
            public UIntPtr KernelTotal;
            public UIntPtr KernelPaged;
            public UIntPtr KernelNonpaged;
            public UIntPtr PageSize;
            public uint HandleCount;
            public uint ProcessCount;
            public uint ThreadCount;
        }

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool GetSystemTimes(out FILETIME idle, out FILETIME kernel, out FILETIME user);

        [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
        private static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX lpBuffer);

        [DllImport("psapi.dll", SetLastError = true)]
        private static extern bool GetPerformanceInfo(out PERFORMANCE_INFORMATION pPerformanceInformation, uint cb);

        [DllImport("powrprof.dll", SetLastError = true)]
        private static extern uint PowerGetActiveScheme(IntPtr UserRootPowerKey, out IntPtr ActivePolicyGuid);

        [DllImport("powrprof.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern uint PowerReadFriendlyName(IntPtr RootPowerKey, ref Guid SchemeGuid, IntPtr SubGroupOfPowerSettingsGuid, IntPtr PowerSettingGuid, IntPtr Buffer, ref uint BufferSize);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern IntPtr LocalFree(IntPtr hMem);

        [DllImport("user32.dll")]
        private static extern IntPtr GetForegroundWindow();

        [DllImport("user32.dll")]
        private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

        private ulong _prevIdle;
        private ulong _prevKernel;
        private ulong _prevUser;
        private bool _hasCpuSample;

        private readonly Dictionary<int, double> _prevProcCpuMs = new Dictionary<int, double>();
        private DateTime _prevProcSampleUtc = DateTime.UtcNow;
        private readonly Dictionary<int, ProcessPriorityClass> _proBalanceDemoted = new Dictionary<int, ProcessPriorityClass>();
        private static readonly HashSet<string> ProtectedProcs = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
        {
            "Idle", "System", "Registry", "Memory Compression", "csrss", "smss", "lsass", "wininit", "winlogon",
            "services", "svchost", "dwm", "sihost", "explorer", "MsMpEng", "SecurityHealthService",
            "powershell", "pwsh", "WinPulseStudio", "audiodg", "vgc", "vgtray", "EasyAntiCheat", "BEService"
        };

        private PerformanceCounter _pcDiskRead;
        private PerformanceCounter _pcDiskWrite;
        private PerformanceCounter _pcStandbyNorm;
        private PerformanceCounter _pcStandbyCore;
        private PerformanceCounter _pcStandbyRes;
        private PerformanceCounter _pcFreeZero;
        private PerformanceCounter _pcDpc;
        private PerformanceCounter _pcInterrupt;
        private bool _countersInit;

        public NativeTelemetryEngine()
        {
            SampleCpuPercent();
            TryInitCounters();
        }

        private void TryInitCounters()
        {
            if (_countersInit) return;
            _countersInit = true;
            _pcDiskRead    = SafeCounter("PhysicalDisk", "Disk Read Bytes/sec", "_Total");
            _pcDiskWrite   = SafeCounter("PhysicalDisk", "Disk Write Bytes/sec", "_Total");
            _pcStandbyNorm = SafeCounter("Memory", "Standby Cache Normal Priority Bytes", null);
            _pcStandbyCore = SafeCounter("Memory", "Standby Cache Core Bytes", null);
            _pcStandbyRes  = SafeCounter("Memory", "Standby Cache Reserve Bytes", null);
            _pcFreeZero    = SafeCounter("Memory", "Free & Zero Page List Bytes", null);
            _pcDpc         = SafeCounter("Processor", "% DPC Time", "_Total");
            _pcInterrupt   = SafeCounter("Processor", "% Interrupt Time", "_Total");
        }

        private static PerformanceCounter SafeCounter(string cat, string name, string inst)
        {
            try
            {
                var pc = string.IsNullOrEmpty(inst) ? new PerformanceCounter(cat, name, true) : new PerformanceCounter(cat, name, inst, true);
                pc.NextValue();
                return pc;
            }
            catch { return null; }
        }

        private static double SafeNext(PerformanceCounter pc)
        {
            if (pc == null) return 0.0;
            try { return Math.Max(0.0, (double)pc.NextValue()); }
            catch { return 0.0; }
        }

        private static ulong ToUInt64(FILETIME ft)
        {
            return ((ulong)ft.HighDateTime << 32) | ft.LowDateTime;
        }

        private double SampleCpuPercent()
        {
            FILETIME idle, kernel, user;
            if (!GetSystemTimes(out idle, out kernel, out user)) return 0.0;
            ulong i = ToUInt64(idle), k = ToUInt64(kernel), u = ToUInt64(user);
            if (!_hasCpuSample)
            {
                _prevIdle = i; _prevKernel = k; _prevUser = u; _hasCpuSample = true;
                return 0.0;
            }
            ulong dIdle = i - _prevIdle;
            ulong dKernel = k - _prevKernel;
            ulong dUser = u - _prevUser;
            _prevIdle = i; _prevKernel = k; _prevUser = u;
            ulong total = dKernel + dUser;
            if (total == 0) return 0.0;
            double busy = (double)(total - dIdle) * 100.0 / (double)total;
            return Math.Round(Math.Max(0.0, Math.Min(100.0, busy)), 1);
        }

        private static string GetActivePowerPlanName()
        {
            IntPtr pGuid = IntPtr.Zero;
            try
            {
                if (PowerGetActiveScheme(IntPtr.Zero, out pGuid) != 0 || pGuid == IntPtr.Zero) return "Balanced";
                Guid g = (Guid)Marshal.PtrToStructure(pGuid, typeof(Guid));
                uint size = 0;
                PowerReadFriendlyName(IntPtr.Zero, ref g, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, ref size);
                if (size > 0 && size < 4096)
                {
                    IntPtr buf = Marshal.AllocHGlobal((int)size);
                    try
                    {
                        if (PowerReadFriendlyName(IntPtr.Zero, ref g, IntPtr.Zero, IntPtr.Zero, buf, ref size) == 0)
                        {
                            string s = Marshal.PtrToStringUni(buf);
                            if (!string.IsNullOrWhiteSpace(s)) return s.Trim();
                        }
                    }
                    finally { Marshal.FreeHGlobal(buf); }
                }
                return g.ToString();
            }
            catch { return "Balanced"; }
            finally
            {
                if (pGuid != IntPtr.Zero) LocalFree(pGuid);
            }
        }

        private static int GetForegroundPid()
        {
            try
            {
                IntPtr h = GetForegroundWindow();
                if (h == IntPtr.Zero) return -1;
                uint pid;
                GetWindowThreadProcessId(h, out pid);
                return (int)pid;
            }
            catch { return -1; }
        }

        public Dictionary<string, object> CaptureSnapshot(
            bool proBalanceEnabled,
            bool dryRun,
            ref int proBalanceHits,
            bool isHdd,
            Action<string, string, int, string> logFn)
        {
            double cpuPct = SampleCpuPercent();

            var mem = new MEMORYSTATUSEX();
            mem.dwLength = (uint)Marshal.SizeOf(typeof(MEMORYSTATUSEX));
            GlobalMemoryStatusEx(ref mem);
            double totalRamGb = Math.Round(mem.ullTotalPhys / 1073741824.0, 2);
            double availRamGb = Math.Round(mem.ullAvailPhys / 1073741824.0, 2);
            double usedRamGb  = Math.Round(Math.Max(0.0, totalRamGb - availRamGb), 2);
            double ramPct     = totalRamGb > 0 ? Math.Round(usedRamGb * 100.0 / totalRamGb, 1) : (double)mem.dwMemoryLoad;

            double standbyMb = Math.Round((SafeNext(_pcStandbyNorm) + SafeNext(_pcStandbyCore) + SafeNext(_pcStandbyRes)) / 1048576.0, 0);
            double freeMb    = Math.Round(SafeNext(_pcFreeZero) / 1048576.0, 0);
            if (freeMb <= 0 && availRamGb > 0) freeMb = Math.Max(0.0, Math.Round(availRamGb * 1024.0 - standbyMb, 0));
            double activeMb  = Math.Round(usedRamGb * 1024.0, 0);

            double commitUsedGb = 0, commitLimitGb = 0;
            uint procCount = 0, threadCount = 0, handleCount = 0;
            try
            {
                PERFORMANCE_INFORMATION pi;
                uint cb = (uint)Marshal.SizeOf(typeof(PERFORMANCE_INFORMATION));
                if (GetPerformanceInfo(out pi, cb))
                {
                    ulong pageSz = pi.PageSize.ToUInt64();
                    commitUsedGb  = Math.Round((pi.CommitTotal.ToUInt64() * pageSz) / 1073741824.0, 2);
                    commitLimitGb = Math.Round((pi.CommitLimit.ToUInt64() * pageSz) / 1073741824.0, 2);
                    procCount   = pi.ProcessCount;
                    threadCount = pi.ThreadCount;
                    handleCount = pi.HandleCount;
                }
            }
            catch { }

            double diskReadMbs  = Math.Round(SafeNext(_pcDiskRead) / 1048576.0, 2);
            double diskWriteMbs = Math.Round(SafeNext(_pcDiskWrite) / 1048576.0, 2);
            double dpcPct       = Math.Round(SafeNext(_pcDpc), 2);
            double intrPct      = Math.Round(SafeNext(_pcInterrupt), 2);
            string powerPlan    = GetActivePowerPlanName();

            // Drives via native DriveInfo (<0.5ms)
            var drives = new List<Dictionary<string, object>>();
            try
            {
                foreach (DriveInfo di in DriveInfo.GetDrives())
                {
                    if (di.DriveType != DriveType.Fixed || !di.IsReady) continue;
                    double tot = Math.Round(di.TotalSize / 1073741824.0, 1);
                    double fre = Math.Round(di.AvailableFreeSpace / 1073741824.0, 1);
                    double pct = tot > 0 ? Math.Round((tot - fre) * 100.0 / tot, 1) : 0;
                    var dObj = new Dictionary<string, object>();
                    dObj["Letter"]      = di.Name.TrimEnd('\\');
                    dObj["Label"]       = string.IsNullOrEmpty(di.VolumeLabel) ? "Local Disk" : di.VolumeLabel;
                    dObj["TotalGB"]     = tot;
                    dObj["FreeGB"]      = fre;
                    dObj["UsedPercent"] = pct;
                    drives.Add(dObj);
                }
            }
            catch { }

            // Instantaneous CPU delta + Top RAM processes + TRUE ProBalance (foreground-safe + auto-restore!)
            DateTime nowUtc = DateTime.UtcNow;
            double dtMs = Math.Max(250.0, (nowUtc - _prevProcSampleUtc).TotalMilliseconds);
            _prevProcSampleUtc = nowUtc;
            int cores = Math.Max(1, Environment.ProcessorCount);
            int fgPid = GetForegroundPid();
            int myPid = Process.GetCurrentProcess().Id;

            var topMem = new List<Dictionary<string, object>>();
            var curCpuMap = new Dictionary<int, double>();
            var alivePids = new HashSet<int>();
            Process[] allProcs = null;
            try
            {
                allProcs = Process.GetProcesses();
                if (procCount == 0) procCount = (uint)allProcs.Length;

                foreach (Process p in allProcs)
                {
                    try
                    {
                        int pid = p.Id;
                        alivePids.Add(pid);
                        string pname = p.ProcessName;
                        double ramMb = Math.Round(p.WorkingSet64 / 1048576.0, 1);
                        double instCpu = 0.0;
                        try
                        {
                            double totCpuMs = p.TotalProcessorTime.TotalMilliseconds;
                            curCpuMap[pid] = totCpuMs;
                            double prevMs;
                            if (_prevProcCpuMs.TryGetValue(pid, out prevMs))
                            {
                                double delta = Math.Max(0.0, totCpuMs - prevMs);
                                instCpu = Math.Round(Math.Min(100.0, (delta / (dtMs * cores)) * 100.0), 1);
                            }
                        }
                        catch { }

                        if (pid > 4 && ramMb >= 10.0)
                        {
                            var row = new Dictionary<string, object>();
                            row["PID"]    = pid;
                            row["Name"]   = pname;
                            row["RAM_MB"] = ramMb;
                            row["CPU_Pct"]= instCpu;
                            topMem.Add(row);
                        }

                        // TRUE ProBalance: restrain background hogs on instant CPU >= 18% when total CPU >= 70%
                        if (proBalanceEnabled && !dryRun && pid != fgPid && pid != myPid && pid > 4 && !ProtectedProcs.Contains(pname))
                        {
                            if (cpuPct >= 70.0 && instCpu >= 18.0 && !_proBalanceDemoted.ContainsKey(pid))
                            {
                                try
                                {
                                    if (p.PriorityClass == ProcessPriorityClass.Normal || p.PriorityClass == ProcessPriorityClass.AboveNormal)
                                    {
                                        ProcessPriorityClass orig = p.PriorityClass;
                                        p.PriorityClass = ProcessPriorityClass.BelowNormal;
                                        _proBalanceDemoted[pid] = orig;
                                        Interlocked.Increment(ref proBalanceHits);
                                        if (logFn != null)
                                            logFn("ProBalance", "OK", 1, string.Format("Restrained background hog '{0}' (PID {1}, {2}% CPU) -> BelowNormal", pname, pid, instCpu));
                                    }
                                }
                                catch { }
                            }
                            else if (_proBalanceDemoted.ContainsKey(pid) && (cpuPct < 50.0 || instCpu < 8.0))
                            {
                                try
                                {
                                    ProcessPriorityClass orig = _proBalanceDemoted[pid];
                                    p.PriorityClass = orig;
                                    _proBalanceDemoted.Remove(pid);
                                    if (logFn != null)
                                        logFn("ProBalance", "OK", 1, string.Format("Restored '{0}' (PID {1}) -> {2}", pname, pid, orig));
                                }
                                catch { _proBalanceDemoted.Remove(pid); }
                            }
                        }
                        else if ((!proBalanceEnabled || pid == fgPid) && _proBalanceDemoted.ContainsKey(pid))
                        {
                            try
                            {
                                p.PriorityClass = _proBalanceDemoted[pid];
                                _proBalanceDemoted.Remove(pid);
                            }
                            catch { _proBalanceDemoted.Remove(pid); }
                        }
                    }
                    catch { }
                    finally
                    {
                        try { p.Dispose(); } catch { }
                    }
                }
            }
            catch { }

            _prevProcCpuMs.Clear();
            foreach (var kv in curCpuMap) _prevProcCpuMs[kv.Key] = kv.Value;

            // Prune exited PIDs from ProBalance tracking
            var deadPids = new List<int>();
            foreach (int pid in _proBalanceDemoted.Keys) if (!alivePids.Contains(pid)) deadPids.Add(pid);
            foreach (int pid in deadPids) _proBalanceDemoted.Remove(pid);

            topMem.Sort(delegate(Dictionary<string, object> a, Dictionary<string, object> b)
            {
                return Convert.ToDouble(b["RAM_MB"]).CompareTo(Convert.ToDouble(a["RAM_MB"]));
            });
            if (topMem.Count > 10) topMem.RemoveRange(10, topMem.Count - 10);

            // Health Score + 4 Pillars
            int perfScore = 100;
            if (cpuPct > 85) perfScore -= 25; else if (cpuPct > 65) perfScore -= 12;
            if (ramPct > 90) perfScore -= 30; else if (ramPct > 78) perfScore -= 16; else if (ramPct > 68) perfScore -= 8;
            if (dpcPct > 5.0) perfScore -= 15;
            perfScore = Math.Max(20, perfScore);

            int storageScore = 100;
            foreach (var dr in drives)
            {
                double up = Convert.ToDouble(dr["UsedPercent"]);
                if (up > 92) storageScore -= 30; else if (up > 82) storageScore -= 14;
            }
            if (isHdd && (diskReadMbs + diskWriteMbs) > 50) storageScore -= 10;
            storageScore = Math.Max(20, storageScore);

            int healthScore = (int)Math.Round(perfScore * 0.65 + storageScore * 0.35);

            var snap = new Dictionary<string, object>();
            snap["Timestamp"]       = DateTime.Now.ToString("HH:mm:ss");
            snap["CpuPercent"]      = cpuPct;
            snap["RAMPercent"]      = ramPct;
            snap["TotalRAMGB"]      = totalRamGb;
            snap["UsedRAMGB"]       = usedRamGb;
            snap["AvailRAMGB"]      = availRamGb;
            snap["ActiveRAMMB"]     = activeMb;
            snap["StandbyRAMMB"]    = standbyMb;
            snap["FreeRAMMB"]       = freeMb;
            snap["CommitUsedGB"]    = commitUsedGb;
            snap["CommitLimitGB"]   = commitLimitGb;
            snap["DiskReadMBs"]     = diskReadMbs;
            snap["DiskWriteMBs"]    = diskWriteMbs;
            snap["DpcPercent"]      = dpcPct;
            snap["InterruptPercent"]= intrPct;
            snap["ActivePowerPlan"] = powerPlan;
            snap["ProcessCount"]    = procCount;
            snap["ThreadCount"]     = threadCount;
            snap["HandleCount"]     = handleCount;
            snap["UptimeHours"]     = Math.Round(Environment.TickCount / 3600000.0, 1);
            snap["HealthScore"]     = healthScore;
            snap["PerfScore"]       = perfScore;
            snap["StorageScore"]    = storageScore;
            snap["Drives"]          = drives;
            snap["TopProcesses"]    = topMem;
            snap["ProBalanceActive"]= _proBalanceDemoted.Count;
            return snap;
        }

        public void Dispose()
        {
            PerformanceCounter[] pcs = new PerformanceCounter[]
            {
                _pcDiskRead, _pcDiskWrite, _pcStandbyNorm, _pcStandbyCore, _pcStandbyRes, _pcFreeZero, _pcDpc, _pcInterrupt
            };
            foreach (var pc in pcs) { try { if (pc != null) pc.Dispose(); } catch { } }
        }
    }

    public sealed class WinPulseCoreHost : IDisposable
    {
        private readonly string _rootDir;
        private readonly string _vaultDir;
        private readonly bool _dryRun;
        private readonly string _version;
        private readonly string _channel;
        private readonly bool _isAdmin;
        private readonly string _sessionToken;
        private readonly JavaScriptSerializer _json;
        private readonly object _launchNonceLock = new object();
        private string _launchNonce;
        private DateTime _launchNonceExpiresUtc;
        private int _launchNonceUsed;

        private readonly Win32JobObject _job;
        private readonly NativeTelemetryEngine _telemetry;
        private readonly PsWorkerClient _fastWorker;
        private readonly PsWorkerClient _bgWorker;

        private readonly ConcurrentDictionary<string, CacheSlot> _cache = new ConcurrentDictionary<string, CacheSlot>(StringComparer.OrdinalIgnoreCase);
        private readonly ConcurrentDictionary<string, AsyncJobInfo> _jobs = new ConcurrentDictionary<string, AsyncJobInfo>(StringComparer.OrdinalIgnoreCase);
        private readonly List<CmdLogEntry> _cmdLog = new List<CmdLogEntry>();
        private readonly object _cmdLock = new object();

        private TcpListener _listener;
        private Thread _acceptThread;
        private Thread _telemetryThread;
        private Thread _scannerThread;

        private volatile bool _running;
        private int _port;
        private int _cmdSeq;
        private long _globalCacheSeq;
        private bool _isHdd;
        private string _storageOverride = "Auto";
        private bool _rebootRequired;
        private bool _autoRamGuard;
        private int _autoRamThreshold = 82;
        private int _autoRamTrims;
        private DateTime _lastGuardPurgeUtc = DateTime.MinValue;
        private bool _proBalance;
        private int _proBalanceHits;
        private Dictionary<string, object> _baseline;

        private byte[] _htmlBytes;
        private byte[] _cssBytes;
        private byte[] _jsBytes;

        private static readonly string[] CachedSliceRoutes = new string[]
        {
            "profile", "tweaks", "winget", "services", "recommendations", "security",
            "boot_analyzer", "startup", "apps", "cleanup", "monitor", "diagnostics",
            "battery", "msi", "smart", "ai", "detox", "power", "autoruns",
            "ghosts", "display", "leftovers", "winsxs", "sleepstudy", "drift"
        };

        private static readonly Dictionary<string, string> SliceToGetRoute = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
        {
            { "/api/profile",              "profile" },
            { "/api/services",             "services" },
            { "/api/tweaks",               "tweaks" },
            { "/api/startup",              "startup" },
            { "/api/apps",                 "apps" },
            { "/api/cleanup",              "cleanup" },
            { "/api/winget",               "winget" },
            { "/api/monitor",              "monitor" },
            { "/api/diagnostics",          "diagnostics" },
            { "/api/battery",              "battery" },
            { "/api/security",             "security" },
            { "/api/boot/analyzer",        "boot_analyzer" },
            { "/api/recommendations",      "recommendations" },
            { "/api/pro/msi",              "msi" },
            { "/api/sovereign/smart",      "smart" },
            { "/api/sovereign/ai",         "ai" },
            { "/api/sovereign/detox",      "detox" },
            { "/api/sovereign/power",      "power" },
            { "/api/sovereign/autoruns",   "autoruns" },
            { "/api/sovereign/ghosts",     "ghosts" },
            { "/api/sovereign/display",    "display" },
            { "/api/sovereign/leftovers",  "leftovers" },
            { "/api/sovereign/winsxs",     "winsxs" },
            { "/api/sovereign/sleepstudy", "sleepstudy" },
            { "/api/sovereign/drift",      "drift" }
        };

        public WinPulseCoreHost(string rootDir, string vaultDir, int requestedPort, bool dryRun, string version)
        {
            _rootDir = rootDir;
            _vaultDir = string.IsNullOrWhiteSpace(vaultDir) ? Path.Combine(rootDir, "Vault") : vaultDir;
            _port = requestedPort;
            _dryRun = dryRun;
            _version = string.IsNullOrWhiteSpace(version) ? "7.0.0" : version;
            _channel = "Sovereign-Edition";
            _isAdmin = CheckIsAdmin();
            _sessionToken = GenerateTokenHex(24);
            _launchNonce = GenerateTokenHex(24);
            _launchNonceExpiresUtc = DateTime.UtcNow.AddMinutes(10);
            _json = new JavaScriptSerializer();
            _json.MaxJsonLength = 32 * 1024 * 1024;

            Directory.CreateDirectory(_vaultDir);
            _job = new Win32JobObject();
            _telemetry = new NativeTelemetryEngine();
            _fastWorker = new PsWorkerClient("Fast", _rootDir, _vaultDir, _dryRun, _job, LogCmd);
            _bgWorker   = new PsWorkerClient("Bg",   _rootDir, _vaultDir, _dryRun, _job, LogCmd);

            foreach (string s in CachedSliceRoutes)
            {
                _cache[s] = new CacheSlot { Json = null, Seq = 0, UpdatedAt = "", Dirty = true, LastError = "", NextRetryUtc = DateTime.MinValue };
            }
            LoadStaticAssets();
        }

        public int Port { get { return _port; } }
        public string Url { get { return "http://127.0.0.1:" + _port + "/"; } }
        public string SessionToken { get { return _sessionToken; } }
        public string CreateLaunchUrl()
        {
            string nonce;
            lock (_launchNonceLock)
            {
                _launchNonce = GenerateTokenHex(24);
                _launchNonceExpiresUtc = DateTime.UtcNow.AddMinutes(10);
                _launchNonceUsed = 0;
                nonce = _launchNonce;
            }
            return Url + "#wp=" + nonce;
        }
        public bool IsRunning { get { return _running; } }
        public bool IsAdministrator { get { return _isAdmin; } }
        public string Version { get { return _version; } }

        private static bool CheckIsAdmin()
        {
            try
            {
                using (var id = WindowsIdentity.GetCurrent())
                    return new WindowsPrincipal(id).IsInRole(WindowsBuiltInRole.Administrator);
            }
            catch { return false; }
        }

        private static string GenerateTokenHex(int numBytes)
        {
            byte[] b = new byte[numBytes];
            using (var rng = new RNGCryptoServiceProvider()) rng.GetBytes(b);
            var sb = new StringBuilder(numBytes * 2);
            for (int i = 0; i < b.Length; i++) sb.Append(b[i].ToString("x2"));
            return sb.ToString();
        }

        private static bool ConstantTimeEquals(string a, string b)
        {
            if (a == null || b == null || a.Length != b.Length) return false;
            int diff = 0;
            for (int i = 0; i < a.Length; i++) diff |= a[i] ^ b[i];
            return diff == 0;
        }

        private bool ConsumeLaunchNonce(string nonce)
        {
            if (string.IsNullOrEmpty(nonce)) return false;
            lock (_launchNonceLock)
            {
                if (_launchNonceUsed != 0 || DateTime.UtcNow > _launchNonceExpiresUtc) return false;
                if (!ConstantTimeEquals(nonce, _launchNonce)) return false;
                _launchNonceUsed = 1;
                _launchNonce = GenerateTokenHex(24);
                return true;
            }
        }

        private string ExtractNonce(string body)
        {
            try
            {
                var d = _json.Deserialize<Dictionary<string, object>>(body ?? "");
                object v;
                if (d != null && d.TryGetValue("Nonce", out v) && v != null) return Convert.ToString(v);
            }
            catch { }
            return "";
        }

        private static string GetCookie(Dictionary<string, string> headers, string name)
        {
            string raw;
            if (!headers.TryGetValue("cookie", out raw) || string.IsNullOrEmpty(raw)) return "";
            foreach (string part in raw.Split(';'))
            {
                string p = part.Trim();
                int eq = p.IndexOf('=');
                if (eq > 0 && string.Equals(p.Substring(0, eq), name, StringComparison.OrdinalIgnoreCase))
                    return p.Substring(eq + 1);
            }
            return "";
        }

        private static bool IsSameOriginPost(Dictionary<string, string> headers, string host1, string host2)
        {
            string origin = headers.ContainsKey("origin") ? headers["origin"].Trim().ToLowerInvariant() : "";
            if (!string.IsNullOrEmpty(origin) && origin != ("http://" + host1) && origin != ("http://" + host2)) return false;
            string sfs = headers.ContainsKey("sec-fetch-site") ? headers["sec-fetch-site"].Trim().ToLowerInvariant() : "";
            if (!string.IsNullOrEmpty(sfs) && sfs != "same-origin" && sfs != "none") return false;
            return true;
        }

        private void LoadStaticAssets()
        {
            string uiDir = Path.Combine(_rootDir, "ui");
            _htmlBytes = File.ReadAllBytes(Path.Combine(uiDir, "index.html"));
            _cssBytes  = File.ReadAllBytes(Path.Combine(uiDir, "styles.css"));
            _jsBytes   = File.ReadAllBytes(Path.Combine(uiDir, "app.js"));
        }

        public void LogCmd(string cmd, string status, int ms, string output)
        {
            int seq = Interlocked.Increment(ref _cmdSeq);
            var entry = new CmdLogEntry
            {
                Seq = seq,
                Time = DateTime.Now.ToString("HH:mm:ss"),
                Cmd = cmd ?? "",
                Status = status ?? "OK",
                Ms = ms,
                Output = output ?? ""
            };
            lock (_cmdLock)
            {
                _cmdLog.Add(entry);
                if (_cmdLog.Count > 150) _cmdLog.RemoveRange(0, _cmdLog.Count - 150);
            }
        }

        public void Start()
        {
            if (_running) return;
            _running = true;

            _listener = new TcpListener(IPAddress.Loopback, _port);
            _listener.Start();
            _port = ((IPEndPoint)_listener.LocalEndpoint).Port;

            // Capture immediate first telemetry sample synchronously (<5ms) so frame 1 is populated!
            SampleTelemetryOnce();
            LogCmd("WinPulseCoreHost.Start", "OK", 2, string.Format("Native C# HTTP/Telemetry Engine v{0} listening on 127.0.0.1:{1}", _version, _port));

            _acceptThread = new Thread(AcceptLoop);
            _acceptThread.IsBackground = true;
            _acceptThread.Start();

            _telemetryThread = new Thread(TelemetryLoop);
            _telemetryThread.IsBackground = true;
            _telemetryThread.Start();

            _scannerThread = new Thread(ScannerLoop);
            _scannerThread.IsBackground = true;
            _scannerThread.Start();
        }

        public void Stop()
        {
            if (!_running) return;
            _running = false;
            try { if (_listener != null) _listener.Stop(); } catch { }
            try { _fastWorker.Dispose(); } catch { }
            try { _bgWorker.Dispose(); } catch { }
            try { _telemetry.Dispose(); } catch { }
            try { _job.Dispose(); } catch { }
        }

        public void Dispose()
        {
            Stop();
        }

        public WorkerReply ExecuteInternalAction(string actionName, string paramsJson)
        {
            string body = string.Format("{{\"action\":\"{0}\",\"params\":{1}}}", actionName, string.IsNullOrEmpty(paramsJson) ? "{}" : paramsJson);
            return _fastWorker.Call("POST", "/api/actions/run", body, _storageOverride, 45000);
        }

        public WorkerReply ExecuteInternalPost(string route, string bodyJson)
        {
            return _fastWorker.Call("POST", route, string.IsNullOrEmpty(bodyJson) ? "{}" : bodyJson, _storageOverride, 45000);
        }

        public WorkerReply ExecuteInternalGet(string route)
        {
            return _fastWorker.Call("GET", route, "", _storageOverride, 30000);
        }

        private void SampleTelemetryOnce()
        {
            try
            {
                var snap = _telemetry.CaptureSnapshot(_proBalance, _dryRun, ref _proBalanceHits, _isHdd, LogCmd);
                if (_baseline == null)
                {
                    _baseline = new Dictionary<string, object>();
                    _baseline["CapturedAt"]   = snap["Timestamp"];
                    _baseline["UsedRAMGB"]    = snap["UsedRAMGB"];
                    _baseline["RAMPercent"]   = snap["RAMPercent"];
                    _baseline["StandbyRAMMB"] = snap["StandbyRAMMB"];
                    _baseline["ProcessCount"] = snap["ProcessCount"];
                    _baseline["HealthScore"]  = snap["HealthScore"];
                }
                snap["RamGuard"]   = new { Enabled = _autoRamGuard, Threshold = _autoRamThreshold, Trims = _autoRamTrims };
                snap["ProBalance"] = new { Enabled = _proBalance, Hits = _proBalanceHits };
                snap["Baseline"]   = _baseline;

                string j = _json.Serialize(snap);
                long seq = Interlocked.Increment(ref _globalCacheSeq);
                _cache["telemetry"] = new CacheSlot { Json = j, Seq = seq, UpdatedAt = DateTime.Now.ToString("HH:mm:ss"), Dirty = false, LastError = "", NextRetryUtc = DateTime.MinValue };

                // Auto-RAM Guardian: purge Standby list safely (never stutter Working Sets, never in DryRun)
                double ramPct = Convert.ToDouble(snap["RAMPercent"]);
                if (_autoRamGuard && !_dryRun && ramPct >= _autoRamThreshold && (DateTime.UtcNow - _lastGuardPurgeUtc).TotalSeconds >= 90)
                {
                    _lastGuardPurgeUtc = DateTime.UtcNow;
                    Task.Run(new Action(delegate
                    {
                        try
                        {
                            var res = _fastWorker.Call("POST", "/api/ram/standby-purge", "{}", _storageOverride, 15000);
                            if (res.OK)
                            {
                                Interlocked.Increment(ref _autoRamTrims);
                                LogCmd("AutoRamGuardian", "OK", 5, string.Format("RAM reached {0}% >= {1}% — purged Standby list cleanly.", ramPct, _autoRamThreshold));
                            }
                        }
                        catch { }
                    }));
                }
            }
            catch { }
        }

        private void TelemetryLoop()
        {
            while (_running)
            {
                Thread.Sleep(2000);
                if (!_running) break;
                SampleTelemetryOnce();
            }
        }

        private void MarkDirty(IEnumerable<string> keys)
        {
            if (keys == null) return;
            foreach (string k in keys)
            {
                CacheSlot slot;
                if (_cache.TryGetValue(k, out slot))
                {
                    slot.Dirty = true;
                    slot.NextRetryUtc = DateTime.MinValue;
                }
            }
        }

        private void RefreshSlice(string key)
        {
            CacheSlot slot;
            if (!_cache.TryGetValue(key, out slot)) return;
            var sw = Stopwatch.StartNew();
            try
            {
                var rep = _bgWorker.Call("GET", "/__slice/" + key, "", _storageOverride, 60000);
                sw.Stop();
                if (rep.OK && !string.IsNullOrEmpty(rep.BodyJson))
                {
                    slot.Json = rep.BodyJson;
                    slot.Seq = Interlocked.Increment(ref _globalCacheSeq);
                    slot.UpdatedAt = DateTime.Now.ToString("HH:mm:ss");
                    slot.LastError = "";
                    slot.Dirty = false;
                    slot.NextRetryUtc = DateTime.MinValue;

                    if (string.Equals(key, "profile", StringComparison.OrdinalIgnoreCase))
                    {
                        try
                        {
                            if (_storageOverride == "Auto")
                                _isHdd = rep.BodyJson.IndexOf("\"IsHDD\":true", StringComparison.OrdinalIgnoreCase) >= 0;
                        }
                        catch { }
                    }
                }
                else
                {
                    slot.LastError = string.IsNullOrEmpty(rep.Message) ? "Slice refresh returned error." : rep.Message;
                    slot.Dirty = false; // NEVER spin at 300ms on error!
                    slot.NextRetryUtc = DateTime.UtcNow.AddSeconds(30);
                    LogCmd("Scanner:" + key, "WARN", (int)sw.ElapsedMilliseconds, slot.LastError);
                }
            }
            catch (Exception ex)
            {
                sw.Stop();
                slot.LastError = ex.Message;
                slot.Dirty = false; // Prevent infinite CPU spin loop!
                slot.NextRetryUtc = DateTime.UtcNow.AddSeconds(30);
                LogCmd("Scanner:" + key, "FAIL", (int)sw.ElapsedMilliseconds, ex.Message);
            }
        }

        private void ScannerLoop()
        {
            try
            {
                // Start FastWorker in parallel so both workers warm simultaneously
                Task.Run(new Action(delegate { try { _fastWorker.EnsureStarted(); } catch { } }));
                _bgWorker.EnsureStarted();

                // Tier 1 instant slices (needed on Frame 1 / Mission Control / Ctrl+K)
                // Security must not sit behind the slower recommendations scan; otherwise
                // the 10-point audit can miss the UI/test warm-up window.
                string[] tier1 = new string[] { "winget", "tweaks", "profile", "services", "security", "recommendations" };
                foreach (string k in tier1)
                {
                    if (!_running) return;
                    RefreshSlice(k);
                }

                // Tier 2 deeper slices
                string[] tier2 = new string[] { "ai", "smart", "detox", "power", "boot_analyzer", "startup", "apps", "cleanup", "monitor", "diagnostics", "battery", "msi", "autoruns", "ghosts", "display", "leftovers", "winsxs", "sleepstudy", "drift" };
                foreach (string k in tier2)
                {
                    if (!_running) return;
                    RefreshSlice(k);
                }

                int autoCounter = 0;
                while (_running)
                {
                    Thread.Sleep(400);
                    if (!_running) break;

                    foreach (string k in CachedSliceRoutes)
                    {
                        if (!_running) break;
                        CacheSlot slot;
                        if (_cache.TryGetValue(k, out slot))
                        {
                            if (slot.Dirty || (slot.Json == null && DateTime.UtcNow >= slot.NextRetryUtc))
                            {
                                RefreshSlice(k);
                            }
                        }
                    }

                    // Run Game Mode / Sticky Rules automation tick every ~6 seconds (skipping writes in DryRun!)
                    autoCounter++;
                    if (autoCounter >= 15)
                    {
                        autoCounter = 0;
                        try { _bgWorker.Call("POST", "/__internal/autotick", "{}", _storageOverride, 10000); } catch { }
                    }
                }
            }
            catch (Exception ex)
            {
                LogCmd("ScannerLoop", "FAIL", 0, ex.Message);
            }
        }

        private void AcceptLoop()
        {
            while (_running)
            {
                TcpClient client = null;
                try
                {
                    client = _listener.AcceptTcpClient();
                }
                catch
                {
                    if (!_running) break;
                    continue;
                }
                var c = client;
                Task.Run(new Action(delegate { HandleClient(c); }));
            }
        }

        private void HandleClient(TcpClient client)
        {
            try
            {
                client.ReceiveTimeout = 12000;
                client.SendTimeout = 45000;
                using (NetworkStream stream = client.GetStream())
                {
                    string method, path, bodyStr;
                    Dictionary<string, string> headers;
                    int parseErr;
                    if (!ReadHttpRequest(stream, out method, out path, out headers, out bodyStr, out parseErr))
                    {
                        if (parseErr == 413)
                            SendJson(stream, 413, "{\"OK\":false,\"Message\":\"Payload Too Large (max 2MB)\"}");
                        return;
                    }

                    // 1. STRICT HOST HEADER VALIDATION (DNS Rebinding Defense!)
                    string hostHdr = headers.ContainsKey("host") ? headers["host"].Trim().ToLowerInvariant() : "";
                    string validHost1 = "127.0.0.1:" + _port;
                    string validHost2 = "localhost:" + _port;
                    if (hostHdr != validHost1 && hostHdr != validHost2)
                    {
                        SendJson(stream, 403, "{\"OK\":false,\"Message\":\"Forbidden: Invalid Host header\"}");
                        return;
                    }

                    // 2. STATIC UI ASSETS + MINIMAL /api/health
                    if (method == "GET" && (path == "/" || path == "/index.html"))
                    {
                        string csp = "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; object-src 'none'; form-action 'none'";
                        SendRaw(stream, 200, "text/html; charset=utf-8", _htmlBytes, csp);
                        return;
                    }
                    if (method == "GET" && path == "/styles.css")
                    {
                        SendRaw(stream, 200, "text/css; charset=utf-8", _cssBytes, null);
                        return;
                    }
                    if (method == "GET" && path == "/app.js")
                    {
                        SendRaw(stream, 200, "application/javascript; charset=utf-8", _jsBytes, null);
                        return;
                    }
                    if (method == "GET" && path == "/favicon.ico")
                    {
                        SendRaw(stream, 204, "image/x-icon", new byte[0], null);
                        return;
                    }
                    if (method == "POST" && path == "/api/session")
                    {
                        if (!IsSameOriginPost(headers, validHost1, validHost2))
                        {
                            SendJson(stream, 403, "{\"OK\":false,\"Message\":\"Forbidden: Cross-origin session request blocked\"}");
                            return;
                        }
                        string nonce = ExtractNonce(bodyStr);
                        if (!ConsumeLaunchNonce(nonce))
                        {
                            SendJson(stream, 403, "{\"OK\":false,\"Message\":\"Forbidden: Invalid or expired launch nonce\"}");
                            return;
                        }
                        string cookie = "wp_session=" + _sessionToken + "; Path=/; HttpOnly; SameSite=Strict";
                        SendRaw(stream, 200, "application/json; charset=utf-8",
                            new UTF8Encoding(false).GetBytes("{\"OK\":true}"), null,
                            "Set-Cookie: " + cookie);
                        return;
                    }
                    if (method == "GET" && path == "/api/health")
                    {
                        var warm = new List<string>();
                        foreach (var kv in _cache) if (kv.Value != null && kv.Value.Json != null) warm.Add(kv.Key);
                        SendJson(stream, 200, _json.Serialize(new
                        {
                            OK = true,
                            Version = _version,
                            Channel = _channel,
                            Engine = "Native-CSharp-Core+PS51-WorkerPool",
                            DryRun = _dryRun,
                            IsAdministrator = _isAdmin,
                            ComputerName = Environment.MachineName,
                            WarmSlices = warm.ToArray()
                        }));
                        return;
                    }

                    // 3. STRICT TOKEN AUTH ON ALL OTHER /api/* GET & POST ROUTES!
                    string hdrTok = headers.ContainsKey("x-winpulse-token") ? headers["x-winpulse-token"].Trim() : "";
                    if (string.IsNullOrEmpty(hdrTok)) hdrTok = GetCookie(headers, "wp_session");
                    if (!ConstantTimeEquals(hdrTok, _sessionToken))
                    {
                        SendJson(stream, 403, "{\"OK\":false,\"Message\":\"Forbidden: Invalid or missing session\"}");
                        return;
                    }

                    // 4. STRICT ORIGIN & SEC-FETCH-SITE VALIDATION ON ALL POST MUTATIONS
                    if (method == "POST")
                    {
                        string origin = headers.ContainsKey("origin") ? headers["origin"].Trim().ToLowerInvariant() : "";
                        if (!string.IsNullOrEmpty(origin) && origin != ("http://" + validHost1) && origin != ("http://" + validHost2))
                        {
                            SendJson(stream, 403, "{\"OK\":false,\"Message\":\"Forbidden: Cross-origin POST blocked\"}");
                            return;
                        }
                        string sfs = headers.ContainsKey("sec-fetch-site") ? headers["sec-fetch-site"].Trim().ToLowerInvariant() : "";
                        if (!string.IsNullOrEmpty(sfs) && sfs != "same-origin" && sfs != "none")
                        {
                            SendJson(stream, 403, "{\"OK\":false,\"Message\":\"Forbidden: Cross-site request blocked\"}");
                            return;
                        }
                    }

                    // 5. INSTANT IN-MEMORY C# ROUTES (<2ms)
                    if (method == "GET" && path == "/api/telemetry")
                    {
                        CacheSlot tSlot;
                        if (_cache.TryGetValue("telemetry", out tSlot) && tSlot.Json != null)
                            SendJson(stream, 200, tSlot.Json);
                        else
                            SendJson(stream, 202, "{\"Loading\":true,\"Message\":\"Warming telemetry...\"}");
                        return;
                    }

                    if (method == "GET" && path == "/api/bootstrap")
                    {
                        SendJson(stream, 200, BuildBootstrapJson());
                        return;
                    }

                    if (method == "GET" && path == "/api/console")
                    {
                        CmdLogEntry[] logs;
                        lock (_cmdLock) { logs = _cmdLog.ToArray(); }
                        var meta = new Dictionary<string, object>();
                        foreach (var kv in _cache)
                            meta[kv.Key] = new { UpdatedAt = kv.Value.UpdatedAt, Seq = kv.Value.Seq, Dirty = kv.Value.Dirty, Error = kv.Value.LastError };
                        SendJson(stream, 200, _json.Serialize(new { Baseline = _baseline, CacheMeta = meta, Entries = logs }));
                        return;
                    }

                    if (method == "GET" && path == "/api/jobs")
                    {
                        var list = new List<AsyncJobInfo>(_jobs.Values);
                        SendJson(stream, 200, _json.Serialize(new { OK = true, Jobs = list }));
                        return;
                    }

                    if (method == "GET" && SliceToGetRoute.ContainsKey(path))
                    {
                        string key = SliceToGetRoute[path];
                        CacheSlot slot;
                        if (_cache.TryGetValue(key, out slot) && slot.Json != null)
                        {
                            string extraHeaders = "X-WinPulse-Cache-Seq: " + slot.Seq + "\r\nX-WinPulse-Cache-Dirty: " + (slot.Dirty ? "1" : "0");
                            SendRaw(stream, 200, "application/json; charset=utf-8", new UTF8Encoding(false).GetBytes(slot.Json), null, extraHeaders);
                        }
                        else if (slot != null && !string.IsNullOrEmpty(slot.LastError))
                        {
                            SendJson(stream, 500, _json.Serialize(new { OK = false, Slice = key, Message = slot.LastError }));
                        }
                        else
                        {
                            SendJson(stream, 202, _json.Serialize(new { Loading = true, Slice = key, Message = "Background scanner warming " + key + "..." }));
                        }
                        return;
                    }

                    // 6. C# IN-MEMORY CONTROL POSTS (Instant!)
                    if (method == "POST" && path == "/api/ram/guardian")
                    {
                        var body = ParseJsonObject(bodyStr);
                        bool en = GetBool(body, "enable", false);
                        int th = Math.Min(95, Math.Max(65, GetInt(body, "threshold", 82)));
                        _autoRamGuard = en;
                        _autoRamThreshold = th;
                        string msg = "Auto-RAM Guardian " + (en ? "ENABLED" : "DISABLED") + " (Threshold: " + th + "%, Standby Purge)";
                        LogCmd("Set-WPRamGuardian", "OK", 1, msg);
                        SendJson(stream, 200, _json.Serialize(new { OK = true, Enabled = en, Threshold = th, Trims = _autoRamTrims, Message = msg }));
                        return;
                    }

                    if (method == "POST" && path == "/api/cpu/probalance")
                    {
                        var body = ParseJsonObject(bodyStr);
                        bool en = GetBool(body, "enable", false);
                        _proBalance = en;
                        string msg = "ProBalance v2 Live CPU Governor " + (en ? "ENABLED (foreground-safe instant CPU delta + auto-restore)" : "DISABLED");
                        LogCmd("Set-WPProBalance", "OK", 1, msg);
                        SendJson(stream, 200, _json.Serialize(new { OK = true, Enabled = en, Hits = _proBalanceHits, Message = msg }));
                        return;
                    }

                    if (method == "POST" && path == "/api/system/storage-override")
                    {
                        var body = ParseJsonObject(bodyStr);
                        string mode = GetStr(body, "mode", "Auto");
                        if (mode != "Auto" && mode != "HDD" && mode != "SATA_SSD" && mode != "NVMe_SSD") mode = "Auto";
                        _storageOverride = mode;
                        if (mode == "HDD") _isHdd = true;
                        else if (mode == "SATA_SSD" || mode == "NVMe_SSD") _isHdd = false;
                        MarkDirty(new string[] { "profile", "services", "recommendations", "smart" });
                        string msg = "Storage Classification Override set to '" + mode + "' (profile, services & recommendations refreshing).";
                        LogCmd("Set-WPStorageOverride", "OK", 1, msg);
                        SendJson(stream, 200, _json.Serialize(new { OK = true, StorageOverride = mode, Message = msg }));
                        return;
                    }

                    if (method == "POST" && path == "/api/cache/refresh")
                    {
                        MarkDirty(CachedSliceRoutes);
                        LogCmd("Refresh-AllCaches", "OK", 1, "Background refresh triggered for all 25 modules.");
                        SendJson(stream, 200, "{\"OK\":true,\"Message\":\"Background refresh triggered for all modules.\"}");
                        return;
                    }

                    if (method == "POST" && path == "/api/jobs/start")
                    {
                        var body = ParseJsonObject(bodyStr);
                        string jobRoute = GetStr(body, "route", "");
                        string jobName  = GetStr(body, "name", jobRoute);
                        string jobPayload = body.ContainsKey("payload") && body["payload"] != null ? _json.Serialize(body["payload"]) : "{}";
                        if (string.IsNullOrEmpty(jobRoute) || !jobRoute.StartsWith("/api/", StringComparison.Ordinal))
                        {
                            SendJson(stream, 400, "{\"OK\":false,\"Message\":\"Invalid job route\"}");
                            return;
                        }
                        string jid = "job_" + Guid.NewGuid().ToString("N").Substring(0, 8);
                        var info = new AsyncJobInfo
                        {
                            Id = jid,
                            Name = jobName,
                            Status = "Queued",
                            StartedAt = DateTime.Now.ToString("HH:mm:ss"),
                            FinishedAt = "",
                            ElapsedMs = 0,
                            Message = "Queued in background worker..."
                        };
                        _jobs[jid] = info;
                        Task.Run(new Action(delegate
                        {
                            var jsw = Stopwatch.StartNew();
                            info.Status = "Running";
                            info.Message = "Running " + jobName + "...";
                            try
                            {
                                var rep = _bgWorker.Call("POST", jobRoute, jobPayload, _storageOverride, 300000);
                                jsw.Stop();
                                info.ElapsedMs = (int)jsw.ElapsedMilliseconds;
                                info.FinishedAt = DateTime.Now.ToString("HH:mm:ss");
                                info.Status = rep.OK ? "Completed" : "Failed";
                                info.Message = string.IsNullOrEmpty(rep.Message) ? (rep.OK ? "Completed" : "Failed") : rep.Message;
                                info.ResultJson = rep.BodyJson;
                                if (rep.RebootRequired) _rebootRequired = true;
                                MarkDirty(rep.DirtyKeys);
                                LogCmd("AsyncJob:" + jobName, rep.OK ? "OK" : "FAIL", info.ElapsedMs, info.Message);
                            }
                            catch (Exception ex)
                            {
                                jsw.Stop();
                                info.ElapsedMs = (int)jsw.ElapsedMilliseconds;
                                info.FinishedAt = DateTime.Now.ToString("HH:mm:ss");
                                info.Status = "Failed";
                                info.Message = ex.Message;
                                LogCmd("AsyncJob:" + jobName, "FAIL", info.ElapsedMs, ex.Message);
                            }
                        }));
                        SendJson(stream, 202, _json.Serialize(new { OK = true, JobId = jid, Job = info, Message = "Background job started: " + jobName }));
                        return;
                    }

                    if (method == "POST" && path == "/api/shutdown")
                    {
                        LogCmd("Stop-WinPulseDaemon", "OK", 1, "Shutting down WinPulse Studio v" + _version + " gracefully...");
                        SendJson(stream, 200, _json.Serialize(new { OK = true, Message = "WinPulse Studio v" + _version + " stopping..." }));
                        Task.Run(new Action(delegate { Thread.Sleep(150); Stop(); }));
                        return;
                    }

                    // 7. DELEGATE DIRECT GETs & MUTATION POSTs TO PERSISTENT POWERSHELL FAST WORKER
                    var swCall = Stopwatch.StartNew();
                    if (method == "GET" && path == "/api/selftest")
                    {
                        var meta = new Dictionary<string, object>();
                        foreach (var kv in _cache) if (kv.Value != null && !string.IsNullOrEmpty(kv.Value.UpdatedAt)) meta[kv.Key] = kv.Value.UpdatedAt;
                        int workersAlive = (_fastWorker.IsAlive ? 1 : 0) + (_bgWorker.IsAlive ? 1 : 0);
                        bodyStr = _json.Serialize(new { cacheMeta = meta, activeWorkers = workersAlive });
                    }

                    int timeout = (path == "/api/pro/drivers/backup" || path == "/api/vault/restore-point" || path == "/api/profiles/apply" || path == "/api/sovereign/winsxs/clean" || path == "/api/apex/duplicates") ? 180000 : 60000;
                    WorkerReply wrep = _fastWorker.Call(method, path, bodyStr, _storageOverride, timeout);
                    swCall.Stop();

                    if (wrep.RebootRequired) _rebootRequired = true;
                    if (wrep.DirtyKeys != null && wrep.DirtyKeys.Length > 0) MarkDirty(wrep.DirtyKeys);

                    if (method == "POST")
                    {
                        string logMsg = string.IsNullOrEmpty(wrep.Message) ? (wrep.OK ? "Completed" : "Error") : wrep.Message;
                        LogCmd(path, wrep.OK ? "OK" : "FAIL", (int)swCall.ElapsedMilliseconds, logMsg);
                    }

                    if (path == "/api/report/html" && wrep.StatusCode == 200)
                    {
                        string repCsp = "default-src 'none'; style-src 'unsafe-inline'; img-src data:; frame-ancestors 'none'";
                        SendRaw(stream, 200, "text/html; charset=utf-8", new UTF8Encoding(false).GetBytes(wrep.BodyJson), repCsp);
                        return;
                    }

                    SendRaw(stream, wrep.StatusCode, wrep.ContentType ?? "application/json; charset=utf-8", new UTF8Encoding(false).GetBytes(wrep.BodyJson ?? "{}"), null);
                }
            }
            catch { }
            finally
            {
                try { client.Close(); } catch { }
            }
        }

        private string BuildBootstrapJson()
        {
            // Compose directly from cached JSON strings — ZERO deserialize/re-serialize overhead!
            var warm = new List<string>();
            var seqs = new Dictionary<string, object>();
            foreach (var kv in _cache)
            {
                if (kv.Value != null && kv.Value.Json != null) warm.Add(kv.Key);
                if (kv.Value != null) seqs[kv.Key] = new { Seq = kv.Value.Seq, Dirty = kv.Value.Dirty };
            }

            CmdLogEntry[] recent;
            lock (_cmdLock)
            {
                int skip = Math.Max(0, _cmdLog.Count - 30);
                recent = _cmdLog.Skip(skip).ToArray();
            }

            string telJson  = GetCachedJsonOrNull("telemetry");
            string profJson = GetCachedJsonOrNull("profile");
            string twkJson  = GetCachedJsonOrNull("tweaks");
            string wgJson   = GetCachedJsonOrNull("winget");

            var sb = new StringBuilder(16384);
            sb.Append("{\"Health\":");
            sb.Append(_json.Serialize(new
            {
                OK = true,
                Version = _version,
                Channel = _channel,
                Engine = "Native-CSharp-Core+PS51-WorkerPool",
                DryRun = _dryRun,
                IsAdministrator = _isAdmin,
                ComputerName = Environment.MachineName
            }));
            sb.Append(",\"Baseline\":").Append(_baseline != null ? _json.Serialize(_baseline) : "null");
            sb.Append(",\"Telemetry\":").Append(telJson);
            sb.Append(",\"Profile\":").Append(profJson);
            sb.Append(",\"Tweaks\":").Append(twkJson);
            sb.Append(",\"WinGet\":").Append(wgJson);
            sb.Append(",\"RamGuard\":").Append(_json.Serialize(new { Enabled = _autoRamGuard, Threshold = _autoRamThreshold, Trims = _autoRamTrims }));
            sb.Append(",\"ProBalance\":").Append(_json.Serialize(new { Enabled = _proBalance, Hits = _proBalanceHits }));
            sb.Append(",\"StorageOverride\":").Append(_json.Serialize(_storageOverride));
            sb.Append(",\"RebootRequired\":").Append(_rebootRequired ? "true" : "false");
            sb.Append(",\"WarmKeys\":").Append(_json.Serialize(warm.ToArray()));
            sb.Append(",\"SliceSeqs\":").Append(_json.Serialize(seqs));
            sb.Append(",\"CmdLog\":").Append(_json.Serialize(recent));
            sb.Append("}");
            return sb.ToString();
        }

        private string GetCachedJsonOrNull(string key)
        {
            CacheSlot s;
            if (_cache.TryGetValue(key, out s) && !string.IsNullOrEmpty(s.Json)) return s.Json;
            return "null";
        }

        private Dictionary<string, object> ParseJsonObject(string s)
        {
            if (string.IsNullOrWhiteSpace(s)) return new Dictionary<string, object>();
            try
            {
                var d = _json.Deserialize<Dictionary<string, object>>(s);
                return d ?? new Dictionary<string, object>();
            }
            catch { return new Dictionary<string, object>(); }
        }

        private static bool GetBool(Dictionary<string, object> d, string k, bool def)
        {
            object v;
            if (d != null && d.TryGetValue(k, out v) && v != null)
            {
                try { return Convert.ToBoolean(v); } catch { }
            }
            return def;
        }

        private static int GetInt(Dictionary<string, object> d, string k, int def)
        {
            object v;
            if (d != null && d.TryGetValue(k, out v) && v != null)
            {
                try { return Convert.ToInt32(v); } catch { }
            }
            return def;
        }

        private static string GetStr(Dictionary<string, object> d, string k, string def)
        {
            object v;
            if (d != null && d.TryGetValue(k, out v) && v != null) return v.ToString();
            return def;
        }

        private static bool ReadHttpRequest(NetworkStream stream, out string method, out string path, out Dictionary<string, string> headers, out string bodyStr, out int errorCode)
        {
            method = ""; path = "/"; headers = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase); bodyStr = ""; errorCode = 0;
            const int MaxHeaderBytes = 65536;
            const int MaxBodyBytes = 2 * 1024 * 1024;

            using (var ms = new MemoryStream())
            {
                byte[] buf = new byte[4096];
                int headerEnd = -1;
                while (ms.Length < MaxHeaderBytes)
                {
                    int n = stream.Read(buf, 0, buf.Length);
                    if (n <= 0) return false;
                    int prevLen = (int)ms.Length;
                    ms.Write(buf, 0, n);
                    byte[] arr = ms.GetBuffer();
                    int total = (int)ms.Length;
                    int scanStart = Math.Max(0, prevLen - 3);
                    for (int i = scanStart; i <= total - 4; i++)
                    {
                        if (arr[i] == 13 && arr[i + 1] == 10 && arr[i + 2] == 13 && arr[i + 3] == 10)
                        {
                            headerEnd = i + 4;
                            break;
                        }
                    }
                    if (headerEnd >= 0) break;
                }
                if (headerEnd < 0) return false;

                byte[] raw = ms.ToArray();
                string headerText = Encoding.ASCII.GetString(raw, 0, headerEnd - 4);
                string[] lines = headerText.Split(new string[] { "\r\n" }, StringSplitOptions.None);
                if (lines.Length == 0) return false;
                string[] parts = lines[0].Split(' ');
                if (parts.Length < 2) return false;
                method = parts[0].ToUpperInvariant();
                string rawPath = parts[1];
                int qIdx = rawPath.IndexOf('?');
                path = qIdx >= 0 ? rawPath.Substring(0, qIdx) : rawPath;

                for (int i = 1; i < lines.Length; i++)
                {
                    int c = lines[i].IndexOf(':');
                    if (c > 0)
                    {
                        string hk = lines[i].Substring(0, c).Trim().ToLowerInvariant();
                        string hv = lines[i].Substring(c + 1).Trim();
                        headers[hk] = hv;
                    }
                }

                // Handle Expect: 100-continue immediately (eliminates 350ms .NET WebClient stall!)
                if (headers.ContainsKey("expect") && headers["expect"].IndexOf("100-continue", StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    byte[] cont = Encoding.ASCII.GetBytes("HTTP/1.1 100 Continue\r\n\r\n");
                    stream.Write(cont, 0, cont.Length);
                    stream.Flush();
                }

                int contentLength = 0;
                if (headers.ContainsKey("content-length")) int.TryParse(headers["content-length"], out contentLength);
                if (contentLength > MaxBodyBytes) { errorCode = 413; return false; }

                bool isChunked = headers.ContainsKey("transfer-encoding") && headers["transfer-encoding"].IndexOf("chunked", StringComparison.OrdinalIgnoreCase) >= 0;

                if (contentLength > 0)
                {
                    using (var bodyMs = new MemoryStream(contentLength))
                    {
                        int already = raw.Length - headerEnd;
                        if (already > 0) bodyMs.Write(raw, headerEnd, Math.Min(already, contentLength));
                        while (bodyMs.Length < contentLength)
                        {
                            int need = (int)Math.Min(buf.Length, contentLength - bodyMs.Length);
                            int n = stream.Read(buf, 0, need);
                            if (n <= 0) break;
                            bodyMs.Write(buf, 0, n);
                        }
                        bodyStr = Encoding.UTF8.GetString(bodyMs.ToArray());
                    }
                }
                else if (isChunked)
                {
                    using (var combined = new MemoryStream())
                    {
                        int already = raw.Length - headerEnd;
                        if (already > 0) combined.Write(raw, headerEnd, already);
                        byte[] chunkBuf = new byte[4096];
                        // Simple chunked reader for local clients
                        while (combined.Length < MaxBodyBytes)
                        {
                            string soFar = Encoding.ASCII.GetString(combined.ToArray());
                            if (soFar.EndsWith("0\r\n\r\n", StringComparison.Ordinal)) break;
                            int n = stream.Read(chunkBuf, 0, chunkBuf.Length);
                            if (n <= 0) break;
                            combined.Write(chunkBuf, 0, n);
                        }
                        bodyStr = DecodeChunked(combined.ToArray());
                    }
                }
                return true;
            }
        }

        private static string DecodeChunked(byte[] data)
        {
            using (var outMs = new MemoryStream())
            {
                int pos = 0;
                while (pos < data.Length)
                {
                    int crlf = -1;
                    for (int i = pos; i < data.Length - 1; i++)
                    {
                        if (data[i] == 13 && data[i + 1] == 10) { crlf = i; break; }
                    }
                    if (crlf < 0) break;
                    string hex = Encoding.ASCII.GetString(data, pos, crlf - pos).Trim();
                    int semi = hex.IndexOf(';');
                    if (semi >= 0) hex = hex.Substring(0, semi);
                    int len;
                    if (!int.TryParse(hex, System.Globalization.NumberStyles.HexNumber, null, out len) || len <= 0) break;
                    pos = crlf + 2;
                    if (pos + len > data.Length) break;
                    outMs.Write(data, pos, len);
                    pos += len + 2;
                }
                return Encoding.UTF8.GetString(outMs.ToArray());
            }
        }

        private static string ReasonPhrase(int code)
        {
            switch (code)
            {
                case 200: return "OK";
                case 202: return "Accepted";
                case 400: return "Bad Request";
                case 403: return "Forbidden";
                case 404: return "Not Found";
                case 413: return "Payload Too Large";
                case 503: return "Service Unavailable";
                case 504: return "Gateway Timeout";
                default: return "Internal Server Error";
            }
        }

        private static void SendJson(NetworkStream stream, int code, string json)
        {
            SendRaw(stream, code, "application/json; charset=utf-8", new UTF8Encoding(false).GetBytes(json ?? "{}"), null);
        }

        private static void SendRaw(NetworkStream stream, int code, string contentType, byte[] body, string csp, string extraHeaders = null)
        {
            var sb = new StringBuilder();
            sb.Append("HTTP/1.1 ").Append(code).Append(' ').Append(ReasonPhrase(code)).Append("\r\n");
            sb.Append("Content-Type: ").Append(contentType).Append("\r\n");
            sb.Append("Content-Length: ").Append(body.Length).Append("\r\n");
            sb.Append("Cache-Control: no-store\r\n");
            sb.Append("X-Content-Type-Options: nosniff\r\n");
            sb.Append("X-Frame-Options: DENY\r\n");
            sb.Append("Referrer-Policy: no-referrer\r\n");
            if (!string.IsNullOrEmpty(csp)) sb.Append("Content-Security-Policy: ").Append(csp).Append("\r\n");
            if (!string.IsNullOrEmpty(extraHeaders)) sb.Append(extraHeaders).Append("\r\n");
            sb.Append("Connection: close\r\n\r\n");
            byte[] hdr = Encoding.ASCII.GetBytes(sb.ToString());
            stream.Write(hdr, 0, hdr.Length);
            if (body.Length > 0) stream.Write(body, 0, body.Length);
            stream.Flush();
        }
    }

    public static class WinPulseForensics
    {
        private const uint GENERIC_READ = 0x80000000;
        private const uint FILE_SHARE_READ = 0x00000001;
        private const uint FILE_SHARE_WRITE = 0x00000002;
        private const uint FILE_SHARE_DELETE = 0x00000004;
        private const uint OPEN_EXISTING = 3;
        private const uint FSCTL_QUERY_USN_JOURNAL = 0x000900f4;
        private const uint FSCTL_READ_USN_JOURNAL = 0x000900bb;
        private static readonly IntPtr INVALID_HANDLE_VALUE = new IntPtr(-1);

        [StructLayout(LayoutKind.Sequential)]
        private struct USN_JOURNAL_DATA_V0
        {
            public ulong UsnJournalID;
            public long FirstUsn;
            public long NextUsn;
            public long LowestValidUsn;
            public long MaxUsn;
            public ulong MaximumSize;
            public ulong AllocationDelta;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct READ_USN_JOURNAL_DATA_V0
        {
            public long StartUsn;
            public uint ReasonMask;
            public uint ReturnOnlyOnClose;
            public ulong Timeout;
            public ulong BytesToWaitFor;
            public ulong UsnJournalID;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct WIN32_FIND_STREAM_DATA
        {
            public long StreamSize;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 296)]
            public string cStreamName;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct MEMORY_BASIC_INFORMATION
        {
            public IntPtr BaseAddress;
            public IntPtr AllocationBase;
            public uint AllocationProtect;
            public IntPtr RegionSize;
            public uint State;
            public uint Protect;
            public uint Type;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct RM_UNIQUE_PROCESS
        {
            public int dwProcessId;
            public System.Runtime.InteropServices.ComTypes.FILETIME ProcessStartTime;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct RM_PROCESS_INFO
        {
            public RM_UNIQUE_PROCESS Process;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)]
            public string strAppName;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)]
            public string strServiceShortName;
            public int ApplicationType;
            public uint AppStatus;
            public uint TSSessionId;
            [MarshalAs(UnmanagedType.Bool)]
            public bool bRestartable;
        }

        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        private static extern IntPtr CreateFileW(
            string lpFileName, uint dwDesiredAccess, uint dwShareMode,
            IntPtr lpSecurityAttributes, uint dwCreationDisposition,
            uint dwFlagsAndAttributes, IntPtr hTemplateFile);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool DeviceIoControl(
            IntPtr hDevice, uint dwIoControlCode,
            IntPtr lpInBuffer, int nInBufferSize,
            IntPtr lpOutBuffer, int nOutBufferSize,
            out int lpBytesReturned, IntPtr lpOverlapped);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool CloseHandle(IntPtr hObject);

        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        private static extern IntPtr FindFirstStreamW(
            string lpFileName, int InfoLevel, out WIN32_FIND_STREAM_DATA lpFindStreamData, uint dwFlags);

        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        private static extern bool FindNextStreamW(
            IntPtr hFindStream, out WIN32_FIND_STREAM_DATA lpFindStreamData);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool FindClose(IntPtr hFindFile);

        [DllImport("ntdll.dll")]
        private static extern uint RtlDecompressBufferEx(
            ushort CompressionFormat,
            byte[] UncompressedBuffer, int UncompressedBufferSize,
            byte[] CompressedBuffer, int CompressedBufferSize,
            out int FinalUncompressedSize, byte[] WorkSpace);

        [DllImport("ntdll.dll")]
        private static extern uint RtlGetCompressionWorkSpaceSize(
            ushort CompressionFormatAndEngine,
            out int CompressBufferWorkSpaceSize,
            out int CompressFragmentWorkSpaceSize);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern IntPtr OpenProcess(uint dwDesiredAccess, bool bInheritHandle, int dwProcessId);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern IntPtr VirtualQueryEx(
            IntPtr hProcess, IntPtr lpAddress,
            out MEMORY_BASIC_INFORMATION lpBuffer, IntPtr dwLength);

        [DllImport("psapi.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        private static extern uint GetMappedFileNameW(
            IntPtr hProcess, IntPtr lpv, StringBuilder lpFilename, uint nSize);

        [DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)]
        private static extern int RmStartSession(out uint pSessionHandle, int dwSessionFlags, string strSessionKey);

        [DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)]
        private static extern int RmRegisterResources(
            uint pSessionHandle, uint nFiles, string[] rgsFileNames,
            uint nApplications, [In] RM_UNIQUE_PROCESS[] rgApplications,
            uint nServices, string[] rgsServiceNames);

        [DllImport("rstrtmgr.dll")]
        private static extern int RmGetList(
            uint dwSessionHandle, out uint pnProcInfoNeeded, ref uint pnProcInfo,
            [In, Out] RM_PROCESS_INFO[] rgAffectedApps, ref uint lpdwRebootReasons);

        [DllImport("rstrtmgr.dll")]
        private static extern int RmEndSession(uint pSessionHandle);

        [DllImport("advapi32.dll", CharSet = CharSet.Unicode)]
        private static extern uint QueryAllTracesW(
            IntPtr[] PropertyArray, uint PropertyArrayCount, out uint SessionCount);

        public static List<Dictionary<string, object>> ReadUsnJournalRecent(string driveLetter, int maxEntries)
        {
            var items = new List<Dictionary<string, object>>();
            if (string.IsNullOrEmpty(driveLetter)) driveLetter = "C";
            string vol = "\\\\.\\" + driveLetter.Substring(0, 1).ToUpperInvariant() + ":";
            IntPtr hVol = CreateFileW(vol, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, IntPtr.Zero, OPEN_EXISTING, 0, IntPtr.Zero);
            if (hVol == INVALID_HANDLE_VALUE)
            {
                items.Add(new Dictionary<string, object> {
                    { "Error", "Volume handle denied (requires Administrator privileges)" },
                    { "Win32Error", Marshal.GetLastWin32Error() }
                });
                return items;
            }
            IntPtr qOut = IntPtr.Zero, rIn = IntPtr.Zero, rOut = IntPtr.Zero;
            try
            {
                int qSize = Marshal.SizeOf(typeof(USN_JOURNAL_DATA_V0));
                qOut = Marshal.AllocHGlobal(qSize);
                int bytesRet;
                if (!DeviceIoControl(hVol, FSCTL_QUERY_USN_JOURNAL, IntPtr.Zero, 0, qOut, qSize, out bytesRet, IntPtr.Zero))
                {
                    items.Add(new Dictionary<string, object> { { "Error", "FSCTL_QUERY_USN_JOURNAL failed" }, { "Win32Error", Marshal.GetLastWin32Error() } });
                    return items;
                }
                var jdata = (USN_JOURNAL_DATA_V0)Marshal.PtrToStructure(qOut, typeof(USN_JOURNAL_DATA_V0));
                long startUsn = Math.Max(jdata.FirstUsn, jdata.NextUsn - (1024L * 512L));
                var readReq = new READ_USN_JOURNAL_DATA_V0
                {
                    StartUsn = startUsn,
                    ReasonMask = 0xFFFFFFFF,
                    ReturnOnlyOnClose = 0,
                    Timeout = 0,
                    BytesToWaitFor = 0,
                    UsnJournalID = jdata.UsnJournalID
                };
                int rInSize = Marshal.SizeOf(typeof(READ_USN_JOURNAL_DATA_V0));
                rIn = Marshal.AllocHGlobal(rInSize);
                Marshal.StructureToPtr(readReq, rIn, false);
                int bufSize = 65536;
                rOut = Marshal.AllocHGlobal(bufSize);
                if (DeviceIoControl(hVol, FSCTL_READ_USN_JOURNAL, rIn, rInSize, rOut, bufSize, out bytesRet, IntPtr.Zero) && bytesRet > 8)
                {
                    byte[] buf = new byte[bytesRet];
                    Marshal.Copy(rOut, buf, 0, bytesRet);
                    int offset = 8; // skip next USN
                    while (offset + 60 <= bytesRet && items.Count < maxEntries)
                    {
                        int recLen = BitConverter.ToInt32(buf, offset);
                        if (recLen <= 0 || offset + recLen > bytesRet) break;
                        long usn = BitConverter.ToInt64(buf, offset + 24);
                        long ft = BitConverter.ToInt64(buf, offset + 32);
                        uint reason = BitConverter.ToUInt32(buf, offset + 40);
                        uint attrs = BitConverter.ToUInt32(buf, offset + 52);
                        ushort nameLen = BitConverter.ToUInt16(buf, offset + 56);
                        ushort nameOff = BitConverter.ToUInt16(buf, offset + 58);
                        string fname = "";
                        if (nameLen > 0 && offset + nameOff + nameLen <= bytesRet)
                        {
                            fname = Encoding.Unicode.GetString(buf, offset + nameOff, nameLen);
                        }
                        string ts = "";
                        try { ts = DateTime.FromFileTimeUtc(ft).ToString("o"); } catch { }
                        items.Add(new Dictionary<string, object> {
                            { "Usn", usn },
                            { "TimestampUtc", ts },
                            { "FileName", fname },
                            { "ReasonFlags", "0x" + reason.ToString("X8") },
                            { "Attributes", "0x" + attrs.ToString("X8") }
                        });
                        offset += recLen;
                    }
                }
            }
            finally
            {
                if (qOut != IntPtr.Zero) Marshal.FreeHGlobal(qOut);
                if (rIn != IntPtr.Zero) Marshal.FreeHGlobal(rIn);
                if (rOut != IntPtr.Zero) Marshal.FreeHGlobal(rOut);
                CloseHandle(hVol);
            }
            return items;
        }

        public static List<Dictionary<string, object>> ScanAlternateDataStreams(string rootPath, int maxResults)
        {
            var results = new List<Dictionary<string, object>>();
            if (string.IsNullOrEmpty(rootPath) || !Directory.Exists(rootPath)) return results;
            var stack = new Stack<string>();
            stack.Push(rootPath);
            int visited = 0;
            while (stack.Count > 0 && results.Count < maxResults && visited < 2500)
            {
                string dir = stack.Pop();
                string[] files;
                try { files = Directory.GetFiles(dir); } catch { continue; }
                foreach (string file in files)
                {
                    visited++;
                    if (results.Count >= maxResults || visited >= 2500) break;
                    WIN32_FIND_STREAM_DATA sdata;
                    IntPtr h = FindFirstStreamW(file, 0, out sdata, 0);
                    if (h != INVALID_HANDLE_VALUE)
                    {
                        try
                        {
                            do
                            {
                                string sname = sdata.cStreamName ?? "";
                                if (!string.IsNullOrEmpty(sname) && sname != "::$DATA" && !sname.StartsWith(":Zone.Identifier", StringComparison.OrdinalIgnoreCase))
                                {
                                    results.Add(new Dictionary<string, object> {
                                        { "Path", file },
                                        { "Stream", sname },
                                        { "SizeBytes", sdata.StreamSize }
                                    });
                                }
                            } while (results.Count < maxResults && FindNextStreamW(h, out sdata));
                        }
                        finally { FindClose(h); }
                    }
                }
                try
                {
                    foreach (string sub in Directory.GetDirectories(dir)) stack.Push(sub);
                }
                catch { }
            }
            return results;
        }

        public static List<Dictionary<string, object>> ParsePrefetchDirectory(int maxFiles)
        {
            var list = new List<Dictionary<string, object>>();
            string pfDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "Prefetch");
            if (!Directory.Exists(pfDir)) return list;
            string[] files;
            try { files = Directory.GetFiles(pfDir, "*.pf"); } catch { return list; }
            Array.Sort(files, (a, b) => File.GetLastWriteTimeUtc(b).CompareTo(File.GetLastWriteTimeUtc(a)));
            foreach (string f in files)
            {
                if (list.Count >= maxFiles) break;
                try
                {
                    byte[] raw = File.ReadAllBytes(f);
                    byte[] data = raw;
                    if (raw.Length > 8 && raw[0] == 0x4D && raw[1] == 0x41 && raw[2] == 0x4D && raw[3] == 0x04)
                    {
                        int uncompSize = BitConverter.ToInt32(raw, 4);
                        if (uncompSize > 0 && uncompSize < 16 * 1024 * 1024)
                        {
                            byte[] comp = new byte[raw.Length - 8];
                            Buffer.BlockCopy(raw, 8, comp, 0, comp.Length);
                            byte[] outBuf = new byte[uncompSize];
                            int wsComp, wsFrag;
                            RtlGetCompressionWorkSpaceSize(4, out wsComp, out wsFrag);
                            byte[] ws = new byte[Math.Max(wsComp, 4096)];
                            int finalSz;
                            uint st = RtlDecompressBufferEx(4, outBuf, uncompSize, comp, comp.Length, out finalSz, ws);
                            if (st == 0) data = outBuf;
                        }
                    }
                    string exeName = Path.GetFileName(f);
                    int runCount = 0;
                    string lastRunUtc = File.GetLastWriteTimeUtc(f).ToString("o");
                    if (data.Length >= 220 && data[4] == 0x53 && data[5] == 0x43 && data[6] == 0x43 && data[7] == 0x41)
                    {
                        int ver = BitConverter.ToInt32(data, 0);
                        exeName = Encoding.Unicode.GetString(data, 16, 60).TrimEnd('\0');
                        if (ver >= 30 && data.Length >= 212)
                        {
                            runCount = BitConverter.ToInt32(data, 208);
                            long ft = BitConverter.ToInt64(data, 128);
                            if (ft > 0) { try { lastRunUtc = DateTime.FromFileTimeUtc(ft).ToString("o"); } catch { } }
                        }
                        else if (ver >= 23 && data.Length >= 156)
                        {
                            runCount = BitConverter.ToInt32(data, 152);
                        }
                    }
                    list.Add(new Dictionary<string, object> {
                        { "File", Path.GetFileName(f) },
                        { "Executable", exeName },
                        { "RunCount", runCount },
                        { "LastRunUtc", lastRunUtc },
                        { "SizeBytes", raw.Length }
                    });
                }
                catch { }
            }
            return list;
        }

        public static List<Dictionary<string, object>> ScanProcessMemoryAnomalies()
        {
            var findings = new List<Dictionary<string, object>>();
            var procs = Process.GetProcesses();
            foreach (var p in procs)
            {
                IntPtr hProc = IntPtr.Zero;
                try
                {
                    hProc = OpenProcess(0x0410, false, p.Id); // PROCESS_QUERY_INFORMATION | PROCESS_VM_READ
                    if (hProc == IntPtr.Zero) continue;
                    long addr = 0;
                    long maxAddr = Environment.Is64BitProcess ? 0x7FFFFFFFFFFFL : 0x7FFFFFFFL;
                    int rwxRegions = 0;
                    long rwxBytes = 0;
                    int mbiSize = Marshal.SizeOf(typeof(MEMORY_BASIC_INFORMATION));
                    while (addr < maxAddr)
                    {
                        MEMORY_BASIC_INFORMATION mbi;
                        if (VirtualQueryEx(hProc, new IntPtr(addr), out mbi, new IntPtr(mbiSize)) == IntPtr.Zero) break;
                        // MEM_COMMIT (0x1000) && MEM_PRIVATE (0x20000) && PAGE_EXECUTE_READWRITE (0x40)
                        if (mbi.State == 0x1000 && mbi.Type == 0x20000 && (mbi.Protect == 0x40 || mbi.Protect == 0x80))
                        {
                            var sb = new StringBuilder(512);
                            if (GetMappedFileNameW(hProc, mbi.BaseAddress, sb, 512) == 0)
                            {
                                rwxRegions++;
                                rwxBytes += mbi.RegionSize.ToInt64();
                            }
                        }
                        long next = mbi.BaseAddress.ToInt64() + Math.Max(4096L, mbi.RegionSize.ToInt64());
                        if (next <= addr) break;
                        addr = next;
                    }
                    if (rwxRegions > 0)
                    {
                        findings.Add(new Dictionary<string, object> {
                            { "Pid", p.Id },
                            { "Name", p.ProcessName },
                            { "UnbackedRwxRegions", rwxRegions },
                            { "TotalRwxBytes", rwxBytes }
                        });
                    }
                }
                catch { }
                finally
                {
                    if (hProc != IntPtr.Zero) CloseHandle(hProc);
                    p.Dispose();
                }
            }
            return findings;
        }

        public static List<Dictionary<string, object>> ProbeLockedHandles(string filePath)
        {
            var holders = new List<Dictionary<string, object>>();
            if (string.IsNullOrEmpty(filePath)) return holders;
            uint handle = 0;
            string key = Guid.NewGuid().ToString("N");
            if (RmStartSession(out handle, 0, key) != 0) return holders;
            try
            {
                string[] files = new[] { filePath };
                if (RmRegisterResources(handle, 1, files, 0, null, 0, null) != 0) return holders;
                uint needed = 0, count = 0, reasons = 0;
                int res = RmGetList(handle, out needed, ref count, null, ref reasons);
                if (res == 234 && needed > 0) // ERROR_MORE_DATA
                {
                    var infos = new RM_PROCESS_INFO[needed];
                    count = needed;
                    if (RmGetList(handle, out needed, ref count, infos, ref reasons) == 0)
                    {
                        for (int i = 0; i < count; i++)
                        {
                            holders.Add(new Dictionary<string, object> {
                                { "Pid", infos[i].Process.dwProcessId },
                                { "AppName", infos[i].strAppName },
                                { "ServiceName", infos[i].strServiceShortName },
                                { "Restartable", infos[i].bRestartable }
                            });
                        }
                    }
                }
            }
            finally { RmEndSession(handle); }
            return holders;
        }

        public static Dictionary<string, object> GetLiveEtwTelemetrySnapshot()
        {
            uint count = 0;
            uint st = QueryAllTracesW(new IntPtr[64], 64, out count);
            return new Dictionary<string, object> {
                { "ActiveTraceSessions", (int)count },
                { "QueryStatus", st },
                { "TimestampUtc", DateTime.UtcNow.ToString("o") }
            };
        }
    }

}