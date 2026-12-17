<#
    VM Transfer Disk – GUI
    User interface for VmTransferDisk.ps1 ("virtual USB stick" for Hyper-V VMs).

    Run directly:        right-click > "Run with PowerShell" (asks for admin rights)
    Build the EXE:       .\Build.ps1
    Test fallback mode:  VmTransferDisk.exe -UseWmi      (or .\VmTransferDiskGui.ps1 -UseWmi)
    Guest mode:          started inside a Hyper-V VM (no Hyper-V there) the program opens the guest window
                         to send files directly to the host; force it with -Mode Guest
    Force a language:    VmTransferDisk.exe -Language en (or de)
                         Otherwise: language chosen in the header (DE | EN), else the Windows display language
#>
param(
    # Force fallback mode via WMI even if the Hyper-V module is present (for testing)
    [switch]$UseWmi,

    # Display language: de or en (default: Windows display language)
    [ValidateSet('', 'de', 'en')]
    [string]$Language = '',

    # Host (Hyper-V host window) or Guest (send files from a VM). Default: detected automatically
    [ValidateSet('', 'Host', 'Guest')]
    [string]$Mode = ''
)

# When building the EXE, VmTransferDisk.ps1, HyperVBackend.psm1 and Localization.psm1 are embedded here (see Build.ps1)
# <<CORE-EMBED>>
# <<BACKEND-EMBED>>
# <<LOC-EMBED>>
# <<DIRECT-EMBED>>
function Read-SiblingFile([string]$Name) { [IO.File]::ReadAllText((Join-Path $PSScriptRoot $Name), [Text.Encoding]::UTF8) }
if (-not $CoreScript)    { $CoreScript    = Read-SiblingFile 'VmTransferDisk.ps1' }
if (-not $BackendScript) { $BackendScript = Read-SiblingFile 'HyperVBackend.psm1' }
if (-not $LocScript)     { $LocScript     = Read-SiblingFile 'Localization.psm1' }
if (-not $DirectScript)  { $DirectScript  = Read-SiblingFile 'DirectTransfer.psm1' }
$CoreScript    = $CoreScript.TrimStart([char]0xFEFF)
$BackendScript = $BackendScript.TrimStart([char]0xFEFF)
$LocScript     = $LocScript.TrimStart([char]0xFEFF)
$DirectScript  = $DirectScript.TrimStart([char]0xFEFF)

# Texts first, every window and message uses them
New-Module -Name Localization -ScriptBlock ([scriptblock]::Create($LocScript)) | Import-Module -Global
# Priority: -Language > language saved from the header toggle > Windows display language
if ($Language) { Set-UiLanguage $Language } else { Set-UiLanguage (Get-SavedUiLanguage) }
# Direct transfer is optional: if it cannot be loaded (e.g. blocked by a security policy),
# the rest of the program still works and the direct transfer shows why it is not available.
$script:directError = $null
try {
    New-Module -Name DirectTransfer -ScriptBlock ([scriptblock]::Create($DirectScript)) | Import-Module -Global -ErrorAction Stop
} catch {
    $script:directError = $_.Exception.Message
}
function Test-VmGuestSafe { if ($script:directError) { $false } else { Test-HyperVGuest } }
function Test-VmHostSafe { if ($script:directError) { [bool](Get-Service vmms -ErrorAction SilentlyContinue) } else { Test-HyperVHost } }

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

# ---------------------------------------------------------------- Shared design (main window + dialogs)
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
    <Style x:Key="TabBtn" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Foreground" Value="#334155"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="14,6"/>
    </Style>
    <Style x:Key="LangBtn" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Foreground" Value="#BFDBFE"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Padding" Value="10,4"/>
    </Style>
    <Style x:Key="Danger" TargetType="Button" BasedOn="{StaticResource Primary}">
      <Setter Property="Background" Value="#DC2626"/>
    </Style>
'@

$brush = { param($hex) [Windows.Media.BrushConverter]::new().ConvertFromString($hex) }

function New-StyledWindow([string]$Xaml) {
    [xml]$x = (Expand-UiText $Xaml).Replace('<!--STYLES-->', $Styles)
    $w = [Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($x))
    $named = @{}
    $x.SelectNodes('//*[@Name]') | ForEach-Object { $named[$_.Name] = $w.FindName($_.Name) }
    @{ Window = $w; Ui = $named }
}

# Texts as DynamicResources (L_<key>), so the language can be switched live in a window
function ConvertTo-DynamicXaml([string]$Xaml) {
    [regex]::Replace($Xaml, '@@([\w.]+)@@', { param($m) '{DynamicResource L_' + $m.Groups[1].Value.Replace('.', '_') + '}' })
}

function Update-WindowTexts($W) {
    foreach ($k in Get-UiTextKeys) { $W.Resources['L_' + $k.Replace('.', '_')] = T $k }
}

function Set-LanguageButtons($De, $En) {
    foreach ($b in @(@{ Btn = $De; Lang = 'de' }, @{ Btn = $En; Lang = 'en' })) {
        $on = $b.Lang -eq (Get-UiLanguage)
        $b.Btn.Background = & $brush $(if ($on) { '#FFFFFF' } else { '#00FFFFFF' })
        $b.Btn.Foreground = & $brush $(if ($on) { '#1E3A8A' } else { '#BFDBFE' })
    }
}

