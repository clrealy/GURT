# gurt for Windows: every app lives in WSL (Linux inside Windows). This is the front door: `gurt <anything>` in
# PowerShell or cmd runs Linux gurt inside WSL, and gurt offers to set WSL up the first time you need it.
#   gurt install firefox        Linux gurt in WSL installs it (its window opens on Windows through WSLg)
#   gurt install apt/cowsay  aur/yay  flatpak/org.gimp.GIMP   any source Linux gurt has
# GURT's app (a native Windows program) runs this too, and reads WSL's files through \\wsl$\<distro>.
# Plain ASCII on purpose: Windows PowerShell 5.1 reads a file without a BOM as ANSI.
$ErrorActionPreference = 'Stop'
$GURT_VERSION = '1.5.0'

$GHome  = if ($env:GURT_HOME) { $env:GURT_HOME } else { Join-Path $env:LOCALAPPDATA 'gurt' }
$Bin    = Join-Path $GHome 'bin'
$Repo   = if ($env:GURT_REPO_DIR) { $env:GURT_REPO_DIR } else { Join-Path $GHome 'repo' }
$Cache  = Join-Path $GHome 'cache'
$RepoUrl = if ($env:GURT_REPO_URL) { $env:GURT_REPO_URL } else { 'https://github.com/clrealy/GURT' }
$Raw    = if ($env:GURT_RAW) { $env:GURT_RAW } else { 'https://raw.githubusercontent.com/clrealy/GURT/main' }
$Distro = if ($env:GURT_WSL_DISTRO) { $env:GURT_WSL_DISTRO } else { '' }
# what GURT's app (and CI) set for gurt: passed on into WSL
$PassEnv = @('GURT_GUI', 'GURT_APP_JOB', 'GURT_PLAIN', 'NO_COLOR', 'GURT_ALLOW_ROOT', 'GURT_REFRESH', 'GURT_NO_WIZARD', 'GURT_APP_SILENT')
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { $null = $_ }
$Script:Yes = $false

function Say($m)  { Write-Host "==> $m" -ForegroundColor Green }
function Info($m) { Write-Host "  -> $m" }
function Die($m)  { Write-Host "==> nah: $m" -ForegroundColor Red; exit 1 }
function Ask($q) {
  if ($Script:Yes) { return $true }
  if (-not [Environment]::UserInteractive -or [Console]::IsInputRedirected) { return $true }
  $a = Read-Host ":: $q [Y/n]"
  return ($a -eq '' -or $a -match '^[yY]')
}
function Have($cmd) { return [bool](Get-Command $cmd -ErrorAction SilentlyContinue) }

# -- Main GURT on the Windows side: only so GURT's app has the app list before WSL is set up --
function Sync-Main {
  if (Have git) {
    if (Test-Path (Join-Path $Repo '.git')) { Say 'syncing main GURT repo'; & git -C $Repo pull -q --ff-only; return }
    if (Test-Path $Repo) { Remove-Item -Recurse -Force $Repo }
    Say "cloning main GURT repo from $RepoUrl"
    # just the recipes and the lists: the site has a folder too deep for Windows paths
    & git clone -q --depth 1 --filter=blob:none --sparse "$RepoUrl.git" $Repo
    & git -C $Repo sparse-checkout set packages dirt
    return
  }
  Say 'downloading main GURT (no git here, so the zip)'
  New-Item -ItemType Directory -Force -Path $Cache | Out-Null
  $zip = Join-Path $Cache 'repo.zip'
  Invoke-WebRequest -UseBasicParsing -Uri "$RepoUrl/archive/refs/heads/main.zip" -OutFile $zip
  $new = "$Repo.new"; if (Test-Path $new) { Remove-Item -Recurse -Force $new }
  New-Item -ItemType Directory -Force -Path $new | Out-Null
  # Windows' own tar reads zips, and can take just the recipes + lists
  & tar.exe -xf $zip -C $new --strip-components=1 '*/packages/*' '*/*.map' 2>$null
  if (-not (Test-Path (Join-Path $new 'packages'))) { Die "couldn't unpack Main GURT" }
  if (Test-Path $Repo) { Remove-Item -Recurse -Force $Repo }
  Move-Item $new $Repo
  Remove-Item -Force $zip
}

