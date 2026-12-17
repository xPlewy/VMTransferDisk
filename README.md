# VM Transfer Disk

**Copy files into a Hyper-V VM, or out of it, without network access.**
A virtual USB stick for Hyper-V: the tool creates a temporary VHDX, copies your files onto it and attaches it to the VM. Or it attaches an empty disk, you copy files onto it inside the VM, and the tool copies them to the host. Afterwards it detaches the disk and deletes the VHDX.

**English** | [Deutsch](README.de.md)

![User interface (mockup)](docs/gui-mockup.png)

Useful when a VM cannot get files the usual ways:

- the VM has **no network adapter** or is on an isolated / air-gapped network
- **Enhanced Session Mode** (clipboard, drive redirection) is not available, e.g. on Windows Server guests, Linux guests or over plain RDP to the host
- `Copy-VMFile` is not an option because the **Guest Service Interface** is disabled or you need to copy files **out of** the VM as well

No manual steps in Disk Management on the host, no PowerShell one-liners: pick the VM, drag the files in, click a button.

## Download

The ready-to-use `VmTransferDisk.exe` is on the **[Releases](../../releases)** page. It is a single file with no dependencies.

Download it directly with PowerShell, without a Windows SmartScreen warning:

```powershell
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
Invoke-WebRequest https://github.com/xPlewy/VMTransferDisk/releases/latest/download/VmTransferDisk.exe -OutFile VmTransferDisk.exe
```

## Requirements

- Run it on the **Hyper-V host** itself, with administrator rights (the EXE asks for them)
- Hyper-V PowerShell module (normally installed together with the Hyper-V role). If it is missing, the program offers to install it with one click or to continue in **fallback mode via WMI** (works without the module, but is less tested)
- Windows Server with Desktop Experience or Windows 10/11 (the GUI does not run on **Server Core**, use `VmTransferDisk.ps1` there)
- Windows PowerShell 5.1 (always present from Windows Server 2016 on)

The user interface is in **English or German**. It follows the Windows display language; the **DE | EN** switch in the header changes it and remembers the choice.

## Usage

**Copy data into the VM**

1. Select the VM, choose **Copy data into the VM**
2. Add folders or files (buttons or drag & drop)
3. Click **Create VHDX & attach**
4. **Inside the VM:** Windows Server brings new disks up offline. Open `diskmgmt.msc`, right-click the new disk > **Online**. No restart needed.
5. When you are done: **Detach from VM**. The tool deletes the VHDX.

**Get data out of the VM**

1. Select the VM, choose **Get data out of the VM (empty disk)** and set the size
2. Click **Create empty VHDX & attach**
3. **Inside the VM:** bring the disk online (see above) and copy the data onto it
4. On the right, tick **Afterwards copy the contents back to**, pick a folder on the host, click **Detach from VM**. The tool copies the data to the host and deletes the VHDX.

Close all files on the drive inside the VM before detaching.

**Direct from the VM to the host (no disk)**

Files go straight from the VM to a folder on the host over Hyper-V sockets (VMBus), without network, without a disk and without Disk Management.

1. **On the host:** select the VM, open the tab **Direct from the VM (no disk)**, choose the target folder, click **Start receiving**
2. **Inside the VM:** copy `VmTransferDisk.exe` into the VM (e.g. with the transfer disk) and start it. Without Hyper-V it opens the **guest window** automatically.
3. Add files or folders, optionally a subfolder, click **Send to host**. The files arrive in the target folder on the host right away.

Requires Windows Server 2016 / Windows 10 or newer on the host and in the VM. For security, the VM can only write into the target folder chosen on the host, and only while receiving is running. Connections from other VMs are rejected. For Linux VMs, use the transfer disk.

## Command line

```powershell
# Copy data into the VM
.\VmTransferDisk.ps1 -VMName SRV01 -Source D:\Install\Patches, D:\Tools\setup.exe

# Detach and delete the VHDX
.\VmTransferDisk.ps1 -VMName SRV01 -Detach

# Get data out of the VM: attach an empty 20 GB disk, copy the data onto it inside the VM, then
.\VmTransferDisk.ps1 -VMName SRV01 -SizeGB 20
.\VmTransferDisk.ps1 -VMName SRV01 -Detach -CopyBackTo D:\FromVM
```

More parameters: `-SizeGB` (otherwise automatic), `-Label`, `-VhdxPath`, `-KeepFile`, `-UseWmi`, `-Language de|en`.

Without the Hyper-V module the script switches to fallback mode via WMI automatically. `-UseWmi` forces the fallback mode, e.g. for testing (`VmTransferDisk.exe -UseWmi` for the GUI). `-Language` overrides the display language (`VmTransferDisk.exe -Language en`).

## Files

| File | Purpose |
|---|---|
| `VmTransferDisk.ps1` | Core logic, also usable from the command line |
| `VmTransferDiskGui.ps1` | User interface (WPF) |
| `HyperVBackend.psm1` | Hyper-V access: Hyper-V module or fallback mode via WMI |
| `DirectTransfer.psm1` | Direct transfer VM → host over Hyper-V sockets |
| `Localization.psm1` | All texts in English and German |
| `Build.ps1` | Builds `VmTransferDisk.exe` (PS2EXE, including the icon) |
| `icon.ico` | Program icon |
| `tests/Test-Ui.ps1` | UI smoke test, run by GitHub Actions after every build (no release if it fails) |
| `tests/Test-CopyBack.ps1` | Copy-back test with a real VHDX, also run after every build |
| `tests/Test-Direct.ps1` | Direct transfer test (path checks, protocol, real Hyper-V socket over loopback) |

## Build it yourself

```powershell
powershell -ExecutionPolicy Bypass -File .\Build.ps1 -Version v1.1.0
```

## Publishing a new version

GitHub Actions builds the EXE automatically:

- **Push to `main`:** the EXE is built and available under "Artifacts" of the run (for testing).
- **New version:** raise the version number in the file `VERSION` (e.g. `1.1.0`) and push to `main`. If there is no release for this version yet, the EXE is built with this version number and the release `v1.1.0` is created automatically.

A release created by hand also gets the EXE attached automatically.

## Notes

- EXE files built with PS2EXE are sometimes falsely flagged by antivirus software.
- **"Windows protected your PC" (SmartScreen):** appears for EXE files from the internet that are not digitally signed. To avoid it:
  - Before the first start: right-click the EXE > Properties > tick **Unblock** > OK. Or with PowerShell: `Unblock-File .\VmTransferDisk.exe`
  - Download the EXE with PowerShell (command above under "Download") or distribute it via a network share. Then it has no internet mark and the warning does not appear at all.
  - Permanently for every download only with a code signing certificate (paid).
- In a Hyper-V cluster the tool only shows the VMs of the node it runs on.

## License

[MIT](LICENSE) © xPlewy
