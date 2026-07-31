[CmdletBinding()]
param(
    [string]$MetadataPath = (Join-Path $PSScriptRoot '..\workflow.metadata.json'),
    [string]$WorkflowConfig = (Join-Path $PSScriptRoot '..\workflow.config.json'),
    [string]$OutputRoot = (Join-Path $PSScriptRoot '..\.copilot-runs')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Read-JsonFile {
    param([Parameter(Mandatory)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing file: $Path"
    }

    return Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
}

function Read-MenuChoice {
    param([Parameter(Mandatory)][string]$Prompt)

    $value = Read-Host $Prompt
    if ($null -eq $value) {
        return ''
    }

    return $value.Trim()
}

function Show-WorkflowGraph {
    param([Parameter(Mandatory)]$Metadata)

    Write-Host ''
    Write-Host "Workflow: $($Metadata.name)"
    Write-Host $Metadata.description
    Write-Host ''

    $nodes = @($Metadata.graph.nodes | Sort-Object order)
    for ($i = 0; $i -lt $nodes.Count; $i++) {
        $node = $nodes[$i]
        Write-Host ("[{0}] {1} ({2})" -f $node.order, $node.label, $node.agent)
        Write-Host ("    input : {0}" -f (@($node.input) -join ', '))
        Write-Host ("    output: {0}" -f $node.output)

        if ($i -lt ($nodes.Count - 1)) {
            Write-Host '        |'
            Write-Host '        v'
        }
    }

    Write-Host ''
}

function Get-RunDirectories {
    param([Parameter(Mandatory)][string]$Root)

    if (-not (Test-Path -LiteralPath $Root -PathType Container)) {
        return @()
    }

    return @(Get-ChildItem -LiteralPath $Root -Directory | Sort-Object LastWriteTime -Descending)
}

function Select-Run {
    param([Parameter(Mandatory)][string]$Root)

    $runs = @(Get-RunDirectories -Root $Root)
    if ($runs.Count -eq 0) {
        Write-Host 'No workflow runs found.'
        return $null
    }

    Write-Host ''
    for ($i = 0; $i -lt $runs.Count; $i++) {
        $manifestPath = Join-Path $runs[$i].FullName 'manifest.json'
        $status = 'unknown'
        if (Test-Path -LiteralPath $manifestPath -PathType Leaf) {
            $manifest = Read-JsonFile -Path $manifestPath
            $status = $manifest.status
        }

        Write-Host ("{0}. {1} [{2}]" -f ($i + 1), $runs[$i].Name, $status)
    }

    $choice = Read-MenuChoice -Prompt 'Select run number, or press Enter to return'
    if (-not $choice) {
        return $null
    }
    if ($choice -notmatch '^\d+$' -or [int]$choice -lt 1 -or [int]$choice -gt $runs.Count) {
        Write-Host 'Invalid selection.'
        return $null
    }

    return $runs[[int]$choice - 1]
}

function Show-RunStatus {
    param([Parameter(Mandatory)][string]$Root)

    $run = Select-Run -Root $Root
    if (-not $run) {
        return
    }

    $manifestPath = Join-Path $run.FullName 'manifest.json'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
        Write-Host "Manifest not found: $manifestPath"
        return
    }

    $manifest = Read-JsonFile -Path $manifestPath
    Write-Host ''
    Write-Host "Run: $($manifest.runId)"
    Write-Host "Status: $($manifest.status)"
    Write-Host "Started: $($manifest.startedAt)"
    Write-Host "Updated: $($manifest.updatedAt)"
    Write-Host ''

    foreach ($step in @($manifest.steps)) {
        Write-Host ("- {0} [{1}] agent={2}" -f $step.name, $step.status, $step.agent)
        Write-Host ("  output: {0}" -f $step.outputFile)
    }
}

function Show-RunOutput {
    param([Parameter(Mandatory)][string]$Root)

    $run = Select-Run -Root $Root
    if (-not $run) {
        return
    }

    $manifestPath = Join-Path $run.FullName 'manifest.json'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
        Write-Host "Manifest not found: $manifestPath"
        return
    }

    $manifest = Read-JsonFile -Path $manifestPath
    $steps = @($manifest.steps)
    if ($steps.Count -eq 0) {
        Write-Host 'No step output found.'
        return
    }

    Write-Host ''
    for ($i = 0; $i -lt $steps.Count; $i++) {
        Write-Host ("{0}. {1} [{2}]" -f ($i + 1), $steps[$i].name, $steps[$i].status)
    }

    $choice = Read-MenuChoice -Prompt 'Select output number, or press Enter to return'
    if (-not $choice) {
        return
    }
    if ($choice -notmatch '^\d+$' -or [int]$choice -lt 1 -or [int]$choice -gt $steps.Count) {
        Write-Host 'Invalid selection.'
        return
    }

    $outputFile = $steps[[int]$choice - 1].outputFile
    if (-not (Test-Path -LiteralPath $outputFile -PathType Leaf)) {
        Write-Host "Output file not found: $outputFile"
        return
    }

    Write-Host ''
    Write-Host "----- $outputFile -----"
    Get-Content -LiteralPath $outputFile -Raw | Write-Host
    Write-Host '-----------------------'
}

