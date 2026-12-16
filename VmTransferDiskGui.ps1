<#
    VM Transfer Disk – GUI
    Oberfläche für VmTransferDisk.ps1 ("virtueller USB-Stick" für Hyper-V-VMs).

    Direkt starten:  Rechtsklick > "Mit PowerShell ausführen" (fordert Adminrechte an)
    Als EXE bauen:   .\Build.ps1
    Notbetrieb testen: VmTransferDisk.exe -UseWmi  (bzw. .\VmTransferDiskGui.ps1 -UseWmi)
#>
param(
    # Notbetrieb über WMI erzwingen, auch wenn das Hyper-V-Modul da ist (zum Testen)
    [switch]$UseWmi
)

# Beim EXE-Build werden hier VmTransferDisk.ps1 und HyperVBackend.psm1 eingebettet (siehe Build.ps1)
# <<CORE-EMBED>>
# <<BACKEND-EMBED>>
if (-not $CoreScript)    { $CoreScript    = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'VmTransferDisk.ps1'), [Text.Encoding]::UTF8) }
if (-not $BackendScript) { $BackendScript = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'HyperVBackend.psm1'), [Text.Encoding]::UTF8) }
$CoreScript    = $CoreScript.TrimStart([char]0xFEFF)
$BackendScript = $BackendScript.TrimStart([char]0xFEFF)

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

# ---------------------------------------------------------------- Gemeinsames Design (Hauptfenster + Dialog)
$Styles = @'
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
'@

$brush = { param($hex) [Windows.Media.BrushConverter]::new().ConvertFromString($hex) }

function New-StyledWindow([string]$Xaml) {
    [xml]$x = $Xaml.Replace('<!--STYLES-->', $Styles)
    $w = [Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($x))
    $named = @{}
    $x.SelectNodes('//*[@Name]') | ForEach-Object { $named[$_.Name] = $w.FindName($_.Name) }
    @{ Window = $w; Ui = $named }
}

# ---------------------------------------------------------------- Meldungen im Programmdesign
# Gibt $true zurück bei OK bzw. Ja, sonst $false
function Show-StyledMessage {
    param(
        [string]$Title,
        [string]$Message,
        [ValidateSet('Info', 'Warning', 'Error', 'Question')][string]$Kind = 'Info',
        [string]$YesText = 'Ja',
        [string]$NoText = 'Abbrechen',
        [switch]$Danger,
        $Owner
    )
    $look = @{
        Info     = @{ Sign = 'i'; Color = '#0EA5E9' }
        Warning  = @{ Sign = '!'; Color = '#F59E0B' }
        Error    = @{ Sign = [string][char]0x00D7; Color = '#DC2626' }
        Question = @{ Sign = '?'; Color = '#0EA5E9' }
    }[$Kind]

    $d = New-StyledWindow @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="VM Transfer Disk" Width="500" SizeToContent="Height" ResizeMode="NoResize"
        WindowStartupLocation="CenterOwner" Background="#F1F5F9" ShowInTaskbar="False"
        FontFamily="Segoe UI" FontSize="13" Foreground="#0F172A">
  <Window.Resources>
<!--STYLES-->
  </Window.Resources>
  <StackPanel>
    <Border Padding="24,16">
      <Border.Background>
        <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
          <GradientStop Color="#1E3A8A" Offset="0"/>
          <GradientStop Color="#2563EB" Offset="1"/>
        </LinearGradientBrush>
      </Border.Background>
      <StackPanel Orientation="Horizontal">
        <Border Name="Circle" Width="34" Height="34" CornerRadius="17" VerticalAlignment="Center" Margin="0,0,14,0">
          <TextBlock Name="TxtSign" FontSize="20" FontWeight="Bold" Foreground="White" HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>
        <StackPanel VerticalAlignment="Center">
          <TextBlock Name="TxtTitle" FontSize="18" FontWeight="Bold" Foreground="White" TextWrapping="Wrap" MaxWidth="400"/>
          <TextBlock Text="VM Transfer Disk" Foreground="#BFDBFE"/>
        </StackPanel>
      </StackPanel>
    </Border>
    <Border Style="{StaticResource Card}" Margin="16">
      <StackPanel>
        <TextBlock Name="TxtMsg" TextWrapping="Wrap"/>
        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,18,0,0">
          <Button Name="BtnNo" Style="{StaticResource Btn}" Visibility="Collapsed" IsCancel="True" Margin="0,0,8,0"/>
          <Button Name="BtnYes" Style="{StaticResource Primary}" MinWidth="100" IsDefault="True"/>
        </StackPanel>
      </StackPanel>
    </Border>
  </StackPanel>
</Window>
'@
    $w = $d.Window; $mui = $d.Ui
    $mui.Circle.Background = & $brush $look.Color
    $mui.TxtSign.Text = $look.Sign
    $mui.TxtTitle.Text = $Title
    $mui.TxtMsg.Text = $Message
    if ($Kind -eq 'Question') {
        $mui.BtnYes.Content = $YesText
        $mui.BtnNo.Content = $NoText
        $mui.BtnNo.Visibility = 'Visible'
    } else {
        $mui.BtnYes.Content = 'OK'
        $mui.BtnYes.IsCancel = $true
    }
    if ($Danger) { $mui.BtnYes.Background = & $brush '#DC2626' }
    if ($Owner -and $Owner.IsVisible) { $w.Owner = $Owner } else { $w.WindowStartupLocation = 'CenterScreen'; $w.ShowInTaskbar = $true }

    $result = @{ Yes = $false }
    $mui.BtnYes.Add_Click({ $result.Yes = $true; $w.Close() })
    $mui.BtnNo.Add_Click({ $w.Close() })
    [void]$w.ShowDialog()
    $result.Yes
}

