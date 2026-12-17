# Windows environment check for HPT.
# Safe to run more than once. Existing installs are left in place.
# Missing tools are installed with winget only. If an install needs
# administrator rights, this script says so and keeps going.

$ErrorActionPreference = "Continue"

function Refresh-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable("Path", "Machine")
    $user = [Environment]::GetEnvironmentVariable("Path", "User")
    if ($machine -and $user) {
        $env:Path = "$machine;$user"
    } elseif ($machine) {
        $env:Path = $machine
    } elseif ($user) {
        $env:Path = $user
    }
}

function Expand-ToolPath {
    param([string]$Path)
    $expanded = $Path
    $expanded = $expanded.Replace("%ProgramFiles%", $env:ProgramFiles)
    $expanded = $expanded.Replace("%LOCALAPPDATA%", $env:LOCALAPPDATA)
    return $expanded
}

function Get-FirstVersion {
    param([string]$Text)
    if ($Text -match "(\d+\.\d+\.\d+)") {
        return $Matches[1]
    }
    return $null
}

function Invoke-VersionCommand {
    param(
        [string]$File,
        [string[]]$VersionArgs
    )
    $output = & $File @VersionArgs 2>&1 | Out-String
    $line = ($output -split "`r?`n" | Where-Object { $_.Trim() -ne "" } | Select-Object -First 1)
    return @{
        Line    = $(if ($line) { $line.Trim() } else { "" })
        Version = (Get-FirstVersion $output)
    }
}

function Find-InstalledTool {
    param(
        [string]$Command,
        [string[]]$VersionArgs,
        [string[]]$KnownPaths
    )
    $cmd = Get-Command $Command -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) {
        $info = Invoke-VersionCommand -File $cmd.Source -VersionArgs $VersionArgs
        return @{
            Found   = $true
            OnPath  = $true
            File    = $cmd.Source
            Line    = $info.Line
            Version = $info.Version
        }
    }

    foreach ($candidate in $KnownPaths) {
        $full = Expand-ToolPath $candidate
        if (Test-Path -LiteralPath $full) {
            $info = Invoke-VersionCommand -File $full -VersionArgs $VersionArgs
            return @{
                Found   = $true
                OnPath  = $false
                File    = $full
                Line    = $info.Line
                Version = $info.Version
            }
        }
    }

    return @{ Found = $false; OnPath = $false; File = $null; Line = ""; Version = $null }
}

function Test-VersionAtLeast {
    param(
        [string]$Current,
        [string]$Minimum
    )
    if (-not $Current -or -not $Minimum) {
        return $false
    }
    return ([version]$Current -ge [version]$Minimum)
}

function Install-WithWinget {
    param(
        [string]$WingetId,
        [string]$Label
    )
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host "winget is not available, so $Label was not installed. Install App Installer, then run this script again."
        return $false
    }

    Write-Host "Installing $Label with winget ($WingetId)..."
    $output = & winget install --id $WingetId -e --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 | Out-String
    Write-Host $output.Trim()

    if ($LASTEXITCODE -eq 0 -or $output -match "already installed" -or $output -match "No available upgrade") {
        Refresh-SessionPath
        return $true
    }

    if ($output -match "administrator|elevation|0x800704C7|requires admin|Access is denied|requested operation requires elevation") {
        Write-Host "Installing $Label needs an administrator terminal. This script will not raise a prompt. Continuing."
        Write-Host "When you can approve the install, run: winget install --id $WingetId -e --accept-package-agreements --accept-source-agreements"
        return $false
    }

    Write-Host "winget did not install $Label (exit $LASTEXITCODE). Continuing with the remaining checks."
    Write-Host "You can retry later with: winget install --id $WingetId -e --accept-package-agreements --accept-source-agreements"
    return $false
}

function Show-PortableNode {
    $portableDir = Join-Path $env:LOCALAPPDATA "node-v26.15.0-win-x64"
    $portableNode = Join-Path $portableDir "node.exe"
    if (-not (Test-Path -LiteralPath $portableNode)) {
        Write-Host "No optional portable Node.js folder was found at $portableDir."
        return
    }

    $info = Invoke-VersionCommand -File $portableNode -VersionArgs @("-v")
    Write-Host "Optional portable Node.js is present at $portableDir ($($info.Line))."
    Write-Host "That folder is a fallback only. The expected check is a normal Node.js LTS install where 'node -v' works."
    Write-Host "To use the portable copy in this window only:"
    Write-Host "  `$env:Path = `"$portableDir;`" + `$env:Path"
}

$script:Results = @()

