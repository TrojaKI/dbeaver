<#
===============================================================================
 DBeaver Terminal Server Startup Script (with JSON Master Copy)
-------------------------------------------------------------------------------
 Author:    IT Administration
 Purpose:   Start DBeaver with shared read-only installation,
            copy master JSON connections to user workspace on first login,
            and perform health checks.
===============================================================================
#>

# --- Configuration variables ---
$DBeaverExe       = "D:\apps\DBeaver\dbeaver.exe"
#$ConfigPath       = "C:\ProgramData\DBeaverConfig"
$ConfigPath       = "$env:LOCALAPPDATA\DBeaverConfig"
$DataPathGlobal   = "D:\apps\DBeaverData"
$WorkspaceMaster  = "$DataPathGlobal\workspace6_master"
#$LogFile          = "$env:ProgramData\DBeaverConfig\Startup.log"
$LogFile          = "$env:TMP\Startup.log"

$DriverPath       = "$DataPathGlobal\drivers"
$UserWorkspace    = "$env:APPDATA\DBeaverData\workspace6"
$UserDataSources  = "$UserWorkspace\General\.dbeaver"
$UserMetadata     = "$UserWorkspace\.metadata"
$UserDriverDir    = "$env:APPDATA\DBeaverData\drivers"

# --- Ensure log directory exists ---
if (!(Test-Path -Path (Split-Path $LogFile))) {
    New-Item -Path (Split-Path $LogFile) -ItemType Directory -Force | Out-Null
}

# --- Logging function ---
function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    $entry = "[$timestamp] [$Level] $Message"
    Write-Output $entry
    Add-Content -Path $LogFile -Value $entry
}

Write-Log "===== Starting DBeaver Startup Script ====="

# --- Verify installation path ---
if (!(Test-Path $DBeaverExe)) {
    Write-Log "DBeaver executable not found at: $DBeaverExe" "ERROR"
    exit 1
}

# --- Ensure configuration directory exists ---
if (!(Test-Path $ConfigPath)) {
    Write-Log "Creating DBeaver runtime configuration directory..."
    try {
        New-Item -Path $ConfigPath -ItemType Directory -Force | Out-Null
    } catch {
        Write-Log "Failed to create configuration directory: $($_.Exception.Message)" "ERROR"
        exit 1
    }
}

# --- Ensure user workspace exists ---
if (!(Test-Path $UserWorkspace)) {
    Write-Log "User workspace not found. Creating: $UserWorkspace"
    try {
        New-Item -Path $UserWorkspace -ItemType Directory -Force | Out-Null
    } catch {
        Write-Log "Failed to create user workspace: $($_.Exception.Message)" "ERROR"
        exit 1
    }
}

# --- Copy master JSON connections on first login ---
if (!(Test-Path $UserDataSources) -or ((Get-ChildItem $UserDataSources -Filter *.json -ErrorAction SilentlyContinue).Count -eq 0)) {
    Write-Log "Copying master JSON connections to user workspace..."
    try {
        $MasterDataSources = "$WorkspaceMaster\General\.dbeaver"
        if (Test-Path $MasterDataSources) {
            New-Item -Path $UserDataSources -ItemType Directory -Force | Out-Null
            Copy-Item -Path "$MasterDataSources\*" -Destination $UserDataSources -Recurse -Force
            Write-Log "Master JSON connections copied successfully."
        } else {
            Write-Log "Master data-sources directory not found: $MasterDataSources" "WARN"
        }
    } catch {
        Write-Log "Failed to copy master JSON connections: $($_.Exception.Message)" "WARN"
    }
} else {
    Write-Log "User workspace already contains JSON connections. Skipping copy."
}



#if (!(Test-Path $UserDriverDir)) {
#    Write-Log "Creating user JDBC driver directory: $UserDriverDir"
#    New-Item -Path $UserDriverDir -ItemType Directory -Force | Out-Null
#}
#try {
#	Copy-Item -Path "$DriverPath\*" -Destination $UserDriverDir -Recurse -Force
#    Write-Log "JDBC driver copied to user workspace."
#} catch {
#    Write-Log "Failed to copy JDBC driver: $($_.Exception.Message)" "WARN"
#}

# --- Copy .metadata from global workspace ---
if (!(Test-Path $UserMetadata)) {
    Write-Log "Copying .metadata from global workspace..."
    $GlobalMetadata = "$WorkspaceMaster\.metadata"
    try {
        Copy-Item -Path $GlobalMetadata -Destination $UserMetadata -Recurse -Force
        Write-Log ".metadata copied successfully."
    } catch {
        Write-Log "Failed to copy .metadata: $($_.Exception.Message)" "WARN"
    }
} else {
    Write-Log "User .metadata already exists. Skipping copy."
}



# ---------------------------------------------------------------------------
# HEALTH CHECKS
# ---------------------------------------------------------------------------

$warnings = 0
$errors = 0

# 1. Global workspace directory
if (!(Test-Path $DataPathGlobal)) {
    Write-Log "Global workspace directory missing: $DataPathGlobal" "ERROR"
    $errors++
} else {
    Write-Log "Global workspace directory found: $DataPathGlobal"
}

# 2. JDBC driver
if (!(Test-Path $DriverPath)) {
    Write-Log "SAP ASE JDBC driver not found: $DriverPath" "WARN"
    $warnings++
} else {
    Write-Log "SAP ASE JDBC driver found: $DriverPath"
}

# 3. User JSON connections
if (!(Test-Path $UserDataSources)) {
    Write-Log "User data-sources directory missing: $UserDataSources" "WARN"
    $warnings++
} elseif ((Get-ChildItem $UserDataSources -Filter *.json -ErrorAction SilentlyContinue).Count -eq 0) {
    Write-Log "No JSON connection files found in: $UserDataSources" "WARN"
    $warnings++
} else {
    $count = (Get-ChildItem $UserDataSources -Filter *.json | Measure-Object).Count
    Write-Log "Found $count JSON connection file(s) in user workspace."
}

# ---------------------------------------------------------------------------
# START DBEAVER
# ---------------------------------------------------------------------------

if ($errors -gt 0) {
    Write-Log "Startup aborted due to $errors critical error(s)." "ERROR"
    exit 2
}

Write-Log "Launching DBeaver with configuration:"
Write-Log "  -configuration $ConfigPath"
Write-Log "  -data $UserWorkspace"

#Start-Process -FilePath $DBeaverExe -ArgumentList "-configuration `"$ConfigPath`" -data `"$UserWorkspace`"" -WindowStyle Normal
Start-Process -FilePath $DBeaverExe -ArgumentList "-configuration `"$ConfigPath`" -data `"$UserWorkspace`""


if ($warnings -gt 0) {
    Write-Log "DBeaver started with $warnings warning(s)." "WARN"
} else {
    Write-Log "DBeaver started successfully without warnings."
}

Write-Log "===== Script finished =====`r`n"
exit 0