# ---------------------------------------------------------------- Adminrechte prüfen
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    if ($PSCommandPath) {
        $wmiArg = if ($UseWmi) { ' -UseWmi' } else { '' }
        Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`"$wmiArg"
    } else {
        Show-StyledMessage -Title 'Adminrechte nötig' -Kind Warning -Message 'Bitte VM Transfer Disk als Administrator starten (Rechtsklick > Als Administrator ausführen).' | Out-Null
    }
    return
}
# ---------------------------------------------------------------- Hyper-V-Modul fehlt? -> Auswahl
# Ergebnis: 'Cmdlets' (normal), 'WMI' (Notbetrieb) oder $null (beenden)
function Show-ModuleMissingDialog {
    $d = New-StyledWindow @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="VM Transfer Disk" Width="580" SizeToContent="Height" ResizeMode="NoResize"
        WindowStartupLocation="CenterScreen" Background="#F1F5F9"
        FontFamily="Segoe UI" FontSize="13" Foreground="#0F172A">
  <Window.Resources>
<!--STYLES-->
  </Window.Resources>
  <StackPanel>
    <Border Padding="24,18">
      <Border.Background>
        <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
          <GradientStop Color="#1E3A8A" Offset="0"/>
          <GradientStop Color="#2563EB" Offset="1"/>
        </LinearGradientBrush>
      </Border.Background>
      <StackPanel Orientation="Horizontal">
        <TextBlock Text="&#xE7BA;" FontFamily="Segoe MDL2 Assets" FontSize="28" Foreground="#FCD34D" VerticalAlignment="Center" Margin="0,0,14,0"/>
        <StackPanel>
          <TextBlock Text="Hyper-V-Modul fehlt" FontSize="20" FontWeight="Bold" Foreground="White"/>
          <TextBlock Text="VM Transfer Disk" Foreground="#BFDBFE"/>
        </StackPanel>
      </StackPanel>
    </Border>

    <Border Style="{StaticResource Card}" Margin="16">
      <StackPanel>
        <TextBlock TextWrapping="Wrap" Margin="0,0,0,12"
                   Text="Das Hyper-V-PowerShell-Modul ist auf diesem Rechner nicht installiert. Damit arbeitet VM Transfer Disk am zuverlässigsten."/>
        <Border Background="#EFF6FF" CornerRadius="6" Padding="12,10" Margin="0,0,0,8">
          <TextBlock TextWrapping="Wrap">
            <Run FontWeight="SemiBold" Text="Modul installieren (empfohlen): "/>
            <Run Text="dauert ca. 1 Minute, die VMs laufen dabei normal weiter."/>
          </TextBlock>
        </Border>
        <Border Background="#FFFBEB" BorderBrush="#FCD34D" BorderThickness="1" CornerRadius="6" Padding="12,10">
          <TextBlock TextWrapping="Wrap">
            <Run FontWeight="SemiBold" Text="Notbetrieb über WMI: "/>
            <Run Text="funktioniert ohne Modul, ist aber weniger erprobt und kann zu Problemen führen."/>
          </TextBlock>
        </Border>

        <StackPanel Name="PnlProgress" Margin="0,14,0,0" Visibility="Collapsed">
          <TextBlock Name="TxtProgress" TextWrapping="Wrap" Margin="0,0,0,6"/>
          <ProgressBar Name="Progress" Height="4" IsIndeterminate="True" Foreground="#2563EB" Background="#E2E8F0" BorderThickness="0"/>
        </StackPanel>

        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,18,0,0">
          <Button Name="BtnExit" Style="{StaticResource Btn}" Content="Beenden"/>
          <Button Name="BtnWmi" Style="{StaticResource Btn}" Content="Notbetrieb (WMI)" Margin="8,0,0,0"
                  Background="#FEF3C7" Foreground="#92400E"/>
          <Button Name="BtnInstall" Style="{StaticResource Primary}" Content="Modul installieren" Margin="8,0,0,0"/>
        </StackPanel>
      </StackPanel>
    </Border>
  </StackPanel>
</Window>
'@
    $w = $d.Window; $dui = $d.Ui
    $state = @{ Result = $null; Job = $null; Handle = $null }

    $setBusy = {
        param([bool]$b)
        foreach ($n in 'BtnExit', 'BtnWmi', 'BtnInstall') { $dui[$n].IsEnabled = -not $b }
        $dui.Progress.Visibility = if ($b) { 'Visible' } else { 'Collapsed' }
    }
    $showMsg = {
        param([string]$text, [string]$color)
        $dui.PnlProgress.Visibility = 'Visible'
        $dui.TxtProgress.Text = $text
        $dui.TxtProgress.Foreground = & $brush $color
    }

    $timer = [Windows.Threading.DispatcherTimer]::new()
    $timer.Interval = [TimeSpan]::FromMilliseconds(300)
    $timer.Add_Tick({
        if (-not $state.Handle.IsCompleted) { return }
        $timer.Stop()
        try {
            $r = @($state.Job.EndInvoke($state.Handle))[-1]
        } catch {
            $r = [pscustomobject]@{ Ok = $false; Restart = $false; Error = $_.Exception.Message }
        } finally {
            $state.Job.Dispose()
        }
        if ($r.Ok) {
            try { Import-Module Hyper-V -ErrorAction Stop } catch { $r = [pscustomobject]@{ Ok = $false; Restart = $r.Restart; Error = "Installiert, aber nicht ladbar: $($_.Exception.Message)" } }
        }
        if ($r.Ok) {
            $state.Result = 'Cmdlets'
            if ($r.Restart) {
                & $showMsg 'Installiert. Windows empfiehlt einen Neustart, das Programm startet aber jetzt schon.' '#166534'
                & $setBusy $false
                $dui.BtnInstall.Content = 'Weiter'
                $dui.BtnInstall.Tag = 'done'
            } else {
                $w.Close()
            }
        } else {
            & $setBusy $false
            & $showMsg "Installation fehlgeschlagen: $($r.Error)" '#B91C1C'
            $dui.BtnInstall.Content = 'Erneut versuchen'
        }
    })

    $dui.BtnExit.Add_Click({ $state.Result = $null; $w.Close() })
    $dui.BtnWmi.Add_Click({ $state.Result = 'WMI'; $w.Close() })
    $dui.BtnInstall.Add_Click({
        if ($dui.BtnInstall.Tag -eq 'done') { $w.Close(); return }
        & $setBusy $true
        & $showMsg 'Hyper-V-PowerShell-Modul wird installiert …' '#334155'
        $state.Job = [PowerShell]::Create()
        [void]$state.Job.AddScript({
            $ErrorActionPreference = 'Stop'
            try {
                if (Get-Command Install-WindowsFeature -ErrorAction SilentlyContinue) {
                    $r = Install-WindowsFeature Hyper-V-PowerShell
                    [pscustomobject]@{ Ok = [bool]$r.Success; Restart = ("$($r.RestartNeeded)" -eq 'Yes'); Error = 'Install-WindowsFeature meldet keinen Erfolg.' }
                } else {
                    $r = Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-Management-PowerShell -NoRestart
                    [pscustomobject]@{ Ok = $true; Restart = [bool]$r.RestartNeeded; Error = $null }
                }
            } catch {
                [pscustomobject]@{ Ok = $false; Restart = $false; Error = $_.Exception.Message }
            }
        }.ToString())
        $state.Handle = $state.Job.BeginInvoke()
        $timer.Start()
    })
    $w.Add_Closing({
        param($s, $e)
        if ($state.Handle -and -not $state.Handle.IsCompleted) { $e.Cancel = $true }   # Installation läuft noch
    })

    [void]$w.ShowDialog()
    $state.Result
}

# ---------------------------------------------------------------- Hinweis nach dem Anhängen
function Show-AttachedDialog([string]$VmName, $Owner) {
    $step = {
        param($n, $inner)
        @"
        <Grid Margin="0,0,0,10">
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
          <Border Width="24" Height="24" CornerRadius="12" Background="#2563EB" VerticalAlignment="Top" Margin="0,0,12,0">
            <TextBlock Text="$n" Foreground="White" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
          </Border>
          <TextBlock Grid.Column="1" TextWrapping="Wrap" VerticalAlignment="Center">$inner</TextBlock>
        </Grid>
"@
    }
    $code = { param($t) "<Run FontFamily=`"Cascadia Mono, Consolas`" Background=`"#F1F5F9`" Text=`"$t`"/>" }
    $steps = (& $step 1 "<Run Text=`"In der VM `"/>$(& $code 'diskmgmt.msc')<Run Text=`" öffnen (Datenträgerverwaltung).`"/>") +
             (& $step 2 "<Run Text=`"Rechtsklick auf den neuen Datenträger (links, rot markiert) und `"/><Run FontWeight=`"SemiBold`" Text=`"Online`"/><Run Text=`" wählen.`"/>") +
             (& $step 3 "<Run Text=`"Falls kein Laufwerksbuchstabe: Rechtsklick auf die Partition &gt; `"/><Run FontWeight=`"SemiBold`" Text=`"Laufwerkbuchstaben und -pfade ändern &gt; Hinzufügen`"/><Run Text=`".`"/>")
    $vmXml = [Security.SecurityElement]::Escape($VmName)

    $d = New-StyledWindow (@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="VM Transfer Disk" Width="560" SizeToContent="Height" ResizeMode="NoResize"
        WindowStartupLocation="CenterOwner" Background="#F1F5F9"
        FontFamily="Segoe UI" FontSize="13" Foreground="#0F172A">
  <Window.Resources>
<!--STYLES-->
  </Window.Resources>
  <StackPanel>
    <Border Padding="24,18">
      <Border.Background>
        <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
          <GradientStop Color="#1E3A8A" Offset="0"/>
          <GradientStop Color="#2563EB" Offset="1"/>
        </LinearGradientBrush>
      </Border.Background>
      <StackPanel Orientation="Horizontal">
        <Border Width="36" Height="36" CornerRadius="18" Background="#16A34A" VerticalAlignment="Center" Margin="0,0,14,0">
          <TextBlock Text="&#xE73E;" FontFamily="Segoe MDL2 Assets" FontSize="18" Foreground="White" HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>
        <StackPanel>
          <TextBlock Text="Transfer-Disk angehängt" FontSize="20" FontWeight="Bold" Foreground="White"/>
          <TextBlock Text="VM: __VM__" Foreground="#BFDBFE"/>
        </StackPanel>
      </StackPanel>
    </Border>

    <Border Style="{StaticResource Card}" Margin="16">
      <StackPanel>
        <TextBlock TextWrapping="Wrap" Margin="0,0,0,14">
          <Run FontWeight="SemiBold" Text="Wichtig:"/>
          <Run Text="Windows Server schaltet neue Datenträger offline. So wird die Disk in der VM sichtbar:"/>
        </TextBlock>
__STEPS__
        <Border Background="#F0FDF4" BorderBrush="#BBF7D0" BorderThickness="1" CornerRadius="6" Padding="12,8" Margin="0,4,0,0">
          <TextBlock Text="Ein Neustart der VM ist nicht nötig." Foreground="#166534"/>
        </Border>
        <Button Name="BtnOk" Style="{StaticResource Primary}" Content="OK" HorizontalAlignment="Right" MinWidth="110" Margin="0,18,0,0" IsDefault="True"/>
      </StackPanel>
    </Border>
  </StackPanel>
</Window>
'@).Replace('__VM__', $vmXml).Replace('__STEPS__', $steps)
    $w = $d.Window
    if ($Owner) { $w.Owner = $Owner } else { $w.WindowStartupLocation = 'CenterScreen' }
    $d.Ui.BtnOk.Add_Click({ $w.Close() })
    [void]$w.ShowDialog()
}

$useWmiMode = [bool]$UseWmi
if (-not $useWmiMode -and -not (Get-Module -ListAvailable -Name Hyper-V)) {
    switch (Show-ModuleMissingDialog) {
        'Cmdlets' { }
        'WMI'     { $useWmiMode = $true }
        default   { return }
    }
}

# Hyper-V-Zugriff laden (Modul oder WMI)
try {
    New-Module -Name HyperVBackend -ScriptBlock ([scriptblock]::Create($BackendScript)) | Import-Module -Global
    Initialize-HvBackend -Wmi:$useWmiMode
} catch {
    Show-StyledMessage -Title 'Hyper-V nicht erreichbar' -Kind Error -Message $_.Exception.Message | Out-Null
    return
}

# ---------------------------------------------------------------- Oberfläche
$mainXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="VM Transfer Disk" Width="980" Height="760" MinWidth="820" MinHeight="620"
        WindowStartupLocation="CenterScreen" Background="#F1F5F9"
        FontFamily="Segoe UI" FontSize="13" Foreground="#0F172A">
  <Window.Resources>
<!--STYLES-->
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
        <Border Name="BadgeWmi" Visibility="Collapsed" Background="#F59E0B" CornerRadius="10" Padding="10,3"
                Margin="18,0,0,0" VerticalAlignment="Center" ToolTip="Hyper-V-Modul fehlt: Zugriff über WMI, weniger erprobt">
          <TextBlock Text="NOTBETRIEB (WMI)" Foreground="White" FontWeight="Bold" FontSize="12"/>
        </Border>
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
[xml]$xaml = $mainXaml.Replace('<!--STYLES-->', $Styles)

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
    Get-HvVm | Sort-Object Name | ForEach-Object { [void]$ui.CmbVm.Items.Add($_.Name) }
    if ($current -and $ui.CmbVm.Items.Contains($current)) { $ui.CmbVm.SelectedItem = $current }
    elseif ($ui.CmbVm.Items.Count) { $ui.CmbVm.SelectedIndex = 0 }
}