function Add-Result {
    param(
        [string]$Name,
        [string]$Status,
        [string]$Detail
    )
    $script:Results += [pscustomobject]@{
        Tool   = $Name
        Status = $Status
        Detail = $Detail
    }
}

Write-Host "HPT environment setup"
Write-Host "Checking installed tools. Nothing already installed will be removed or replaced."
Write-Host ""

Refresh-SessionPath

# Git, then GitHub CLI, then Node.js LTS (npm comes with Node).
$tools = @(
    @{
        Name         = "Git"
        Command      = "git"
        VersionArgs  = @("--version")
        Minimum      = "2.56.1"
        WingetId     = "Git.Git"
        KnownPaths   = @("%ProgramFiles%\Git\cmd\git.exe")
    },
    @{
        Name         = "GitHub CLI"
        Command      = "gh"
        VersionArgs  = @("--version")
        Minimum      = "2.108.0"
        WingetId     = "GitHub.cli"
        KnownPaths   = @("%ProgramFiles%\GitHub CLI\gh.exe")
    },
    @{
        Name         = "Node.js"
        Command      = "node"
        VersionArgs  = @("-v")
        Minimum      = "20.19.0"
        WingetId     = "OpenJS.NodeJS.LTS"
        KnownPaths   = @("%ProgramFiles%\nodejs\node.exe")
    },
    @{
        Name         = "npm"
        Command      = "npm"
        VersionArgs  = @("-v")
        Minimum      = $null
        WingetId     = $null
        KnownPaths   = @("%ProgramFiles%\nodejs\npm.cmd")
        BundledWith  = "Node.js"
    }
)

foreach ($tool in $tools) {
    Write-Host "---- $($tool.Name) ----"
    $found = Find-InstalledTool -Command $tool.Command -VersionArgs $tool.VersionArgs -KnownPaths $tool.KnownPaths

    if ($found.Found) {
        $detail = $found.Line
        if ($found.Version -and $tool.Minimum) {
            if (Test-VersionAtLeast -Current $found.Version -Minimum $tool.Minimum) {
                $status = "ok"
            } else {
                $status = "old"
                $detail = "$($found.Line) (installed $($found.Version) is below $($tool.Minimum); left unchanged)"
            }
        } else {
            $status = "ok"
        }

        if (-not $found.OnPath) {
            $status = "off-path"
            $detail = "$($found.Line) at $($found.File). Open a new terminal so PATH includes it. Not reinstalling."
        }

        Write-Host "$($tool.Command): $detail"
        Add-Result -Name $tool.Name -Status $status -Detail $detail
        Write-Host ""
        continue
    }

    Write-Host "$($tool.Command) was not found on PATH or in a known install location."

    if ($tool.BundledWith) {
        Write-Host "$($tool.Name) is included with $($tool.BundledWith). It is not installed separately."
        if ($tool.Command -eq "npm") {
            Show-PortableNode
        }
        Add-Result -Name $tool.Name -Status "missing" -Detail "Install $($tool.BundledWith), then open a new terminal and run npm -v."
        Write-Host ""
        continue
    }

    $installed = Install-WithWinget -WingetId $tool.WingetId -Label $tool.Name
    $found = Find-InstalledTool -Command $tool.Command -VersionArgs $tool.VersionArgs -KnownPaths $tool.KnownPaths
    if ($found.Found) {
        $where = $(if ($found.OnPath) { "on PATH" } else { "installed, not on PATH yet" })
        Write-Host "$($tool.Name) is available after the install check ($where): $($found.Line)"
        Add-Result -Name $tool.Name -Status $(if ($found.OnPath) { "ok" } else { "off-path" }) -Detail $found.Line
    } else {
        Add-Result -Name $tool.Name -Status "missing" -Detail "Still missing after the winget attempt."
        if ($tool.Command -eq "node") {
            Show-PortableNode
        }
    }
    Write-Host ""
}

Write-Host "---- GitHub CLI auth ----"
$gh = Get-Command gh -ErrorAction SilentlyContinue
if ($gh) {
    $auth = & gh auth status 2>&1 | ForEach-Object { "$_" }
    $authCode = $LASTEXITCODE
    foreach ($line in $auth) {
        if ($line -match "Token|token") { continue }
        Write-Host $line
    }
    if ($authCode -ne 0) {
        Write-Host "GitHub CLI is installed and not logged in. Run: gh auth login"
        Write-Host "Do not paste a token into this repository or into setup.ps1."
    }
} else {
    Write-Host "Skipping auth check because gh is not on PATH."
}

Write-Host ""
Write-Host "Summary"
$script:Results | Format-Table -AutoSize | Out-String | Write-Host
Write-Host "Done. Re-run this script any time. It will skip tools that are already installed."