# ---------------------------------------------------------------- Messages in the program design
# Returns $true for OK / Yes, otherwise $false
function Show-StyledMessage {
    param(
        [string]$Title,
        [string]$Message,
        [ValidateSet('Info', 'Warning', 'Error', 'Question')][string]$Kind = 'Info',
        [string]$YesText = (T 'Msg.Yes'),
        [string]$NoText = (T 'Msg.Cancel'),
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
        $mui.BtnYes.Content = T 'Msg.Ok'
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

# ---------------------------------------------------------------- Check admin rights
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    if ($PSCommandPath) {
        $extra = $(if ($UseWmi) { ' -UseWmi' }) + $(if ($Language) { " -Language $Language" })
        Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`"$extra"
    } else {
        Show-StyledMessage -Title (T 'Msg.AdminTitle') -Kind Warning -Message (T 'Msg.Admin') | Out-Null
    }
    return
}
# ---------------------------------------------------------------- Hyper-V module missing? -> choice
# Result: 'Cmdlets' (normal), 'WMI' (fallback mode) or $null (exit)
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
          <TextBlock Text="@@Mod.Title@@" FontSize="20" FontWeight="Bold" Foreground="White"/>
          <TextBlock Text="VM Transfer Disk" Foreground="#BFDBFE"/>
        </StackPanel>
      </StackPanel>
    </Border>

    <Border Style="{StaticResource Card}" Margin="16">
      <StackPanel>
        <TextBlock TextWrapping="Wrap" Margin="0,0,0,12"
                   Text="@@Mod.Text@@"/>
        <Border Background="#EFF6FF" CornerRadius="6" Padding="12,10" Margin="0,0,0,8">
          <TextBlock TextWrapping="Wrap">
            <Run FontWeight="SemiBold" Text="@@Mod.InstallHead@@"/>
            <Run Text="@@Mod.InstallText@@"/>
          </TextBlock>
        </Border>
        <Border Background="#FFFBEB" BorderBrush="#FCD34D" BorderThickness="1" CornerRadius="6" Padding="12,10">
          <TextBlock TextWrapping="Wrap">
            <Run FontWeight="SemiBold" Text="@@Mod.WmiHead@@"/>
            <Run Text="@@Mod.WmiText@@"/>
          </TextBlock>
        </Border>

        <StackPanel Name="PnlProgress" Margin="0,14,0,0" Visibility="Collapsed">
          <TextBlock Name="TxtProgress" TextWrapping="Wrap" Margin="0,0,0,6"/>
          <ProgressBar Name="Progress" Height="4" IsIndeterminate="True" Foreground="#2563EB" Background="#E2E8F0" BorderThickness="0"/>
        </StackPanel>

        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,18,0,0">
          <Button Name="BtnExit" Style="{StaticResource Btn}" Content="@@Mod.Exit@@"/>
          <Button Name="BtnWmi" Style="{StaticResource Btn}" Content="@@Mod.WmiButton@@" Margin="8,0,0,0"
                  Background="#FEF3C7" Foreground="#92400E"/>
          <Button Name="BtnInstall" Style="{StaticResource Primary}" Content="@@Mod.InstallButton@@" Margin="8,0,0,0"/>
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
            try { Import-Module Hyper-V -ErrorAction Stop } catch { $r = [pscustomobject]@{ Ok = $false; Restart = $r.Restart; Error = (T 'Mod.NotLoadable' $_.Exception.Message) } }
        }
        if ($r.Ok) {
            $state.Result = 'Cmdlets'
            if ($r.Restart) {
                & $showMsg (T 'Mod.Restart') '#166534'
                & $setBusy $false
                $dui.BtnInstall.Content = T 'Mod.Continue'
                $dui.BtnInstall.Tag = 'done'
            } else {
                $w.Close()
            }
        } else {
            & $setBusy $false
            & $showMsg (T 'Mod.Failed' $r.Error) '#B91C1C'
            $dui.BtnInstall.Content = T 'Mod.Retry'
        }
    })

    $dui.BtnExit.Add_Click({ $state.Result = $null; $w.Close() })
    $dui.BtnWmi.Add_Click({ $state.Result = 'WMI'; $w.Close() })
    $dui.BtnInstall.Add_Click({
        if ($dui.BtnInstall.Tag -eq 'done') { $w.Close(); return }
        & $setBusy $true
        & $showMsg (T 'Mod.Installing') '#334155'
        $state.Job = [PowerShell]::Create()
        [void]$state.Job.AddScript({
            param($noSuccess)
            $ErrorActionPreference = 'Stop'
            try {
                if (Get-Command Install-WindowsFeature -ErrorAction SilentlyContinue) {
                    $r = Install-WindowsFeature Hyper-V-PowerShell
                    [pscustomobject]@{ Ok = [bool]$r.Success; Restart = ("$($r.RestartNeeded)" -eq 'Yes'); Error = $noSuccess }
                } else {
                    $r = Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-Management-PowerShell -NoRestart
                    [pscustomobject]@{ Ok = $true; Restart = [bool]$r.RestartNeeded; Error = $null }
                }
            } catch {
                [pscustomobject]@{ Ok = $false; Restart = $false; Error = $_.Exception.Message }
            }
        }.ToString()).AddArgument((T 'Mod.NoSuccess'))
        $state.Handle = $state.Job.BeginInvoke()
        $timer.Start()
    })
    $w.Add_Closing({
        param($s, $e)
        if ($state.Handle -and -not $state.Handle.IsCompleted) { $e.Cancel = $true }   # installation still running
    })

    [void]$w.ShowDialog()
    $state.Result
}

# ---------------------------------------------------------------- Notice after attaching
function Show-AttachedDialog([string]$VmName, $Owner, [switch]$Empty) {
    $stepXaml = {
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
    $steps = (& $stepXaml 1 '<Run Text="@@Att.Step1a@@"/><Run FontFamily="Cascadia Mono, Consolas" Background="#F1F5F9" Text="diskmgmt.msc"/><Run Text="@@Att.Step1b@@"/>') +
             (& $stepXaml 2 '<Run Text="@@Att.Step2a@@"/><Run FontWeight="SemiBold" Text="@@Att.Step2b@@"/><Run Text="@@Att.Step2c@@"/>') +
             (& $stepXaml 3 '<Run Text="@@Att.Step3a@@"/><Run FontWeight="SemiBold" Text="@@Att.Step3b@@"/><Run Text="@@Att.Step3c@@"/>')
    if ($Empty) {
        $steps += & $stepXaml 4 '<Run Text="@@Att.Step4a@@"/><Run FontWeight="SemiBold" Text="@@Att.Step4b@@"/><Run Text="@@Att.Step4c@@"/>'
    }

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
          <TextBlock Text="@@Att.Title@@" FontSize="20" FontWeight="Bold" Foreground="White"/>
          <TextBlock Name="TxtVm" Foreground="#BFDBFE"/>
        </StackPanel>
      </StackPanel>
    </Border>

    <Border Style="{StaticResource Card}" Margin="16">
      <StackPanel>
        <TextBlock TextWrapping="Wrap" Margin="0,0,0,14">
          <Run FontWeight="SemiBold" Text="@@Att.Important@@"/><Run Text="@@Att.Intro@@"/>
        </TextBlock>
__STEPS__
        <Border Background="#F0FDF4" BorderBrush="#BBF7D0" BorderThickness="1" CornerRadius="6" Padding="12,8" Margin="0,4,0,0">
          <TextBlock Text="@@Att.NoRestart@@" Foreground="#166534"/>
        </Border>
        <Button Name="BtnOk" Style="{StaticResource Primary}" Content="@@Msg.Ok@@" HorizontalAlignment="Right" MinWidth="110" Margin="0,18,0,0" IsDefault="True"/>
      </StackPanel>
    </Border>
  </StackPanel>
</Window>
'@).Replace('__STEPS__', $steps)
    $w = $d.Window
    $d.Ui.TxtVm.Text = T 'Att.Vm' $VmName
    if ($Owner) { $w.Owner = $Owner } else { $w.WindowStartupLocation = 'CenterScreen' }
    $d.Ui.BtnOk.Add_Click({ $w.Close() })
    [void]$w.ShowDialog()
}

# ---------------------------------------------------------------- Guest mode (inside a VM): send files to the host
function Show-GuestWindow {
    $xamlText = ConvertTo-DynamicXaml @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="VM Transfer Disk" Width="820" Height="680" MinWidth="680" MinHeight="560"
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
    <Border Grid.Row="0" Padding="24,18">
      <Border.Background>
        <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
          <GradientStop Color="#1E3A8A" Offset="0"/>
          <GradientStop Color="#2563EB" Offset="1"/>
        </LinearGradientBrush>
      </Border.Background>
      <DockPanel>
        <Border DockPanel.Dock="Right" VerticalAlignment="Center" Background="#1E40AF" CornerRadius="8" Padding="3" ToolTip="@@Main.LangTip@@">
          <StackPanel Orientation="Horizontal">
            <Button Name="BtnLangDe" Style="{StaticResource LangBtn}" Content="DE"/>
            <Button Name="BtnLangEn" Style="{StaticResource LangBtn}" Content="EN" Margin="2,0,0,0"/>
          </StackPanel>
        </Border>
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="&#xE88E;" FontFamily="Segoe MDL2 Assets" FontSize="30" Foreground="White" VerticalAlignment="Center" Margin="0,0,14,0"/>
          <StackPanel>
            <TextBlock Text="VM Transfer Disk" FontSize="22" FontWeight="Bold" Foreground="White"/>
            <TextBlock Text="@@Guest.Subtitle@@" Foreground="#BFDBFE"/>
          </StackPanel>
        </StackPanel>
      </DockPanel>
    </Border>

    <Grid Grid.Row="1" Margin="16">
      <Grid.RowDefinitions>
        <RowDefinition Height="*"/>
        <RowDefinition Height="170"/>
      </Grid.RowDefinitions>
      <Border Grid.Row="0" Style="{StaticResource Card}" Margin="0,0,0,12">
        <DockPanel>
          <TextBlock DockPanel.Dock="Top" Text="@@Guest.Title@@" Style="{StaticResource CardTitle}"/>
          <TextBlock DockPanel.Dock="Top" Name="TxtGuestInfo" FontWeight="SemiBold" Foreground="#1E3A8A" Margin="0,0,0,6"/>
          <TextBlock DockPanel.Dock="Top" Text="@@Guest.Hint@@" Style="{StaticResource Hint}" Margin="0,0,0,12"/>

          <Button DockPanel.Dock="Bottom" Name="BtnSend" Style="{StaticResource Primary}" HorizontalAlignment="Right"
                  Margin="0,12,0,0" Content="@@Guest.Send@@"/>
          <DockPanel DockPanel.Dock="Bottom" Margin="0,12,0,0">
            <TextBlock DockPanel.Dock="Left" Text="@@Guest.SubFolder@@" VerticalAlignment="Center" Margin="0,0,8,0"/>
            <TextBox Name="TxtSubFolder"/>
          </DockPanel>
          <StackPanel DockPanel.Dock="Bottom" Orientation="Horizontal" Margin="0,10,0,0">
            <Button Name="BtnAddFolder" Style="{StaticResource Btn}" Content="@@Main.AddFolder@@"/>
            <Button Name="BtnAddFiles" Style="{StaticResource Btn}" Content="@@Main.AddFiles@@" Margin="8,0,0,0"/>
            <Button Name="BtnRemove" Style="{StaticResource Btn}" Content="@@Main.Remove@@" Margin="8,0,0,0"/>
            <TextBlock Style="{StaticResource Hint}" Text="@@Main.DropHint@@" VerticalAlignment="Center" Margin="12,0,0,0"/>
          </StackPanel>
          <ListBox Name="LstSources" AllowDrop="True" SelectionMode="Extended" BorderBrush="#CBD5E1" Padding="4"/>
        </DockPanel>
      </Border>

      <Border Grid.Row="1" Style="{StaticResource Card}" Padding="0">
        <Grid>
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
          </Grid.RowDefinitions>
          <DockPanel Grid.Row="0" Margin="14,10,14,6">
            <TextBlock Text="@@Main.Log@@" FontWeight="SemiBold"/>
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
    [xml]$gx = $xamlText.Replace('<!--STYLES-->', $Styles)
    $gw = [Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($gx))
    $g = @{}
    $gx.SelectNodes('//*[@Name]') | ForEach-Object { $g[$_.Name] = $gw.FindName($_.Name) }
    $state = @{ Sender = $null; Count = 0 }
    $info = Get-HyperVGuestInfo

    $log = { param([string]$msg) $g.TxtLog.AppendText(("[{0:HH:mm:ss}] {1}`r`n" -f (Get-Date), $msg)); $g.TxtLog.ScrollToEnd() }
    $refreshTexts = {
        Update-WindowTexts $gw
        Set-LanguageButtons $g.BtnLangDe $g.BtnLangEn
        $g.TxtGuestInfo.Text = T 'Guest.Info' $info.VmName $info.HostName
    }
    $setBusy = {
        param([bool]$b)
        foreach ($n in 'BtnSend', 'BtnAddFolder', 'BtnAddFiles', 'BtnRemove', 'TxtSubFolder', 'LstSources') { $g[$n].IsEnabled = -not $b }
        $g.Progress.IsIndeterminate = $b
        $g.Progress.Visibility = if ($b) { 'Visible' } else { 'Hidden' }
    }
    $addSources = { param([string[]]$paths) foreach ($p in $paths) { if ($p -and -not $g.LstSources.Items.Contains($p)) { [void]$g.LstSources.Items.Add($p) } } }

    $timer = [Windows.Threading.DispatcherTimer]::new()
    $timer.Interval = [TimeSpan]::FromMilliseconds(300)
    $timer.Add_Tick({
        $sender = $state.Sender
        $ev = $null; $noHost = $false; $err = $null
        while ($sender.Events.TryDequeue([ref]$ev)) {
            $evArgs = @($ev | Select-Object -Skip 1)
            & $log (T $ev[0] @evArgs)
            if ($ev[0] -eq 'Send.NoHost') { $noHost = $true }
            if ($ev[0] -eq 'Send.Error') { $err = $ev[1] }
            if ($ev[0] -eq 'Send.Done') { $state.Count = $ev[1] }
        }
        if (-not $sender.Done) { return }
        $timer.Stop()
        & $setBusy $false
        if ($sender.Success) {
            Show-StyledMessage -Title (T 'Guest.DoneTitle') -Kind Info -Owner $gw -Message (T 'Guest.Done' $state.Count) | Out-Null
            $g.LstSources.Items.Clear()
        } elseif ($noHost) {
            Show-StyledMessage -Title (T 'Guest.NoHostTitle') -Kind Warning -Owner $gw -Message (T 'Guest.NoHost') | Out-Null
        } else {
            Show-StyledMessage -Title (T 'Guest.FailedTitle') -Kind Error -Owner $gw -Message ([string]$err + "`n`n" + (T 'Guest.FailedHint')) | Out-Null
        }
    })

    $g.BtnLangDe.Add_Click({ Set-UiLanguage 'de'; Save-UiLanguage 'de'; & $refreshTexts })
    $g.BtnLangEn.Add_Click({ Set-UiLanguage 'en'; Save-UiLanguage 'en'; & $refreshTexts })
    $g.BtnAddFolder.Add_Click({
        $dlg = [Windows.Forms.FolderBrowserDialog]::new()
        if ($dlg.ShowDialog() -eq 'OK') { & $addSources $dlg.SelectedPath }
    })
    $g.BtnAddFiles.Add_Click({
        $dlg = [Microsoft.Win32.OpenFileDialog]::new()
        $dlg.Multiselect = $true
        if ($dlg.ShowDialog()) { & $addSources $dlg.FileNames }
    })
    $g.BtnRemove.Add_Click({ @($g.LstSources.SelectedItems) | ForEach-Object { $g.LstSources.Items.Remove($_) } })
    $g.LstSources.Add_DragOver({
        param($s, $e)
        $e.Effects = if ($e.Data.GetDataPresent([Windows.DataFormats]::FileDrop)) { 'Copy' } else { 'None' }
        $e.Handled = $true
    })
    $g.LstSources.Add_Drop({ param($s, $e) & $addSources $e.Data.GetData([Windows.DataFormats]::FileDrop) })
    $g.BtnSend.Add_Click({
        if ($g.LstSources.Items.Count -eq 0) {
            Show-StyledMessage -Title (T 'Msg.NoDataTitle') -Kind Info -Owner $gw -Message (T 'Msg.NoData') | Out-Null
            return
        }
        & $setBusy $true
        $state.Sender = Start-DirectSender -Paths ([string[]]@($g.LstSources.Items)) -SubFolder $g.TxtSubFolder.Text.Trim()
        $timer.Start()
    })
    $gw.Add_Closing({
        param($s, $e)
        if ($state.Sender -and -not $state.Sender.Done) {
            Show-StyledMessage -Title (T 'Msg.BusyTitle') -Kind Warning -Owner $gw -Message (T 'Msg.Busy') | Out-Null
            $e.Cancel = $true
        }
    })

    # window/taskbar icon from the EXE
    try {
        $exe = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
        if ($exe -notmatch '\\(powershell|pwsh|powershell_ise)\.exe$') {
            Add-Type -AssemblyName System.Drawing
            $ico = [Drawing.Icon]::ExtractAssociatedIcon($exe)
            $gw.Icon = [Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon(
                $ico.Handle, [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions())
        }
    } catch { }

    & $refreshTexts
    & $log (T 'Guest.Ready')
    [void]$gw.ShowDialog()
}

# Inside a Hyper-V VM (no Hyper-V on this machine): guest mode instead of the host window
if ($Mode -eq 'Guest' -or (-not $Mode -and -not $UseWmi -and -not (Test-VmHostSafe) -and (Test-VmGuestSafe))) {
    if ($script:directError) {
        Show-StyledMessage -Title (T 'Direct.UnavailableTitle') -Kind Error -Message (T 'Direct.Unavailable' $script:directError) | Out-Null
        return
    }
    Show-GuestWindow
    return
}

$useWmiMode = [bool]$UseWmi
if (-not $useWmiMode -and -not (Get-Module -ListAvailable -Name Hyper-V)) {
    switch (Show-ModuleMissingDialog) {
        'Cmdlets' { }
        'WMI'     { $useWmiMode = $true }
        default   { return }
    }
}

# Load Hyper-V access (module or WMI)
try {
    New-Module -Name HyperVBackend -ScriptBlock ([scriptblock]::Create($BackendScript)) | Import-Module -Global
    Initialize-HvBackend -Wmi:$useWmiMode
} catch {
    Show-StyledMessage -Title (T 'Msg.HvTitle') -Kind Error -Message $_.Exception.Message | Out-Null
    return
}

# ---------------------------------------------------------------- Main window
$mainXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="VM Transfer Disk" Width="980" Height="800" MinWidth="820" MinHeight="660"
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
      <DockPanel>
        <Border DockPanel.Dock="Right" VerticalAlignment="Center" Background="#1E40AF" CornerRadius="8" Padding="3"
                ToolTip="@@Main.LangTip@@">
          <StackPanel Orientation="Horizontal">
            <Button Name="BtnLangDe" Style="{StaticResource LangBtn}" Content="DE"/>
            <Button Name="BtnLangEn" Style="{StaticResource LangBtn}" Content="EN" Margin="2,0,0,0"/>
          </StackPanel>
        </Border>
        <StackPanel Orientation="Horizontal">
        <TextBlock Text="&#xE88E;" FontFamily="Segoe MDL2 Assets" FontSize="30" Foreground="White" VerticalAlignment="Center" Margin="0,0,14,0"/>
        <StackPanel>
          <TextBlock Text="VM Transfer Disk" FontSize="22" FontWeight="Bold" Foreground="White"/>
          <TextBlock Text="@@Main.Subtitle@@" Foreground="#BFDBFE"/>
        </StackPanel>
        <Border Name="BadgeWmi" Visibility="Collapsed" Background="#F59E0B" CornerRadius="10" Padding="10,3"
                Margin="18,0,0,0" VerticalAlignment="Center" ToolTip="@@Main.WmiBadgeTip@@">
          <TextBlock Text="@@Main.WmiBadge@@" Foreground="White" FontWeight="Bold" FontSize="12"/>
        </Border>
        </StackPanel>
      </DockPanel>
    </Border>

    <Grid Grid.Row="1" Margin="16">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="190"/>
      </Grid.RowDefinitions>

      <!-- VM selection -->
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

          <TextBlock Grid.Row="0" Grid.Column="0" Text="@@Main.VmLabel@@" VerticalAlignment="Center" FontWeight="SemiBold" Margin="0,0,16,0"/>
          <StackPanel Grid.Row="0" Grid.Column="1" Orientation="Horizontal">
            <ComboBox Name="CmbVm" Width="320" Padding="8,6"/>
            <Border Name="BadgeState" CornerRadius="10" Padding="10,3" Margin="10,0,0,0" VerticalAlignment="Center" Background="#E2E8F0">
              <TextBlock Name="TxtState" FontSize="12" FontWeight="SemiBold"/>
            </Border>
            <Button Name="BtnRefresh" Style="{StaticResource Btn}" Margin="10,0,0,0" ToolTip="@@Main.RefreshTip@@">
              <TextBlock Text="&#xE72C;" FontFamily="Segoe MDL2 Assets"/>
            </Button>
          </StackPanel>

          <TextBlock Grid.Row="1" Grid.Column="0" Text="@@Main.VhdxLabel@@" VerticalAlignment="Center" FontWeight="SemiBold" Margin="0,12,16,0"/>
          <TextBox Grid.Row="1" Grid.Column="1" Name="TxtPath" Margin="0,12,0,0"/>

          <StackPanel Grid.Row="2" Grid.Column="1" Orientation="Horizontal" Margin="0,10,0,0">
            <Ellipse Name="DotStatus" Width="10" Height="10" Fill="#94A3B8" VerticalAlignment="Center" Margin="0,0,8,0"/>
            <TextBlock Name="TxtStatus" Foreground="#475569"/>
          </StackPanel>
        </Grid>
      </Border>

      <!-- Tabs: transfer disk / direct from the VM -->
      <Border Grid.Row="1" Background="#E2E8F0" CornerRadius="8" Padding="3" HorizontalAlignment="Left" Margin="0,0,0,12">
        <StackPanel Orientation="Horizontal">
          <Button Name="BtnTabDisk" Style="{StaticResource TabBtn}" Content="@@Tab.Disk@@"/>
          <Button Name="BtnTabDirect" Style="{StaticResource TabBtn}" Content="@@Tab.Direct@@" Margin="2,0,0,0"/>
        </StackPanel>
      </Border>

      <!-- Actions with the transfer disk -->
      <Grid Name="PnlDisk" Grid.Row="2" Margin="0,0,0,12">
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="3*"/>
          <ColumnDefinition Width="12"/>
          <ColumnDefinition Width="2*"/>
        </Grid.ColumnDefinitions>

        <!-- Attach -->
        <Border Grid.Column="0" Style="{StaticResource Card}">
          <DockPanel>
            <TextBlock DockPanel.Dock="Top" Text="@@Main.AttachTitle@@" Style="{StaticResource CardTitle}"/>
            <StackPanel DockPanel.Dock="Top" Margin="0,0,0,10">
              <RadioButton Name="RbTo" GroupName="Mode" Content="@@Main.ModeTo@@" IsChecked="True" Margin="0,0,0,4"/>
              <RadioButton Name="RbFrom" GroupName="Mode" Content="@@Main.ModeFrom@@"/>
            </StackPanel>

            <Button DockPanel.Dock="Bottom" Name="BtnAttach" Style="{StaticResource Primary}" HorizontalAlignment="Right"
                    Margin="0,12,0,0" Content="@@Main.AttachButton@@"/>

            <StackPanel DockPanel.Dock="Bottom" Orientation="Horizontal" Margin="0,12,0,0">
              <TextBlock Text="@@Main.Label@@" VerticalAlignment="Center" Margin="0,0,8,0"/>
              <TextBox Name="TxtLabel" Text="TRANSFER" Width="120"/>
              <CheckBox Name="ChkAutoSize" Content="@@Main.AutoSize@@" IsChecked="True" Margin="16,0,8,0"/>
              <TextBox Name="TxtSize" Text="10" Width="60" IsEnabled="False"/>
            </StackPanel>

            <StackPanel Name="PnlSourceButtons" DockPanel.Dock="Bottom" Orientation="Horizontal" Margin="0,10,0,0">
              <Button Name="BtnAddFolder" Style="{StaticResource Btn}" Content="@@Main.AddFolder@@"/>
              <Button Name="BtnAddFiles" Style="{StaticResource Btn}" Content="@@Main.AddFiles@@" Margin="8,0,0,0"/>
              <Button Name="BtnRemove" Style="{StaticResource Btn}" Content="@@Main.Remove@@" Margin="8,0,0,0"/>
              <TextBlock Style="{StaticResource Hint}" Text="@@Main.DropHint@@" VerticalAlignment="Center" Margin="12,0,0,0"/>
            </StackPanel>

            <Grid>
              <ListBox Name="LstSources" AllowDrop="True" SelectionMode="Extended" BorderBrush="#CBD5E1" Padding="4"/>
              <Border Name="PnlEmptyHint" Visibility="Collapsed" Background="#EFF6FF" CornerRadius="6" Padding="14,12" VerticalAlignment="Top">
                <TextBlock Text="@@Main.EmptyHint@@" TextWrapping="Wrap"/>
              </Border>
            </Grid>
          </DockPanel>
        </Border>

        <!-- Detach -->
        <Border Grid.Column="2" Style="{StaticResource Card}">
          <DockPanel>
            <TextBlock DockPanel.Dock="Top" Text="@@Main.DetachTitle@@" Style="{StaticResource CardTitle}"/>
            <Button DockPanel.Dock="Bottom" Name="BtnDetach" Style="{StaticResource Danger}" Content="@@Main.DetachButton@@" HorizontalAlignment="Right" Margin="0,12,0,0"/>
            <StackPanel>
              <TextBlock Style="{StaticResource Hint}" Margin="0,0,0,12"
                         Text="@@Main.DetachHint@@"/>
              <CheckBox Name="ChkCopyBack" Content="@@Main.CopyBack@@"/>
              <DockPanel Margin="0,4,0,8">
                <Button DockPanel.Dock="Right" Name="BtnBrowseBack" Style="{StaticResource Btn}" Content="…" Margin="6,0,0,0" IsEnabled="False"/>
                <TextBox Name="TxtCopyBack" IsEnabled="False"/>
              </DockPanel>
              <CheckBox Name="ChkKeep" Content="@@Main.KeepFile@@"/>
            </StackPanel>
          </DockPanel>
        </Border>
      </Grid>

      <!-- Direct transfer from the VM -->
      <Border Name="PnlDirect" Grid.Row="2" Style="{StaticResource Card}" Margin="0,0,0,12" Visibility="Collapsed">
        <StackPanel>
          <TextBlock Text="@@Direct.Title@@" Style="{StaticResource CardTitle}"/>
          <TextBlock Text="@@Direct.Hint@@" TextWrapping="Wrap" Margin="0,0,0,16"/>
          <TextBlock Text="@@Direct.TargetLabel@@" FontWeight="SemiBold" Margin="0,0,0,4"/>
          <DockPanel Margin="0,0,0,16">
            <Button DockPanel.Dock="Right" Name="BtnBrowseRecv" Style="{StaticResource Btn}" Content="…" Margin="6,0,0,0"/>
            <TextBox Name="TxtRecvFolder"/>
          </DockPanel>
          <DockPanel>
            <Button DockPanel.Dock="Right" Name="BtnReceive" Style="{StaticResource Primary}" Content="@@Direct.Start@@" MinWidth="170"/>
            <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
              <Ellipse Name="DotRecv" Width="10" Height="10" Fill="#94A3B8" VerticalAlignment="Center" Margin="0,0,8,0"/>
              <TextBlock Name="TxtRecvStatus" Foreground="#475569" TextWrapping="Wrap"/>
            </StackPanel>
          </DockPanel>
          <TextBlock Text="@@Direct.Requirements@@" Style="{StaticResource Hint}" Margin="0,18,0,0"/>
        </StackPanel>
      </Border>

      <!-- Log -->
      <Border Grid.Row="3" Style="{StaticResource Card}" Padding="0">
        <Grid>
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
          </Grid.RowDefinitions>
          <DockPanel Grid.Row="0" Margin="14,10,14,6">
            <TextBlock Text="@@Main.Log@@" FontWeight="SemiBold"/>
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
# Texts of the main window are DynamicResources (L_<key>), so the language can be switched live
$mainXaml = ConvertTo-DynamicXaml $mainXaml
[xml]$xaml = $mainXaml.Replace('<!--STYLES-->', $Styles)

$window = [Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($xaml))
# Window/taskbar icon from the EXE (only when started as EXE)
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
# ---------------------------------------------------------------- Helpers
$script:busy = $false

function Switch-UiLanguage([string]$Lang) {
    Set-UiLanguage $Lang
    Save-UiLanguage $Lang
    Update-WindowTexts $window
    Set-LanguageButtons $ui.BtnLangDe $ui.BtnLangEn
    Update-Status
    Update-ReceiveUi
}

function Write-Log([string]$msg) {
    $line = "[{0:HH:mm:ss}] {1}`r`n" -f (Get-Date), $msg
    $ui.TxtLog.AppendText($line)
    $ui.TxtLog.ScrollToEnd()
}

function Get-SelectedVmName { [string]$ui.CmbVm.SelectedItem }

function Update-VmList {
    $current = Get-SelectedVmName
    $ui.CmbVm.Items.Clear()
    try {
        Get-HvVm | Sort-Object Name | ForEach-Object { [void]$ui.CmbVm.Items.Add($_.Name) }
    } catch {
        Write-Log (T 'Log.Error' $_.Exception.Message)
    }
    if ($current -and $ui.CmbVm.Items.Contains($current)) { $ui.CmbVm.SelectedItem = $current }
    elseif ($ui.CmbVm.Items.Count) { $ui.CmbVm.SelectedIndex = 0 }
}

function Update-Status {
    $name = Get-SelectedVmName
    $path = $ui.TxtPath.Text.Trim()
    $attached = $null; $exists = $false

    $vm = $null
    if ($name) { try { $vm = Get-HvVm -Name $name } catch { Write-Log (T 'Log.Error' $_.Exception.Message) } }
    if ($vm) {
        $ui.TxtState.Text = "$($vm.State)"
        $ui.BadgeState.Background = & $brush $(if ($vm.State -eq 'Running') { '#DCFCE7' } else { '#E2E8F0' })
        $ui.TxtState.Foreground  = & $brush $(if ($vm.State -eq 'Running') { '#166534' } else { '#334155' })
        if ($path) {
            try { $attached = Get-HvAttachedDisk $vm $path } catch { Write-Log (T 'Log.Error' $_.Exception.Message) }
            $exists = Test-Path $path
        }
    } else {
        $ui.TxtState.Text = ''
    }

    if ($attached) {
        $ui.TxtStatus.Text = T 'Status.Attached' $attached.ControllerType $attached.ControllerNumber $attached.ControllerLocation
        $ui.DotStatus.Fill = & $brush '#16A34A'
    } elseif ($exists) {
        $ui.TxtStatus.Text = T 'Status.Exists'
        $ui.DotStatus.Fill = & $brush '#F59E0B'
    } else {
        $ui.TxtStatus.Text = T 'Status.None'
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
    if (Get-Command Update-ReceiveUi -ErrorAction SilentlyContinue) { Update-ReceiveUi }
}

function Add-Sources([string[]]$paths) {
    foreach ($p in $paths) { if ($p -and -not $ui.LstSources.Items.Contains($p)) { [void]$ui.LstSources.Items.Add($p) } }
}

# ---------------------------------------------------------------- Run the core script in the background
$timer = [Windows.Threading.DispatcherTimer]::new()
$timer.Interval = [TimeSpan]::FromMilliseconds(200)

function Receive-CoreOutput {
    $s = $script:job.Streams
    while ($script:infoIdx -lt $s.Information.Count) { Write-Log $s.Information[$script:infoIdx].MessageData.ToString(); $script:infoIdx++ }
    while ($script:warnIdx -lt $s.Warning.Count)     { Write-Log (T 'Log.Warning' $s.Warning[$script:warnIdx].Message); $script:warnIdx++ }
}

function Start-Core([hashtable]$params) {
    Set-Busy $true
    if ($useWmiMode) { $params.UseWmi = $true }
    $params.Language = Get-UiLanguage
    $script:rs = [runspacefactory]::CreateRunspace()
    $script:rs.Open()
    $init = [PowerShell]::Create()
    $init.Runspace = $script:rs
    [void]$init.AddScript(@'
param($loc, $backend)
New-Module -Name Localization -ScriptBlock ([scriptblock]::Create($loc)) | Import-Module -Global
New-Module -Name HyperVBackend -ScriptBlock ([scriptblock]::Create($backend)) | Import-Module -Global
'@).AddArgument($LocScript).AddArgument($BackendScript)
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
        foreach ($e in $script:job.Streams.Error) { Write-Log (T 'Log.Error' $e) }
        Write-Log (T 'Log.Success')
        if ($script:lastAction -eq 'Attach') { Show-AttachedDialog $script:lastVm $window -Empty:$script:lastEmpty }
    } catch {
        Receive-CoreOutput
        $ex = $_.Exception; while ($ex.InnerException) { $ex = $ex.InnerException }
        Write-Log (T 'Log.Error' $ex.Message)
        Show-StyledMessage -Title (T 'Msg.FailedTitle') -Kind Error -Message $ex.Message -Owner $window | Out-Null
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
$ui.CmbVm.Add_SelectionChanged({ if (Get-Command Update-ReceiveUi -ErrorAction SilentlyContinue) { Update-ReceiveUi } })
$ui.BtnLangDe.Add_Click({ Switch-UiLanguage 'de' })
$ui.BtnLangEn.Add_Click({ Switch-UiLanguage 'en' })
$ui.BtnRefresh.Add_Click({ Update-VmList; Update-Status })

$ui.BtnAddFolder.Add_Click({
    $dlg = [Windows.Forms.FolderBrowserDialog]::new()
    $dlg.Description = T 'Dlg.FolderSource'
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

# Direction: copy data into the VM, or attach an empty disk to get data out of it
function Set-TransferMode {
    $from = [bool]$ui.RbFrom.IsChecked
    $ui.LstSources.Visibility       = if ($from) { 'Collapsed' } else { 'Visible' }
    $ui.PnlEmptyHint.Visibility     = if ($from) { 'Visible' } else { 'Collapsed' }
    $ui.PnlSourceButtons.Visibility = if ($from) { 'Collapsed' } else { 'Visible' }
    $ui.BtnAttach.SetResourceReference([Windows.Controls.ContentControl]::ContentProperty,
        $(if ($from) { 'L_Main_AttachEmptyButton' } else { 'L_Main_AttachButton' }))
    if ($from) {
        # empty disk: the size has to be given, and the data comes back via copy-back
        $ui.ChkAutoSize.IsChecked = $false
        $ui.ChkAutoSize.IsEnabled = $false
        $ui.TxtSize.IsEnabled = $true
        if ($ui.TxtSize.Text -eq '10') { $ui.TxtSize.Text = '20' }
        $ui.ChkCopyBack.IsChecked = $true
        $ui.TxtCopyBack.IsEnabled = $true
        $ui.BtnBrowseBack.IsEnabled = $true
    } else {
        $ui.ChkAutoSize.IsEnabled = $true
        $ui.TxtSize.IsEnabled = -not $ui.ChkAutoSize.IsChecked
    }
}
$ui.RbTo.Add_Checked({ Set-TransferMode })
$ui.RbFrom.Add_Checked({ Set-TransferMode })
$ui.ChkCopyBack.Add_Click({
    $on = [bool]$ui.ChkCopyBack.IsChecked
    $ui.TxtCopyBack.IsEnabled = $on; $ui.BtnBrowseBack.IsEnabled = $on
})
$ui.BtnBrowseBack.Add_Click({
    $dlg = [Windows.Forms.FolderBrowserDialog]::new()
    $dlg.Description = T 'Dlg.FolderBack'
    if ($dlg.ShowDialog() -eq 'OK') { $ui.TxtCopyBack.Text = $dlg.SelectedPath }
})

$ui.BtnAttach.Add_Click({
    $empty = [bool]$ui.RbFrom.IsChecked
    if (-not $empty -and $ui.LstSources.Items.Count -eq 0) {
        Show-StyledMessage -Title (T 'Msg.NoDataTitle') -Kind Info -Owner $window -Message (T 'Msg.NoData') | Out-Null
        return
    }
    $size = 0
    if (-not $ui.ChkAutoSize.IsChecked -and (-not [int]::TryParse($ui.TxtSize.Text, [ref]$size) -or $size -le 0)) {
        Show-StyledMessage -Title (T 'Msg.SizeTitle') -Kind Warning -Owner $window -Message (T 'Msg.Size') | Out-Null
        return
    }
    Write-Log (T 'Log.AttachStart' (Get-SelectedVmName))
    $script:lastAction = 'Attach'
    $script:lastVm = Get-SelectedVmName
    $script:lastEmpty = $empty
    Start-Core @{
        VMName   = Get-SelectedVmName
        Source   = $(if ($empty) { [string[]]@() } else { [string[]]@($ui.LstSources.Items) })
        SizeGB   = $size
        Label    = $ui.TxtLabel.Text.Trim()
        VhdxPath = $ui.TxtPath.Text.Trim()
    }
})

$ui.BtnDetach.Add_Click({
    $p = @{ VMName = Get-SelectedVmName; Detach = $true; VhdxPath = $ui.TxtPath.Text.Trim() }
    if ($ui.ChkCopyBack.IsChecked) {
        if (-not $ui.TxtCopyBack.Text.Trim()) {
            Show-StyledMessage -Title (T 'Msg.CopyBackTitle') -Kind Info -Owner $window -Message (T 'Msg.CopyBack') | Out-Null
            return
        }
        $p.CopyBackTo = $ui.TxtCopyBack.Text.Trim()
    }
    if ($ui.ChkKeep.IsChecked) { $p.KeepFile = $true }
    $msg = (T 'Msg.DetachBase' $p.VMName) +
           $(if ($p.CopyBackTo) { T 'Msg.DetachCopy' $p.CopyBackTo } else { '' }) +
           $(if ($p.KeepFile) { T 'Msg.DetachKeep' } else { T 'Msg.DetachDelete' }) +
           "`n`n" + (T 'Msg.DetachClose')
    if (-not (Show-StyledMessage -Title (T 'Msg.DetachTitle') -Kind Question -Message $msg -YesText (T 'Msg.DetachYes') -Danger -Owner $window)) { return }
    Write-Log (T 'Log.DetachStart' $p.VMName)
    $script:lastAction = 'Detach'
    Start-Core $p
})

# ---------------------------------------------------------------- Tabs and direct transfer (host)
function Set-MainTab([string]$Tab) {
    $direct = $Tab -eq 'Direct'
    $ui.PnlDisk.Visibility   = if ($direct) { 'Collapsed' } else { 'Visible' }
    $ui.PnlDirect.Visibility = if ($direct) { 'Visible' } else { 'Collapsed' }
    foreach ($b in @(@{ Btn = $ui.BtnTabDisk; On = -not $direct }, @{ Btn = $ui.BtnTabDirect; On = $direct })) {
        $b.Btn.Background = & $brush $(if ($b.On) { '#FFFFFF' } else { '#00FFFFFF' })
        $b.Btn.Foreground = & $brush $(if ($b.On) { '#1E3A8A' } else { '#334155' })
    }
}
$ui.BtnTabDisk.Add_Click({ Set-MainTab 'Disk' })
$ui.BtnTabDirect.Add_Click({ Set-MainTab 'Direct' })

$script:receiver = $null
$script:receiverVm = ''
$ui.TxtRecvFolder.Text = Join-Path ([Environment]::GetFolderPath('Desktop')) 'VM-Transfer'

function Update-ReceiveUi {
    $on = [bool]$script:receiver
    $ui.BtnReceive.SetResourceReference([Windows.Controls.ContentControl]::ContentProperty, $(if ($on) { 'L_Direct_Stop' } else { 'L_Direct_Start' }))
    $ui.BtnReceive.Background = & $brush $(if ($on) { '#DC2626' } else { '#2563EB' })
    $ui.TxtRecvStatus.Text = if ($on) { T 'Direct.On' $script:receiverVm $ui.TxtRecvFolder.Text } else { T 'Direct.Off' }
    $ui.DotRecv.Fill = & $brush $(if ($on) { '#16A34A' } else { '#94A3B8' })
    foreach ($c in 'TxtRecvFolder', 'BtnBrowseRecv', 'CmbVm', 'BtnRefresh') { $ui[$c].IsEnabled = -not $on -and -not $script:busy }
    $ui.BtnReceive.IsEnabled = $on -or ([bool](Get-SelectedVmName) -and -not $script:directError)
    if ($script:directError) {
        $ui.TxtRecvStatus.Text = T 'Direct.Unavailable' $script:directError
        $ui.DotRecv.Fill = & $brush '#DC2626'
    }
}

function Stop-Receiving {
    if ($script:receiver) {
        $script:receiver.Stop()
        Receive-ReceiverEvents
        $script:receiver = $null
        $recvTimer.Stop()
        Write-Log (T 'Log.RecvStop')
    }
    Update-ReceiveUi
}

function Receive-ReceiverEvents {
    if (-not $script:receiver) { return }
    $ev = $null
    $failed = $false
    while ($script:receiver.Events.TryDequeue([ref]$ev)) {
        $key = $ev[0]
        $evArgs = @($ev | Select-Object -Skip 1)
        Write-Log (T $key @evArgs)
        if ($key -eq 'Recv.Failed') { $failed = $true }
    }
    if ($failed) { Stop-Receiving }
}

$recvTimer = [Windows.Threading.DispatcherTimer]::new()
$recvTimer.Interval = [TimeSpan]::FromMilliseconds(300)
$recvTimer.Add_Tick({ Receive-ReceiverEvents })

$ui.BtnBrowseRecv.Add_Click({
    $dlg = [Windows.Forms.FolderBrowserDialog]::new()
    $dlg.Description = T 'Direct.TargetLabel'
    if ($dlg.ShowDialog() -eq 'OK') { $ui.TxtRecvFolder.Text = $dlg.SelectedPath }
})

$ui.BtnReceive.Add_Click({
    if ($script:receiver) { Stop-Receiving; return }
    $folder = $ui.TxtRecvFolder.Text.Trim()
    if (-not $folder) {
        Show-StyledMessage -Title (T 'Direct.NoFolderTitle') -Kind Info -Owner $window -Message (T 'Direct.NoFolder') | Out-Null
        return
    }
    try {
        $vm = Get-HvVm -Name (Get-SelectedVmName)
        $script:receiver = Start-DirectReceiver -VmId ([guid]$vm.Id) -TargetFolder $folder
        $script:receiverVm = $vm.Name
        $recvTimer.Start()
        Write-Log (T 'Log.RecvStart' $vm.Name $folder)
    } catch {
        $script:receiver = $null
        $ex = $_.Exception; while ($ex.InnerException) { $ex = $ex.InnerException }
        Write-Log (T 'Log.Error' $ex.Message)
        Show-StyledMessage -Title (T 'Direct.FailedTitle') -Kind Error -Owner $window -Message $ex.Message | Out-Null
    }
    Update-ReceiveUi
})

$window.Add_Closing({
    param($s, $e)
    if ($script:busy) {
        Show-StyledMessage -Title (T 'Msg.BusyTitle') -Kind Warning -Owner $window -Message (T 'Msg.Busy') | Out-Null
        $e.Cancel = $true
        return
    }
    if ($script:receiver) { $script:receiver.Stop() }
})

# ---------------------------------------------------------------- Start
Update-WindowTexts $window
Set-LanguageButtons $ui.BtnLangDe $ui.BtnLangEn
Set-MainTab 'Disk'
Update-ReceiveUi
if ($useWmiMode) {
    $ui.BadgeWmi.Visibility = 'Visible'
    Write-Log (T 'Log.WmiActive')
}
Update-VmList
Update-Status
Write-Log (T 'Log.Ready')
[void]$window.ShowDialog()