function Update-Status {
    $name = Get-SelectedVmName
    $path = $ui.TxtPath.Text.Trim()
    $attached = $null; $exists = $false

    if ($name) {
        $vm = Get-HvVm -Name $name
        $ui.TxtState.Text = "$($vm.State)"
        $ui.BadgeState.Background = & $brush $(if ($vm.State -eq 'Running') { '#DCFCE7' } else { '#E2E8F0' })
        $ui.TxtState.Foreground  = & $brush $(if ($vm.State -eq 'Running') { '#166534' } else { '#334155' })
        if ($path) {
            $attached = Get-HvAttachedDisk $vm $path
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
    if ($useWmiMode) { $params.UseWmi = $true }
    $script:rs = [runspacefactory]::CreateRunspace()
    $script:rs.Open()
    $init = [PowerShell]::Create()
    $init.Runspace = $script:rs
    [void]$init.AddScript('param($t) New-Module -Name HyperVBackend -ScriptBlock ([scriptblock]::Create($t)) | Import-Module -Global').AddArgument($BackendScript)
    [void]$init.Invoke()
    $init.Dispose()
    $script:job = [PowerShell]::Create()
    $script:job.Runspace = $script:rs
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
        if ($script:lastAction -eq 'Attach') { Show-AttachedDialog $script:lastVm $window }
    } catch {
        Receive-CoreOutput
        $ex = $_.Exception; while ($ex.InnerException) { $ex = $ex.InnerException }
        Write-Log "FEHLER: $($ex.Message)"
        Show-StyledMessage -Title 'Vorgang fehlgeschlagen' -Kind Error -Message $ex.Message -Owner $window | Out-Null
    } finally {
        $script:job.Dispose()
        $script:rs.Dispose()
        Set-Busy $false
    }
})

