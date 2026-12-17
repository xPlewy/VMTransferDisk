<#
    Direct transfer VM -> host without network and without a disk, over Hyper-V sockets (VMBus).

    Host:  Start-DirectReceiver  listens for the selected VM and writes the files into ONE target folder
           chosen on the host. Every incoming path is checked (no "..", no drive letters, no absolute
           paths), so a VM can never write outside that folder. It only runs while the user started it.
    Guest: Start-DirectSender    connects to the host (HV_GUID_PARENT) and sends files and folders.

    Protocol (one connection = one batch):
      "VMTD0001", then per file: byte 1, string relative path ('/' separated), int64 size, data;
      end: byte 0. The host answers: byte 1, int32 number of files.
    Progress and errors are queued as events (string[]: key, args) for the GUI; texts come from T.
#>

$script:ServiceId = [guid]'8f3e9b2a-6c41-4d7e-a5b2-1f0c9d3e7a64'

if (-not ('VmTransferDisk.TransferProtocol' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading;

namespace VmTransferDisk
{
    // SOCKADDR_HV: family (2 bytes), reserved (2), VmId (16), ServiceId (16)
    public class HvEndPoint : EndPoint
    {
        public const AddressFamily HvFamily = (AddressFamily)34;
        public static readonly Guid Wildcard = Guid.Empty;
        public static readonly Guid Parent   = new Guid("a42e7cda-d03f-480c-9cc2-a4de20abb878");
        public static readonly Guid Loopback = new Guid("e0e16197-dd56-4a10-9195-5ee7a155a838");

        public Guid VmId;
        public Guid ServiceId;

        public HvEndPoint(Guid vmId, Guid serviceId) { VmId = vmId; ServiceId = serviceId; }

        public override AddressFamily AddressFamily { get { return HvFamily; } }

        public override SocketAddress Serialize()
        {
            SocketAddress sa = new SocketAddress(HvFamily, 36);
            byte[] vm = VmId.ToByteArray();
            byte[] svc = ServiceId.ToByteArray();
            for (int i = 0; i < 16; i++) { sa[4 + i] = vm[i]; sa[20 + i] = svc[i]; }
            return sa;
        }

        public override EndPoint Create(SocketAddress sa)
        {
            byte[] vm = new byte[16];
            byte[] svc = new byte[16];
            for (int i = 0; i < 16; i++) { vm[i] = sa[4 + i]; svc[i] = sa[20 + i]; }
            return new HvEndPoint(new Guid(vm), new Guid(svc));
        }

        public override string ToString() { return VmId.ToString() + ":" + ServiceId.ToString(); }
    }

    public static class HvSocket
    {
        public static Socket Create()
        {
            Socket s = new Socket(HvEndPoint.HvFamily, SocketType.Stream, (ProtocolType)1);   // HV_PROTOCOL_RAW
            return s;
        }
    }

    public static class TransferProtocol
    {
        static readonly byte[] Magic = Encoding.ASCII.GetBytes("VMTD0001");
        const int BufSize = 1 << 20;
        static readonly string[] Reserved = { "CON", "PRN", "AUX", "NUL",
            "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9",
            "LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9" };
        static readonly string[] SkipDirs = { "System Volume Information", "$RECYCLE.BIN" };

        public static string FormatSize(long bytes)
        {
            string[] units = { "B", "KB", "MB", "GB", "TB" };
            double v = bytes; int u = 0;
            while (v >= 1024 && u < units.Length - 1) { v /= 1024; u++; }
            return v.ToString(u == 0 ? "0" : "0.0", CultureInfo.InvariantCulture) + " " + units[u];
        }

        static string Join(string a, string b) { return string.IsNullOrEmpty(a) ? b : a + "/" + b; }

        // Files to send: [full path, relative path]. Folders are sent with their name as top folder.
        public static List<string[]> CollectFiles(string[] paths, string subFolder, ConcurrentQueue<string[]> ev)
        {
            List<string[]> list = new List<string[]>();
            string prefix = (subFolder ?? "").Trim().Replace('\\', '/').Trim('/');
            foreach (string p in paths)
            {
                if (File.Exists(p))
                {
                    list.Add(new string[] { Path.GetFullPath(p), Join(prefix, Path.GetFileName(p)) });
                }
                else if (Directory.Exists(p))
                {
                    string dir = Path.GetFullPath(p).TrimEnd('\\', '/');
                    string name = Path.GetFileName(dir);
                    if (string.IsNullOrEmpty(name)) name = "Root_" + dir.Replace(":", "").Replace("\\", "").Replace("/", "");
                    Walk(dir, Join(prefix, name), list, ev);
                }
                else
                {
                    throw new FileNotFoundException("Not found: " + p, p);
                }
            }
            return list;
        }

        static void Walk(string dir, string rel, List<string[]> list, ConcurrentQueue<string[]> ev)
        {
            string[] files, dirs;
            try { files = Directory.GetFiles(dir); dirs = Directory.GetDirectories(dir); }
            catch (Exception ex) { ev.Enqueue(new string[] { "Send.Skipped", dir, ex.Message }); return; }
            foreach (string f in files) list.Add(new string[] { f, Join(rel, Path.GetFileName(f)) });
            foreach (string d in dirs)
            {
                string n = Path.GetFileName(d);
                if (Array.IndexOf(SkipDirs, n) >= 0) continue;
                Walk(d, Join(rel, n), list, ev);
            }
        }

        // Full target path for a relative path from the VM. Throws if it would leave the root folder.
        public static string SafeTarget(string root, string rel)
        {
            if (string.IsNullOrEmpty(rel)) throw new InvalidDataException("Empty file name.");
            string[] parts = rel.Split('/', '\\');
            char[] bad = Path.GetInvalidFileNameChars();
            foreach (string part in parts)
            {
                string upper = part.ToUpperInvariant();
                int dot = upper.IndexOf('.');
                string stem = dot >= 0 ? upper.Substring(0, dot) : upper;
                if (part.Length == 0 || part == "." || part == ".." || part.IndexOfAny(bad) >= 0 || part.IndexOf(':') >= 0 ||
                    part.EndsWith(" ") || part.EndsWith(".") || Array.IndexOf(Reserved, stem) >= 0)
                {
                    throw new InvalidDataException("Invalid path from the VM: " + rel);
                }
            }
            string sep = Path.DirectorySeparatorChar.ToString();
            string rootFull = Path.GetFullPath(root).TrimEnd(Path.DirectorySeparatorChar) + sep;
            string full = Path.GetFullPath(Path.Combine(rootFull, string.Join(sep, parts)));
            if (!full.StartsWith(rootFull, StringComparison.OrdinalIgnoreCase))
                throw new InvalidDataException("Invalid path from the VM: " + rel);
            return full;
        }

        // "file.txt" exists -> "file (2).txt", "file (3).txt", ...
        public static string Unique(string path)
        {
            if (!File.Exists(path) && !Directory.Exists(path)) return path;
            string dir = Path.GetDirectoryName(path);
            string name = Path.GetFileNameWithoutExtension(path);
            string ext = Path.GetExtension(path);
            for (int n = 2; ; n++)
            {
                string p = Path.Combine(dir, name + " (" + n + ")" + ext);
                if (!File.Exists(p) && !Directory.Exists(p)) return p;
            }
        }

        static bool Same(byte[] a, byte[] b)
        {
            if (a == null || a.Length != b.Length) return false;
            for (int i = 0; i < a.Length; i++) if (a[i] != b[i]) return false;
            return true;
        }

        public static int Receive(Stream s, string root, ConcurrentQueue<string[]> ev) { return Receive(s, s, root, ev); }

        // input: data from the VM, output: confirmation back to the VM (the same socket stream in practice)
        public static int Receive(Stream s, Stream output, string root, ConcurrentQueue<string[]> ev)
        {
            BinaryReader br = new BinaryReader(s, Encoding.UTF8, true);
            BinaryWriter bw = new BinaryWriter(output, Encoding.UTF8, true);
            if (!Same(br.ReadBytes(Magic.Length), Magic)) throw new InvalidDataException("Unknown sender.");
            Directory.CreateDirectory(root);
            byte[] buf = new byte[BufSize];
            int count = 0; long total = 0;
            while (true)
            {
                byte type = br.ReadByte();
                if (type == 0) break;
                if (type != 1) throw new InvalidDataException("Protocol error.");
                string rel = br.ReadString();
                long size = br.ReadInt64();
                if (size < 0) throw new InvalidDataException("Protocol error.");
                string target = Unique(SafeTarget(root, rel));
                Directory.CreateDirectory(Path.GetDirectoryName(target));
                bool ok = false;
                try
                {
                    using (FileStream fs = new FileStream(target, FileMode.CreateNew, FileAccess.Write))
                    {
                        long left = size;
                        while (left > 0)
                        {
                            int n = s.Read(buf, 0, (int)Math.Min(buf.Length, left));
                            if (n <= 0) throw new EndOfStreamException("Connection closed during " + rel);
                            fs.Write(buf, 0, n);
                            left -= n;
                        }
                    }
                    ok = true;
                }
                finally
                {
                    if (!ok) { try { File.Delete(target); } catch { } }
                }
                count++; total += size;
                ev.Enqueue(new string[] { "Recv.File", target, FormatSize(size) });
            }
            bw.Write((byte)1);
            bw.Write(count);
            bw.Flush();
            ev.Enqueue(new string[] { "Recv.Done", count.ToString(CultureInfo.InvariantCulture), FormatSize(total) });
            return count;
        }

        public static int Send(Stream s, List<string[]> files, ConcurrentQueue<string[]> ev) { return Send(s, s, files, ev); }

        // s: data to the host, input: confirmation from the host (the same socket stream in practice)
        public static int Send(Stream s, Stream input, List<string[]> files, ConcurrentQueue<string[]> ev)
        {
            BinaryWriter bw = new BinaryWriter(s, Encoding.UTF8, true);
            BinaryReader br = new BinaryReader(input, Encoding.UTF8, true);
            bw.Write(Magic);
            byte[] buf = new byte[BufSize];
            foreach (string[] f in files)
            {
                FileStream fs;
                try { fs = new FileStream(f[0], FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete); }
                catch (Exception ex) { ev.Enqueue(new string[] { "Send.Skipped", f[0], ex.Message }); continue; }
                using (fs)
                {
                    long len = fs.Length;
                    bw.Write((byte)1);
                    bw.Write(f[1]);
                    bw.Write(len);
                    bw.Flush();
                    long left = len;
                    while (left > 0)
                    {
                        int n = fs.Read(buf, 0, (int)Math.Min(buf.Length, left));
                        if (n <= 0) throw new EndOfStreamException("File got shorter while sending: " + f[0]);
                        s.Write(buf, 0, n);
                        left -= n;
                    }
                    ev.Enqueue(new string[] { "Send.File", f[1], FormatSize(len) });
                }
            }
            bw.Write((byte)0);
            bw.Flush();
            s.Flush();
            if (br.ReadByte() != 1) throw new InvalidDataException("The host did not confirm the transfer.");
            int count = br.ReadInt32();
            ev.Enqueue(new string[] { "Send.Done", count.ToString(CultureInfo.InvariantCulture) });
            return count;
        }
    }

    // Host side: accepts connections from one VM (or any, with Guid.Empty) until Stop()
    public class HvReceiver
    {
        public readonly ConcurrentQueue<string[]> Events = new ConcurrentQueue<string[]>();
        Socket listener;
        Thread thread;
        volatile bool stopping;
        string root;
        Guid allowedVm;

        public bool IsRunning { get { return thread != null && thread.IsAlive; } }

        public void Start(Guid serviceId, Guid allowedVmId, string targetFolder)
        {
            root = targetFolder;
            allowedVm = allowedVmId;
            Directory.CreateDirectory(root);
            listener = HvSocket.Create();
            listener.Bind(new HvEndPoint(HvEndPoint.Wildcard, serviceId));
            listener.Listen(2);
            thread = new Thread(Loop);
            thread.IsBackground = true;
            thread.Start();
        }

        public void Stop()
        {
            stopping = true;
            try { listener.Close(); } catch { }
        }

        void Loop()
        {
            while (!stopping)
            {
                Socket c;
                try { c = listener.Accept(); }
                catch (Exception ex)
                {
                    if (!stopping) Events.Enqueue(new string[] { "Recv.Failed", ex.Message });
                    return;
                }
                try
                {
                    HvEndPoint remote = c.RemoteEndPoint as HvEndPoint;
                    if (remote == null || (allowedVm != Guid.Empty && remote.VmId != allowedVm))
                    {
                        Events.Enqueue(new string[] { "Recv.Rejected", remote == null ? "?" : remote.VmId.ToString() });
                        continue;
                    }
                    Events.Enqueue(new string[] { "Recv.Connected" });
                    c.ReceiveTimeout = 120000;
                    c.SendTimeout = 120000;
                    using (NetworkStream ns = new NetworkStream(c, false)) { TransferProtocol.Receive(ns, root, Events); }
                }
                catch (Exception ex)
                {
                    Events.Enqueue(new string[] { "Recv.Error", ex.Message });
                }
                finally
                {
                    try { c.Close(); } catch { }
                }
            }
        }
    }

    // Guest side: sends one batch to the host in a background thread
    public class HvSender
    {
        public readonly ConcurrentQueue<string[]> Events = new ConcurrentQueue<string[]>();
        public volatile bool Done;
        public volatile bool Success;
        Thread thread;

        public void Start(Guid targetVmId, Guid serviceId, string[] paths, string subFolder)
        {
            thread = new Thread(delegate () { Run(targetVmId, serviceId, paths, subFolder); });
            thread.IsBackground = true;
            thread.Start();
        }

        void Run(Guid targetVmId, Guid serviceId, string[] paths, string subFolder)
        {
            try
            {
                List<string[]> files = TransferProtocol.CollectFiles(paths, subFolder, Events);
                Events.Enqueue(new string[] { "Send.Start", files.Count.ToString(CultureInfo.InvariantCulture) });
                using (Socket s = HvSocket.Create())
                {
                    // HVSOCKET_CONNECT_TIMEOUT (level HV_PROTOCOL_RAW, option 1): fail fast if the host is not receiving
                    try { s.SetSocketOption((SocketOptionLevel)1, (SocketOptionName)1, 10000); } catch { }
                    try { s.Connect(new HvEndPoint(targetVmId, serviceId)); }
                    catch (SocketException ex) { Events.Enqueue(new string[] { "Send.NoHost", ex.Message }); return; }
                    s.SendTimeout = 120000;
                    s.ReceiveTimeout = 120000;
                    using (NetworkStream ns = new NetworkStream(s, false)) { TransferProtocol.Send(ns, files, Events); }
                }
                Success = true;
            }
            catch (Exception ex)
            {
                Events.Enqueue(new string[] { "Send.Error", ex.Message });
            }
            finally
            {
                Done = true;
            }
        }
    }
}
'@
}

# Hyper-V needs the service GUID registered on the host before a VM can connect to it
function Register-DirectTransferService {
    $key = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Virtualization\GuestCommunicationServices\{$script:ServiceId}"
    if (-not (Test-Path $key)) {
        New-Item -Path $key -Force | Out-Null
        New-ItemProperty -Path $key -Name ElementName -Value 'VM Transfer Disk' -PropertyType String -Force | Out-Null
    }
}

# Host: start receiving from one VM into a target folder (returns the receiver, call .Stop() to end)
function Start-DirectReceiver([guid]$VmId, [string]$TargetFolder) {
    Register-DirectTransferService
    $r = New-Object VmTransferDisk.HvReceiver
    $r.Start($script:ServiceId, $VmId, $TargetFolder)
    $r
}

# Guest: send files/folders to the host (returns the sender, check .Done / .Success)
# -TargetVmId is only for tests (loopback); normally the parent partition = the host
function Start-DirectSender([string[]]$Paths, [string]$SubFolder = '', [guid]$TargetVmId = [VmTransferDisk.HvEndPoint]::Parent) {
    $s = New-Object VmTransferDisk.HvSender
    $s.Start($TargetVmId, $script:ServiceId, $Paths, $SubFolder)
    $s
}

# Does this machine run Hyper-V (host)? The Hyper-V management service is the criterion:
# the PowerShell module alone can also be installed inside a VM (management tools).
function Test-HyperVHost {
    [bool](Get-Service vmms -ErrorAction SilentlyContinue)
}

# Is this machine a Hyper-V VM?
function Test-HyperVGuest {
    if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Virtual Machine\Guest\Parameters') { return $true }
    try {
        $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
        return ($cs.Manufacturer -eq 'Microsoft Corporation' -and $cs.Model -eq 'Virtual Machine')
    } catch { return $false }
}

# Host and VM name as Hyper-V reports them to the VM (data exchange service), if available
function Get-HyperVGuestInfo {
    $p = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Virtual Machine\Guest\Parameters' -ErrorAction SilentlyContinue
    [pscustomobject]@{
        HostName = if ($p -and $p.HostName) { $p.HostName } else { '?' }
        VmName   = if ($p -and $p.VirtualMachineName) { $p.VirtualMachineName } else { $env:COMPUTERNAME }
    }
}

Export-ModuleMember -Function Register-DirectTransferService, Start-DirectReceiver, Start-DirectSender,
    Test-HyperVHost, Test-HyperVGuest, Get-HyperVGuestInfo