function Start-WorkflowRun {
    param([Parameter(Mandatory)][string]$WorkflowConfig)

    $context = Read-MenuChoice -Prompt 'Enter workflow context'
    if (-not $context) {
        Write-Host 'Context is required.'
        return
    }

    $dryRunChoice = Read-MenuChoice -Prompt 'Dry run only? (Y/n)'
    $dryRun = $dryRunChoice -eq '' -or $dryRunChoice -match '^(y|yes)$'

    $arguments = @('-File', (Join-Path $PSScriptRoot 'run-agents.ps1'), '-WorkflowConfig', $WorkflowConfig, '-Context', $context)
    if ($dryRun) {
        $arguments += '-DryRun'
    }

    Write-Host ''
    Write-Host 'Starting workflow...'
    & pwsh -NoProfile @arguments
}

function Show-ExceptionDetails {
    param([Parameter(Mandatory)]$ErrorRecord)

    Write-Host ''
    Write-Host '!!! An error occurred !!!' -ForegroundColor Red
    Write-Host ("Message   : {0}" -f $ErrorRecord.Exception.Message) -ForegroundColor Red

    if ($ErrorRecord.InvocationInfo) {
        Write-Host ("Location  : {0}:{1}" -f $ErrorRecord.InvocationInfo.ScriptName, $ErrorRecord.InvocationInfo.ScriptLineNumber) -ForegroundColor Red
        Write-Host ("Line      : {0}" -f $ErrorRecord.InvocationInfo.Line.Trim()) -ForegroundColor Red
    }

    Write-Host 'Full details:' -ForegroundColor Red
    Write-Host ($ErrorRecord | Out-String) -ForegroundColor Red

    if ($ErrorRecord.Exception.StackTrace) {
        Write-Host 'Stack trace:' -ForegroundColor Red
        Write-Host $ErrorRecord.Exception.StackTrace -ForegroundColor Red
    }

    Write-Host ''
}

function Wait-ForExitKey {
    Write-Host ''
    Read-Host 'Press Enter to close this window' | Out-Null
}

try {
    $MetadataPath = (Resolve-Path -LiteralPath $MetadataPath).Path
    $WorkflowConfig = (Resolve-Path -LiteralPath $WorkflowConfig).Path
    $OutputRoot = [System.IO.Path]::GetFullPath($OutputRoot)
    $metadata = Read-JsonFile -Path $MetadataPath

    $exitRequested = $false
    while (-not $exitRequested) {
        Write-Host ''
        Write-Host '=== Copilot Multi-Agent Workflow Console ==='
        Write-Host '1. Start workflow run'
        Write-Host '2. Show workflow agent graph'
        Write-Host '3. Check execution status'
        Write-Host '4. View step output'
        Write-Host '5. Return / Exit'

        $choice = Read-MenuChoice -Prompt 'Choose an option'

        try {
            switch ($choice) {
                '1' { Start-WorkflowRun -WorkflowConfig $WorkflowConfig }
                '2' { Show-WorkflowGraph -Metadata $metadata }
                '3' { Show-RunStatus -Root $OutputRoot }
                '4' { Show-RunOutput -Root $OutputRoot }
                '5' { $exitRequested = $true }
                default { Write-Host 'Invalid option.' }
            }
        }
        catch {
            # Keep the console loop alive so a single failed action does not close the window.
            Show-ExceptionDetails -ErrorRecord $_
        }
    }
}
catch {
    # Catch startup failures (missing/invalid config files, etc.) without closing the window.
    Show-ExceptionDetails -ErrorRecord $_
    Wait-ForExitKey
    exit 1
}