# ---------------------------------------------------------------- Events
$ui.CmbVm.Add_SelectionChanged({
    $name = Get-SelectedVmName
    if ($name) { $ui.TxtPath.Text = Join-Path (Get-HvDefaultVhdPath) "Transfer_$name.vhdx" }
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
        Show-StyledMessage -Title 'Keine Daten ausgewählt' -Kind Info -Owner $window -Message 'Bitte zuerst Ordner oder Dateien hinzufügen (Knopf oder Drag & Drop).' | Out-Null
        return
    }
    $size = 0
    if (-not $ui.ChkAutoSize.IsChecked -and -not [int]::TryParse($ui.TxtSize.Text, [ref]$size)) {
        Show-StyledMessage -Title 'Ungültige Größe' -Kind Warning -Owner $window -Message 'Die Größe in GB muss eine ganze Zahl sein, z. B. 10.' | Out-Null
        return
    }
    Write-Log "=== Anhängen an '$(Get-SelectedVmName)' ==="
    $script:lastAction = 'Attach'
    $script:lastVm = Get-SelectedVmName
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
            Show-StyledMessage -Title 'Zielordner fehlt' -Kind Info -Owner $window -Message 'Bitte einen Zielordner angeben, in den der Inhalt zurückkopiert werden soll.' | Out-Null
            return
        }
        $p.CopyBackTo = $ui.TxtCopyBack.Text.Trim()
    }
    if ($ui.ChkKeep.IsChecked) { $p.KeepFile = $true }
    $msg = "Die Transfer-Disk wird von '$($p.VMName)' abgehängt" +
           $(if ($p.CopyBackTo) { ", der Inhalt nach $($p.CopyBackTo) kopiert" } else { '' }) +
           $(if ($p.KeepFile) { '.' } else { ' und die VHDX-Datei gelöscht.' }) +
           "`n`nVorher in der VM alle Dateien auf dem Laufwerk schließen."
    if (-not (Show-StyledMessage -Title 'Transfer-Disk abhängen?' -Kind Question -Message $msg -YesText 'Abhängen' -Danger -Owner $window)) { return }
    Write-Log "=== Abhängen von '$($p.VMName)' ==="
    $script:lastAction = 'Detach'
    Start-Core $p
})

$window.Add_Closing({
    param($s, $e)
    if ($script:busy) {
        Show-StyledMessage -Title 'Vorgang läuft noch' -Kind Warning -Owner $window -Message 'Bitte warten, bis der aktuelle Vorgang fertig ist. Danach lässt sich das Programm schließen.' | Out-Null
        $e.Cancel = $true
    }
})

# ---------------------------------------------------------------- Start
if ($useWmiMode) {
    $ui.BadgeWmi.Visibility = 'Visible'
    Write-Log 'ACHTUNG: Notbetrieb über WMI (Hyper-V-Modul fehlt). Funktioniert, ist aber weniger erprobt.'
}
Update-VmList
Update-Status
Write-Log 'Bereit. VM wählen, Daten hinzufügen, "VHDX erstellen & anhängen" klicken.'
[void]$window.ShowDialog()
