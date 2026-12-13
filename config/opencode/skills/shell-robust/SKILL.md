---
name: shell-robust
description: "Use for Shell/Bash/PowerShell script review, creation, or debugging. Trigger on 'shell', 'bash', 'PowerShell', 'PS', 'script', 'bash script', 'powershell script'."
---

# Shell/PowerShell Robust Scripts

Production-quality shell scripts with proper error handling.

## PowerShell Best Practices

```powershell
#Requires -Version 7.0
#Requires -Modules Az.Accounts

<#
.SYNOPSIS
    Short description.
.DESCRIPTION
    Long description.
.PARAMETER Name
    Parameter description.
.EXAMPLE
    .\script.ps1 -Name "value"
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Name,
    
    [ValidateSet('Dev', 'Staging', 'Prod')]
    [string]$Environment = 'Dev',
    
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

try {
    # Main logic here
    Write-Information "Processing $Name in $Environment"
    
    if ($PSCmdlet.ShouldProcess($Name, "Process")) {
        # Actual work
        $result = Invoke-RestMethod -Uri $url -Method Post -Body $body
        Write-Output $result
    }
}
catch {
    Write-Error "Failed: $_"
    exit 1
}
finally {
    # Cleanup if needed
    Write-Verbose "Cleanup complete"
}
```

## Bash Best Practices

```bash
#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

# Constants
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly LOG_FILE="/tmp/${0##*/}.log"

# Functions
log() {
    local level="$1"; shift
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$level] $*" | tee -a "$LOG_FILE"
}

error() { log "ERROR" "$@" >&2; }
info()  { log "INFO" "$@"; }

# Cleanup
cleanup() {
    local exit_code=$?
    # Remove temp files
    rm -f "$TEMP_FILE" 2>/dev/null
    exit "$exit_code"
}
trap cleanup EXIT

# Parameter validation
usage() {
    cat <<EOF
Usage: ${0##*/} [OPTIONS] <argument>

Options:
    -h, --help      Show help
    -v, --verbose   Verbose output
    -e, --env ENV   Environment (dev|staging|prod)
EOF
    exit 1
}

VERBOSE=false
ENV="dev"

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help) usage ;;
        -v|--verbose) VERBOSE=true; shift ;;
        -e|--env) ENV="$2"; shift 2 ;;
        -*) error "Unknown option: $1"; usage ;;
        *) ARG="$1"; shift ;;
    esac
done

[[ -z "${ARG:-}" ]] && { error "Missing argument"; usage; }

# Main logic
info "Starting with env=$ENV arg=$ARG"

# Use functions for modularity
process_data() {
    local input="$1"
    # Validate input
    [[ -z "$input" ]] && { error "Empty input"; return 1; }
    
    # Process
    echo "$input" | jq '.data'
}

# Error handling
command_that_might_fail || {
    error "Command failed with exit $?"
    exit 1
}
```

## Error Handling Patterns

### PowerShell
```powershell
# Use try/catch for terminating errors
try {
    $result = Invoke-RestMethod -Uri $url
}
catch [System.Net.HttpRequestException] {
    Write-Warning "HTTP error: $($_.Exception.StatusCode)"
    throw
}
catch {
    Write-Error "Unexpected: $_"
    throw
}

# Use -ErrorAction for non-terminating
$result = Get-Item -Path $path -ErrorAction SilentlyContinue
if (-not $result) {
    Write-Warning "File not found: $path"
}
```

### Bash
```bash
# Check exit codes
if ! command -v docker &>/dev/null; then
    error "Docker not installed"
    exit 1
fi

# Retry with backoff
retry() {
    local max_attempts="$1"; shift
    local attempt=1
    
    while (( attempt <= max_attempts )); do
        if "$@"; then
            return 0
        fi
        warn "Attempt $attempt failed, retrying in ${attempt}s..."
        sleep "$attempt"
        (( attempt++ ))
    done
    
    error "All $max_attempts attempts failed"
    return 1
}

retry 3 curl -f "$url"
```

## Cross-Platform (PowerShell 7+)

```powershell
# Use $IsWindows, $IsLinux, $IsMacOS
if ($IsWindows) {
    $configPath = "$env:APPDATA\myapp"
}
elseif ($IsLinux) {
    $configPath = "$env:HOME/.config/myapp"
}
elseif ($IsMacOS) {
    $configPath = "$env:HOME/Library/Application Support/myapp"
}

# Use Join-Path (not string concat)
$configFile = Join-Path $configPath "config.json"

# Use Get-Command for portability
if (Get-Command "rg" -ErrorAction SilentlyContinue) {
    $pattern = rg -e "pattern" .
}
else {
    $pattern = Select-String -Path *.txt -Pattern "pattern"
}
```

## Anti-Patterns

```powershell
# Bad: ignoring errors
Get-Content $path 2>$null  # silently fails

# Good: explicit handling
if (-not (Test-Path $path)) {
    Write-Warning "File not found: $path"
    return
}

# Bad: no parameter validation
param([string]$Path)  # accepts anything

# Good: validate input
param(
    [Parameter(Mandatory)]
    [ValidateScript({ Test-Path $_ -PathType Leaf })]
    [string]$Path
)
```

```bash
# Bad: unquoted variables
cp $file $dest  # breaks on spaces

# Good: always quote
cp "$file" "$dest"

# Bad: cd without error check
cd /some/path  # continues even if fails

# Good: check and handle
cd /some/path || { error "Cannot cd"; exit 1; }
```
