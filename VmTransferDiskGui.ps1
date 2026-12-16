<#
    VM Transfer Disk – GUI
    Oberfläche für VmTransferDisk.ps1 ("virtueller USB-Stick" für Hyper-V-VMs).

    Direkt starten:  Rechtsklick > "Mit PowerShell ausführen" (fordert Adminrechte an)
    Als EXE bauen:   .\Build.ps1
#>

# Beim EXE-Build wird hier der Inhalt von VmTransferDisk.ps1 eingebettet (siehe Build.ps1)
# <<CORE-EMBED>>
if (-not $CoreScript) { $CoreScript = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'VmTransferDisk.ps1'), [Text.Encoding]::UTF8) }
$CoreScript = $CoreScript.TrimStart([char]0xFEFF)

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

# ---------------------------------------------------------------- Admin / Hyper-V prüfen
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    if ($PSCommandPath) {
        Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`""
    } else {
        [Windows.MessageBox]::Show('Bitte als Administrator starten.', 'VM Transfer Disk', 'OK', 'Warning') | Out-Null
    }
    return
}
if (-not (Get-Command Get-VM -ErrorAction SilentlyContinue)) {
    [Windows.MessageBox]::Show(
        "Das Hyper-V-PowerShell-Modul ist nicht installiert.`n`n" +
        "Nachinstallieren (PowerShell als Administrator):`n`n" +
        "  Windows Server:`n" +
        "  Install-WindowsFeature RSAT-Hyper-V-Tools`n`n" +
        "  Windows 10/11:`n" +
        "  Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-Management-PowerShell`n`n" +
        "Das Programm muss direkt auf dem Hyper-V-Host laufen.",
        'VM Transfer Disk', 'OK', 'Error') | Out-Null
    return
}

