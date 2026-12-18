# VM Transfer Disk

**Copy files into a Hyper-V VM and out of it again, without network access.**
A virtual USB stick for Hyper-V. Both directions work:

- **Host → VM:** the tool creates a temporary VHDX, copies your files onto it and attaches it to the VM.
- **VM → host:** inside the VM you copy files onto the attached disk. When detaching, the tool copies them into a folder **Transfer** on the host.

Afterwards it detaches the disk and deletes the VHDX (or keeps it, if you like). See [Usage](#usage).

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

1. Select the VM. The VHDX file is suggested automatically; the **…** button picks another location.
2. Add folders or files (buttons or drag & drop)
3. Click **Create VHDX & attach**. The size is calculated automatically; untick **Automatic size** to enter it in GB.
4. **Inside the VM:** Windows Server brings new disks up offline. Open `diskmgmt.msc`, right-click the new disk > **Online**. No restart needed.
5. When you are done: **Detach from VM**. The tool deletes the VHDX, unless **Keep VHDX file** is ticked.

Close all files on the drive inside the VM before detaching.

**Get data out of the VM:** attach a disk as above (e.g. with an empty folder, untick **Automatic size** and enter the size you need). Inside the VM, copy the data onto the disk. Then tick **Afterwards copy the contents back to**, choose a folder on the host and click **Detach from VM**. The tool copies the contents into a new folder **Transfer** in the chosen folder (`Transfer (2)`, … if it already exists).

**Keep VHDX file:** the VHDX stays on the host after detaching. The next transfer to the same VM automatically uses a new file name (`Transfer_<VM>_2.vhdx`, …). To get the contents of a kept VHDX later or to delete it, choose it with **…** and click **Detach from VM**.

## Command line

```powershell
# Copy data into the VM
.\VmTransferDisk.ps1 -VMName SRV01 -Source D:\Install\Patches, D:\Tools\setup.exe

# Detach and delete the VHDX
.\VmTransferDisk.ps1 -VMName SRV01 -Detach

# Detach and copy the contents back (into D:\FromVM\Transfer)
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
| `Localization.psm1` | All texts in English and German |
| `Build.ps1` | Builds `VmTransferDisk.exe` (PS2EXE, including the icon) |
| `icon.ico` | Program icon |
| `tests/Test-Ui.ps1` | UI smoke test, run by GitHub Actions after every build (no release if it fails) |
| `tests/Test-CopyBack.ps1` | Copy-back test with a real VHDX, also run after every build |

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