# -- WSL --
$Lxss = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss'
function WSL-Distros {
  # from the registry, never `wsl.exe --list`: without WSL, wsl.exe is a stub that waits for "press any key to install"
  if (-not (Test-Path $Lxss)) { return @() }
  return @(Get-ChildItem $Lxss -ErrorAction SilentlyContinue | ForEach-Object { (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).DistributionName } | Where-Object { $_ })
}
function WSL-Name { # the distro gurt uses: GURT_WSL_DISTRO, else your default one
  if ($Distro) { return $Distro }
  if (-not (Test-Path $Lxss)) { return '' }
  $def = (Get-ItemProperty $Lxss -ErrorAction SilentlyContinue).DefaultDistribution
  if ($def) { $n = (Get-ItemProperty (Join-Path $Lxss $def) -ErrorAction SilentlyContinue).DistributionName; if ($n) { return $n } }
  return (WSL-Distros | Select-Object -First 1)
}
function WSL-Args { $env:WSL_UTF8 = '1'; if ($Distro) { return @('-d', $Distro) } else { return @() } }
function WSL-HasGurt { $a = WSL-Args; & wsl.exe @a -e sh -c 'command -v gurt >/dev/null' 2>$null; return ($LASTEXITCODE -eq 0) }
function WSL-Ready { return ((WSL-Distros).Count -gt 0 -and (WSL-HasGurt)) }
function Ensure-WSL {
  if (-not (Have wsl.exe)) { Die 'this Windows has no WSL, and GURT runs apps in it (Windows 10 2004+ or Windows 11)' }
  $d = WSL-Distros
  if ($d.Count -eq 0) {
    # WSL wants admin + maybe a reboot: from a terminal (or GURT's app, which shows Windows' admin prompt), never from a script
    if (-not $env:GURT_GUI -and ([Console]::IsInputRedirected -or -not [Environment]::UserInteractive)) {
      Die "GURT runs apps in WSL, which isn't set up. run any gurt install in PowerShell and gurt offers to set WSL up"
    }
    $Script:Yes = $false
    if (-not (Ask 'GURT runs apps in WSL (Linux inside Windows), and it isn''t set up. set up WSL + Ubuntu now? (Windows asks for admin, may want a reboot)')) { Die 'no WSL, no apps' }
    Start-Process wsl.exe -ArgumentList '--install', '-d', 'Ubuntu' -Verb RunAs -Wait
    Say 'WSL is installing. when it is done:'
    Info 'reboot if Windows asks you to'
    Info "open 'Ubuntu' from the Start menu once and make your Linux username + password"
    Info 'then do the same thing again'
    exit 1
  }
  if ($Distro -and $d -notcontains $Distro) { Die "no WSL distro called '$Distro' (you have: $($d -join ', '))" }
  if (-not (WSL-HasGurt)) {
    Say 'setting up gurt inside WSL (it may ask for your Linux password)'
    $a = WSL-Args
    & wsl.exe @a -e bash -lc "command -v curl >/dev/null || { sudo apt-get update -qq && sudo apt-get install -y -qq curl git; }; curl -fsSL '$Raw/install.sh' | GURT_WIZARD=0 sh"
    if ($LASTEXITCODE -ne 0) { Die "gurt's Linux installer failed inside WSL (scroll up for why)" }
  }
}
# one argument for a Windows command line (wsl.exe splits it back up the usual way)
function Quote-Arg([string]$s) {
  if ($s -ne '' -and $s -notmatch '[\s"]') { return $s }
  $r = '"'; $bs = 0
  foreach ($c in $s.ToCharArray()) {
    if ($c -eq [char]92) { $bs++; continue }
    if ($c -eq '"') { $r += ([string][char]92 * (2 * $bs + 1)) + '"' } else { $r += ([string][char]92 * $bs) + $c }
    $bs = 0
  }
  return $r + ([string][char]92 * (2 * $bs)) + '"'
}
# Linux gurt in WSL. its bytes go straight through as they come (its questions show up as it asks them, UTF-8 stays
# UTF-8), from a terminal or from GURT's app alike; your keyboard goes to it
function Run-WSL([string[]]$a) {
  Ensure-WSL
  $e = @('env')
  foreach ($k in $PassEnv) { $v = [Environment]::GetEnvironmentVariable($k); if ($v) { $e += "$k=$v" } }
  if ($env:GURT_GUI) { $e += 'GURT_WIN_ASKPASS=1' }   # GURT's app has no terminal: sudo asks with a Windows dialog
  $psi = New-Object System.Diagnostics.ProcessStartInfo 'wsl.exe'
  $psi.Arguments = ((@(WSL-Args) + @('-e') + $e + @('/usr/local/bin/gurt') + $a) | ForEach-Object { Quote-Arg $_ }) -join ' '
  $psi.UseShellExecute = $false
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.EnvironmentVariables['WSL_UTF8'] = '1'
  $p = [Diagnostics.Process]::Start($psi)
  $o = $p.StandardOutput.BaseStream.CopyToAsync([Console]::OpenStandardOutput())
  $r = $p.StandardError.BaseStream.CopyToAsync([Console]::OpenStandardError())
  $p.WaitForExit(); [void]$o.Wait(); [void]$r.Wait()
  $Script:RC = $p.ExitCode
}
# Linux paths -> the same files from Windows (\\wsl$\Ubuntu\var\lib\gurt\local)
function Win-Path($p) { return "\\wsl$\$(WSL-Name)" + ($p -replace '/', '\') }

function Cmd-Paths {
  if (WSL-Ready) {
    $w = WSL-Args
    $lines = @(& wsl.exe @w -e /usr/local/bin/gurt __paths 2>$null)
    foreach ($l in $lines) {
      $k, $v = "$l" -split '=', 2
      if ($k -in 'repo', 'db', 'cache' -and $v -like '/*') { Write-Output "$k=$(Win-Path $v)" }
      elseif ($k -ne 'windows') { Write-Output "$l" }
    }
    Write-Output "wsldistro=$(WSL-Name)"
  } else {
    # no WSL yet: GURT's app still browses Main GURT (the Windows-side copy), and installing sets WSL up
    "version=$GURT_VERSION", "repo=$Repo", "db=$(Join-Path $GHome 'db')", "cache=$Cache", 'dirt=off', 'pm=none', 'wsl=yes', 'wsldistro=', 'cros=no', 'dev=no', 'nix=no', 'hook=off' | ForEach-Object { Write-Output $_ }
  }
  Write-Output 'windows=yes'
}
function Cmd-SelfUpdate {
  $new = ''
  try { $new = ((Invoke-RestMethod -UseBasicParsing -TimeoutSec 8 -Uri 'https://api.github.com/repos/clrealy/GURT/releases/latest').tag_name -replace '^v', '') } catch { $new = '' }
  if (-not $new) { Die "couldn't ask GitHub what the newest gurt is" }
  if ($new -ne $GURT_VERSION) {
    Say "updating gurt for Windows $GURT_VERSION -> $new"
    # the installer from that release: gurt.ps1, the app, the lists
    $env:GURT_RAW = "https://raw.githubusercontent.com/clrealy/GURT/v$new"
    $env:GURT_RELEASE = "https://github.com/clrealy/GURT/releases/download/v$new"
    $env:GURT_NO_WIZARD = '1'
    Invoke-Expression (Invoke-RestMethod -UseBasicParsing "$env:GURT_RAW/install.ps1") | Out-Host
  } else { Say "gurt for Windows $GURT_VERSION is the newest" }
  if (WSL-Ready) { Say 'and gurt inside WSL'; Run-WSL @('self-update') }
}
function Cmd-Gui([string[]]$a) {
  $app = Join-Path $Bin 'gurt-app.exe'
  if (-not (Test-Path $app)) { Die "GURT's app isn't installed ($app). run GURTSetupWizard.exe again" }
  Start-Process -FilePath $app -ArgumentList (@('--gurt', $PSCommandPath) + $a)
}
function Cmd-Help {
  @"
gurt $GURT_VERSION for Windows: your apps live in WSL (Linux inside Windows)

  every gurt command runs Linux gurt inside WSL, and its apps' windows open on Windows (WSLg).
  no WSL yet? the first gurt install offers to set it up.

  gurt install <app...>     Main GURT, then any source: apt/ aur/ flatpak/ gh/ pip/ ...
  gurt remove <app>         gurt search <term>       gurt list       gurt upgrade
  gurt gui                  GURT's app (a Windows program)
  gurt self-update          the newest gurt, on Windows and in WSL
  GURT_WSL_DISTRO=Debian    use that WSL distro instead of your default one

"@ | Write-Host
  if (WSL-Ready) { Run-WSL @('help') }
}

# -- main --
$rest = @()
foreach ($x in $args) {
  if ($x -eq '-y' -or $x -eq '--yes' -or $x -eq '--noconfirm') { $Script:Yes = $true }
  $rest += "$x" -replace '^wsl/', ''   # wsl/<app> from before: every app is in WSL now
}
$cmd = @($rest | Where-Object { $_ -notlike '-*' } | Select-Object -First 1)
$cmd = if ($cmd.Count) { $cmd[0] } else { 'help' }
$Script:RC = 0
switch -Regex ($cmd) {
  '^(version|-v|--version)$' { Write-Output "gurt $GURT_VERSION (Windows, apps in WSL)"; if (WSL-Ready) { Run-WSL @('version') } }
  '^(help|-h|--help)$'     { Cmd-Help }
  '^self-update$'          { Cmd-SelfUpdate }
  '^(gui|app)$'            { Cmd-Gui @($rest | Select-Object -Skip 1) }
  '^(setup|wizard)$'       { Cmd-Gui (@('--wizard') + @($rest | Select-Object -Skip 1)) }
  '^__paths$'              { Cmd-Paths }
  '^(sync|refresh)$'       { if (WSL-Ready) { Run-WSL $rest } else { Sync-Main } }
  '^wsl$'                  { Run-WSL @($rest | Select-Object -Skip 1) }   # `gurt wsl <anything>`, from before
  default                  { Run-WSL $rest }
}
exit $Script:RC