# ---------------------------------------------------------------- Oberfläche
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="VM Transfer Disk" Width="980" Height="760" MinWidth="820" MinHeight="620"
        WindowStartupLocation="CenterScreen" Background="#F1F5F9"
        FontFamily="Segoe UI" FontSize="13" Foreground="#0F172A">
  <Window.Resources>
    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="White"/>
      <Setter Property="CornerRadius" Value="10"/>
      <Setter Property="Padding" Value="18"/>
      <Setter Property="BorderBrush" Value="#E2E8F0"/>
      <Setter Property="BorderThickness" Value="1"/>
    </Style>
    <Style x:Key="CardTitle" TargetType="TextBlock">
      <Setter Property="FontSize" Value="15"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Margin" Value="0,0,0,12"/>
    </Style>
    <Style x:Key="Hint" TargetType="TextBlock">
      <Setter Property="Foreground" Value="#64748B"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Padding" Value="6,5"/>
      <Setter Property="BorderBrush" Value="#CBD5E1"/>
      <Setter Property="VerticalContentAlignment" Value="Center"/>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="VerticalContentAlignment" Value="Center"/>
      <Setter Property="Margin" Value="0,4"/>
    </Style>
    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Background" Value="#E2E8F0"/>
      <Setter Property="Foreground" Value="#0F172A"/>
      <Setter Property="Padding" Value="14,7"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="6" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="bd" Property="Opacity" Value="0.7"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="bd" Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Primary" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="#2563EB"/>
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="18,10"/>
    </Style>
    <Style x:Key="Danger" TargetType="Button" BasedOn="{StaticResource Primary}">
      <Setter Property="Background" Value="#DC2626"/>
    </Style>
  </Window.Resources>

  <Grid>
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
    </Grid.RowDefinitions>

    <!-- Header -->
    <Border Grid.Row="0" Padding="24,18">
      <Border.Background>
        <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
          <GradientStop Color="#1E3A8A" Offset="0"/>
          <GradientStop Color="#2563EB" Offset="1"/>
        </LinearGradientBrush>
      </Border.Background>
      <StackPanel Orientation="Horizontal">
        <TextBlock Text="&#xE88E;" FontFamily="Segoe MDL2 Assets" FontSize="30" Foreground="White" VerticalAlignment="Center" Margin="0,0,14,0"/>
        <StackPanel>
          <TextBlock Text="VM Transfer Disk" FontSize="22" FontWeight="Bold" Foreground="White"/>
          <TextBlock Text="Virtueller USB-Stick für Hyper-V – Daten per temporärer VHDX in eine VM bringen" Foreground="#BFDBFE"/>
        </StackPanel>
      </StackPanel>
    </Border>

    <Grid Grid.Row="1" Margin="16">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="190"/>
      </Grid.RowDefinitions>

      <!-- VM-Auswahl -->
      <Border Grid.Row="0" Style="{StaticResource Card}" Margin="0,0,0,12">
        <Grid>
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="*"/>
          </Grid.ColumnDefinitions>
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
          </Grid.RowDefinitions>

          <TextBlock Grid.Row="0" Grid.Column="0" Text="Virtuelle Maschine" VerticalAlignment="Center" FontWeight="SemiBold" Margin="0,0,16,0"/>
          <StackPanel Grid.Row="0" Grid.Column="1" Orientation="Horizontal">
            <ComboBox Name="CmbVm" Width="320" Padding="8,6"/>
            <Border Name="BadgeState" CornerRadius="10" Padding="10,3" Margin="10,0,0,0" VerticalAlignment="Center" Background="#E2E8F0">
              <TextBlock Name="TxtState" FontSize="12" FontWeight="SemiBold"/>
            </Border>
            <Button Name="BtnRefresh" Style="{StaticResource Btn}" Margin="10,0,0,0" ToolTip="VM-Liste aktualisieren">
              <TextBlock Text="&#xE72C;" FontFamily="Segoe MDL2 Assets"/>
            </Button>
          </StackPanel>

          <TextBlock Grid.Row="1" Grid.Column="0" Text="VHDX-Datei" VerticalAlignment="Center" FontWeight="SemiBold" Margin="0,12,16,0"/>
          <TextBox Grid.Row="1" Grid.Column="1" Name="TxtPath" Margin="0,12,0,0"/>

          <StackPanel Grid.Row="2" Grid.Column="1" Orientation="Horizontal" Margin="0,10,0,0">
            <Ellipse Name="DotStatus" Width="10" Height="10" Fill="#94A3B8" VerticalAlignment="Center" Margin="0,0,8,0"/>
            <TextBlock Name="TxtStatus" Foreground="#475569"/>
          </StackPanel>
        </Grid>
      </Border>

      <!-- Aktionen -->
      <Grid Grid.Row="1" Margin="0,0,0,12">
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="3*"/>
          <ColumnDefinition Width="12"/>
          <ColumnDefinition Width="2*"/>
        </Grid.ColumnDefinitions>

        <!-- Anhängen -->
        <Border Grid.Column="0" Style="{StaticResource Card}">
          <DockPanel>
            <TextBlock DockPanel.Dock="Top" Text="1  Daten zur VM übertragen" Style="{StaticResource CardTitle}"/>

            <Button DockPanel.Dock="Bottom" Name="BtnAttach" Style="{StaticResource Primary}" HorizontalAlignment="Right"
                    Margin="0,12,0,0" Content="VHDX erstellen &amp; anhängen"/>

            <StackPanel DockPanel.Dock="Bottom" Orientation="Horizontal" Margin="0,12,0,0">
              <TextBlock Text="Label" VerticalAlignment="Center" Margin="0,0,8,0"/>
              <TextBox Name="TxtLabel" Text="TRANSFER" Width="120"/>
              <CheckBox Name="ChkAutoSize" Content="Größe automatisch, sonst GB:" IsChecked="True" Margin="16,0,8,0"/>
              <TextBox Name="TxtSize" Text="10" Width="60" IsEnabled="False"/>
            </StackPanel>

            <StackPanel DockPanel.Dock="Bottom" Orientation="Horizontal" Margin="0,10,0,0">
              <Button Name="BtnAddFolder" Style="{StaticResource Btn}" Content="+ Ordner"/>
              <Button Name="BtnAddFiles" Style="{StaticResource Btn}" Content="+ Dateien" Margin="8,0,0,0"/>
              <Button Name="BtnRemove" Style="{StaticResource Btn}" Content="Entfernen" Margin="8,0,0,0"/>
              <TextBlock Style="{StaticResource Hint}" Text="…oder per Drag &amp; Drop hineinziehen" VerticalAlignment="Center" Margin="12,0,0,0"/>
            </StackPanel>

            <ListBox Name="LstSources" AllowDrop="True" SelectionMode="Extended" BorderBrush="#CBD5E1" Padding="4"/>
          </DockPanel>
        </Border>

        <!-- Abhängen -->
        <Border Grid.Column="2" Style="{StaticResource Card}">
          <DockPanel>
            <TextBlock DockPanel.Dock="Top" Text="2  Abhängen &amp; aufräumen" Style="{StaticResource CardTitle}"/>
            <Button DockPanel.Dock="Bottom" Name="BtnDetach" Style="{StaticResource Danger}" Content="Von VM abhängen" HorizontalAlignment="Right" Margin="0,12,0,0"/>
            <StackPanel>
              <TextBlock Style="{StaticResource Hint}" Margin="0,0,0,12"
                         Text="Vorher in der VM alle Dateien auf dem Laufwerk schließen (am besten Disk in der Datenträgerverwaltung offline nehmen)."/>
              <CheckBox Name="ChkCopyBack" Content="Inhalt danach zurückkopieren nach:"/>
              <DockPanel Margin="0,4,0,8">
                <Button DockPanel.Dock="Right" Name="BtnBrowseBack" Style="{StaticResource Btn}" Content="…" Margin="6,0,0,0" IsEnabled="False"/>
                <TextBox Name="TxtCopyBack" IsEnabled="False"/>
              </DockPanel>
              <CheckBox Name="ChkKeep" Content="VHDX-Datei behalten (nicht löschen)"/>
            </StackPanel>
          </DockPanel>
        </Border>
      </Grid>

      <!-- Log -->
      <Border Grid.Row="2" Style="{StaticResource Card}" Padding="0">
        <Grid>
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
          </Grid.RowDefinitions>
          <DockPanel Grid.Row="0" Margin="14,10,14,6">
            <TextBlock Text="Protokoll" FontWeight="SemiBold"/>
            <ProgressBar Name="Progress" Height="4" Width="160" HorizontalAlignment="Right" Visibility="Hidden"
                         Foreground="#2563EB" Background="#E2E8F0" BorderThickness="0"/>
          </DockPanel>
          <TextBox Grid.Row="1" Name="TxtLog" IsReadOnly="True" BorderThickness="0" Background="#0F172A" Foreground="#E2E8F0"
                   FontFamily="Cascadia Mono, Consolas" FontSize="12" Padding="12,8" TextWrapping="Wrap"
                   VerticalScrollBarVisibility="Auto" VerticalContentAlignment="Top"/>
        </Grid>
      </Border>
    </Grid>
  </Grid>
</Window>
'@

$window = [Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($xaml))
# Fenster-/Taskleisten-Icon aus der EXE übernehmen (nur wenn als EXE gestartet)
try {
    $exe = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
    if ($exe -notmatch '\\(powershell|pwsh|powershell_ise)\.exe$') {
        Add-Type -AssemblyName System.Drawing
        $ico = [Drawing.Icon]::ExtractAssociatedIcon($exe)
        $window.Icon = [Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon(
            $ico.Handle, [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions())
    }
} catch { }

$ui = @{}
$xaml.SelectNodes('//*[@Name]') | ForEach-Object { $ui[$_.Name] = $window.FindName($_.Name) }
$brush = { param($hex) [Windows.Media.BrushConverter]::new().ConvertFromString($hex) }

# ---------------------------------------------------------------- Hilfsfunktionen
$script:busy = $false

function Write-Log([string]$msg) {
    $line = "[{0:HH:mm:ss}] {1}`r`n" -f (Get-Date), $msg
    $ui.TxtLog.AppendText($line)
    $ui.TxtLog.ScrollToEnd()
}

function Get-SelectedVmName { [string]$ui.CmbVm.SelectedItem }

function Update-VmList {
    $current = Get-SelectedVmName
    $ui.CmbVm.Items.Clear()
    Get-VM | Sort-Object Name | ForEach-Object { [void]$ui.CmbVm.Items.Add($_.Name) }
    if ($current -and $ui.CmbVm.Items.Contains($current)) { $ui.CmbVm.SelectedItem = $current }
    elseif ($ui.CmbVm.Items.Count) { $ui.CmbVm.SelectedIndex = 0 }
}

function Update-Status {
    $name = Get-SelectedVmName
    $path = $ui.TxtPath.Text.Trim()
    $attached = $null; $exists = $false

    if ($name) {
        $vm = Get-VM -Name $name
        $ui.TxtState.Text = "$($vm.State)"
        $ui.BadgeState.Background = & $brush $(if ($vm.State -eq 'Running') { '#DCFCE7' } else { '#E2E8F0' })
        $ui.TxtState.Foreground  = & $brush $(if ($vm.State -eq 'Running') { '#166534' } else { '#334155' })
        if ($path) {
            $attached = Get-VMHardDiskDrive -VM $vm | Where-Object Path -eq $path
            $exists = Test-Path $path
        }
    } else {
        $ui.TxtState.Text = ''
    }

    if ($attached) {
        $ui.TxtStatus.Text = "Transfer-Disk ist an die VM angehängt ($($attached.ControllerType) $($attached.ControllerNumber):$($attached.ControllerLocation))"
        $ui.DotStatus.Fill = & $brush '#16A34A'
    } elseif ($exists) {
        $ui.TxtStatus.Text = 'VHDX-Datei existiert, ist aber nicht angehängt'
        $ui.DotStatus.Fill = & $brush '#F59E0B'
    } else {
        $ui.TxtStatus.Text = 'Keine Transfer-Disk vorhanden'
        $ui.DotStatus.Fill = & $brush '#94A3B8'
    }

    $ui.BtnAttach.IsEnabled = -not $script:busy -and $name -and -not $exists
    $ui.BtnDetach.IsEnabled = -not $script:busy -and $name -and ($exists -or $attached)
}

function Set-Busy([bool]$b) {
    $script:busy = $b
    $ui.Progress.IsIndeterminate = $b
    $ui.Progress.Visibility = if ($b) { 'Visible' } else { 'Hidden' }
    foreach ($c in 'CmbVm', 'BtnRefresh', 'TxtPath') { $ui[$c].IsEnabled = -not $b }
    Update-Status
}

function Add-Sources([string[]]$paths) {
    foreach ($p in $paths) { if ($p -and -not $ui.LstSources.Items.Contains($p)) { [void]$ui.LstSources.Items.Add($p) } }
}

# ---------------------------------------------------------------- Kern im Hintergrund ausführen
$timer = [Windows.Threading.DispatcherTimer]::new()
$timer.Interval = [TimeSpan]::FromMilliseconds(200)

function Receive-CoreOutput {
    $s = $script:job.Streams
    while ($script:infoIdx -lt $s.Information.Count) { Write-Log $s.Information[$script:infoIdx].MessageData.ToString(); $script:infoIdx++ }
    while ($script:warnIdx -lt $s.Warning.Count)     { Write-Log ('WARNUNG: ' + $s.Warning[$script:warnIdx].Message); $script:warnIdx++ }
}

function Start-Core([hashtable]$params) {
    Set-Busy $true
    $script:job = [PowerShell]::Create()
    [void]$script:job.AddScript($CoreScript)
    foreach ($k in $params.Keys) { [void]$script:job.AddParameter($k, $params[$k]) }
    $script:infoIdx = 0; $script:warnIdx = 0
    $script:handle = $script:job.BeginInvoke()
    $timer.Start()
}

$timer.Add_Tick({
    Receive-CoreOutput
    if (-not $script:handle.IsCompleted) { return }
    $timer.Stop()
    try {
        [void]$script:job.EndInvoke($script:handle)
        Receive-CoreOutput
        foreach ($e in $script:job.Streams.Error) { Write-Log "FEHLER: $e" }
        Write-Log '>>> Erfolgreich abgeschlossen.'
        if ($script:lastAction -eq 'Attach') {
            [Windows.MessageBox]::Show(
                "Die Transfer-Disk hängt jetzt an der VM.`n`n" +
                "WICHTIG: Windows Server schaltet neue Datenträger offline. In der VM:`n`n" +
                "  1. diskmgmt.msc öffnen (Datenträgerverwaltung)`n" +
                "  2. Rechtsklick auf den neuen Datenträger (links, rot markiert) > Online`n" +
                "  3. Falls kein Laufwerksbuchstabe: Rechtsklick auf die Partition >`n" +
                "     Laufwerkbuchstaben und -pfade ändern > Hinzufügen`n`n" +
                "Ein Neustart der VM ist nicht nötig.",
                'VM Transfer Disk', 'OK', 'Information') | Out-Null
        }
    } catch {
        Receive-CoreOutput
        $ex = $_.Exception; while ($ex.InnerException) { $ex = $ex.InnerException }
        Write-Log "FEHLER: $($ex.Message)"
        [Windows.MessageBox]::Show($ex.Message, 'VM Transfer Disk', 'OK', 'Error') | Out-Null
    } finally {
        $script:job.Dispose()
        Set-Busy $false
    }
})

# ---------------------------------------------------------------- Events
$ui.CmbVm.Add_SelectionChanged({
    $name = Get-SelectedVmName
    if ($name) { $ui.TxtPath.Text = Join-Path (Get-VMHost).VirtualHardDiskPath "Transfer_$name.vhdx" }
    Update-Status
})
$ui.TxtPath.Add_LostFocus({ Update-Status })
$ui.BtnRefresh.Add_Click({ Update-VmList; Update-Status })

$ui.BtnAddFolder.Add_Click({
    $dlg = [Windows.Forms.FolderBrowserDialog]::new()
    $dlg.Description = 'Ordner auswählen, der in die VM soll'
    if ($dlg.ShowDialog() -eq 'OK') { Add-Sources $dlg.SelectedPath }
})
$ui.BtnAddFiles.Add_Click({
    $dlg = [Microsoft.Win32.OpenFileDialog]::new()
    $dlg.Multiselect = $true
    if ($dlg.ShowDialog()) { Add-Sources $dlg.FileNames }
})
$ui.BtnRemove.Add_Click({
    @($ui.LstSources.SelectedItems) | ForEach-Object { $ui.LstSources.Items.Remove($_) }
})
$ui.LstSources.Add_DragOver({
    param($s, $e)
    $e.Effects = if ($e.Data.GetDataPresent([Windows.DataFormats]::FileDrop)) { 'Copy' } else { 'None' }
    $e.Handled = $true
})
$ui.LstSources.Add_Drop({
    param($s, $e)
    Add-Sources $e.Data.GetData([Windows.DataFormats]::FileDrop)
})

$ui.ChkAutoSize.Add_Click({ $ui.TxtSize.IsEnabled = -not $ui.ChkAutoSize.IsChecked })
$ui.ChkCopyBack.Add_Click({
    $on = [bool]$ui.ChkCopyBack.IsChecked
    $ui.TxtCopyBack.IsEnabled = $on; $ui.BtnBrowseBack.IsEnabled = $on
})
$ui.BtnBrowseBack.Add_Click({
    $dlg = [Windows.Forms.FolderBrowserDialog]::new()
    $dlg.Description = 'Zielordner für die zurückkopierten Daten'
    if ($dlg.ShowDialog() -eq 'OK') { $ui.TxtCopyBack.Text = $dlg.SelectedPath }
})

$ui.BtnAttach.Add_Click({
    if ($ui.LstSources.Items.Count -eq 0) {
        [Windows.MessageBox]::Show('Bitte zuerst Ordner oder Dateien hinzufügen.', 'VM Transfer Disk', 'OK', 'Information') | Out-Null
        return
    }
    $size = 0
    if (-not $ui.ChkAutoSize.IsChecked -and -not [int]::TryParse($ui.TxtSize.Text, [ref]$size)) {
        [Windows.MessageBox]::Show('Größe in GB muss eine ganze Zahl sein.', 'VM Transfer Disk', 'OK', 'Warning') | Out-Null
        return
    }
    Write-Log "=== Anhängen an '$(Get-SelectedVmName)' ==="
    $script:lastAction = 'Attach'
    Start-Core @{
        VMName   = Get-SelectedVmName
        Source   = [string[]]@($ui.LstSources.Items)
        SizeGB   = $size
        Label    = $ui.TxtLabel.Text.Trim()
        VhdxPath = $ui.TxtPath.Text.Trim()
    }
})

$ui.BtnDetach.Add_Click({
    $p = @{ VMName = Get-SelectedVmName; Detach = $true; VhdxPath = $ui.TxtPath.Text.Trim() }
    if ($ui.ChkCopyBack.IsChecked) {
        if (-not $ui.TxtCopyBack.Text.Trim()) {
            [Windows.MessageBox]::Show('Bitte einen Zielordner zum Zurückkopieren angeben.', 'VM Transfer Disk', 'OK', 'Information') | Out-Null
            return
        }
        $p.CopyBackTo = $ui.TxtCopyBack.Text.Trim()
    }
    if ($ui.ChkKeep.IsChecked) { $p.KeepFile = $true }
    $msg = "Transfer-Disk von '$($p.VMName)' abhängen" + $(if ($p.KeepFile) { '?' } else { ' und die VHDX löschen?' })
    if ([Windows.MessageBox]::Show($msg, 'VM Transfer Disk', 'YesNo', 'Question') -ne 'Yes') { return }
    Write-Log "=== Abhängen von '$($p.VMName)' ==="
    $script:lastAction = 'Detach'
    Start-Core $p
})

$window.Add_Closing({
    param($s, $e)
    if ($script:busy) {
        [Windows.MessageBox]::Show('Es läuft noch ein Vorgang. Bitte warten, bis er fertig ist.', 'VM Transfer Disk', 'OK', 'Warning') | Out-Null
        $e.Cancel = $true
    }
})

# ---------------------------------------------------------------- Start
Update-VmList
Update-Status
Write-Log 'Bereit. VM wählen, Daten hinzufügen, "VHDX erstellen & anhängen" klicken.'
[void]$window.ShowDialog()
