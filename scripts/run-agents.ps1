[CmdletBinding()]
param(
    [string]$AgentsConfig = (Join-Path $PSScriptRoot '..\agents.config.json'),
    [string]$WorkflowConfig = (Join-Path $PSScriptRoot '..\workflow.config.json'),
    [string]$WorkflowMetadata = (Join-Path $PSScriptRoot '..\workflow.metadata.json'),
    [string]$Context = '',
    [string]$RunId = (Get-Date -Format 'yyyyMMdd-HHmmss'),
    [string]$CopilotCommand = 'copilot',
    [string[]]$AllowTool = @(),
    [string[]]$AddDir = @(),
    [switch]$AllowAll,
    [switch]$DryRun,
    [switch]$Quiet,
    [switch]$NoPause
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Show-ExceptionDetails {
    param([Parameter(Mandatory)]$ErrorRecord)

    Write-Host ''
    Write-Host '!!! run-agents.ps1 failed !!!' -ForegroundColor Red
    Write-Host ("Message   : {0}" -f $ErrorRecord.Exception.Message) -ForegroundColor Red

    if ($ErrorRecord.InvocationInfo) {
        Write-Host ("Location  : {0}:{1}" -f $ErrorRecord.InvocationInfo.ScriptName, $ErrorRecord.InvocationInfo.ScriptLineNumber) -ForegroundColor Red
        Write-Host ("Line      : {0}" -f $ErrorRecord.InvocationInfo.Line.Trim()) -ForegroundColor Red
    }

    Write-Host 'Full details:' -ForegroundColor Red
    Write-Host ($ErrorRecord | Out-String) -ForegroundColor Red
    Write-Host ''
}

function Resolve-RepoPath {
    param([Parameter(Mandatory)][string]$Path)

    if ([System.IO.Path]::IsPathRooted($Path)) {
        return $Path
    }

    return (Join-Path $script:RepoRoot $Path)
}

function Read-JsonFile {
    param([Parameter(Mandatory)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Required configuration file not found: $Path"
    }

    return (Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json)
}

function Assert-AgentName {
    param([Parameter(Mandatory)][string]$Name)

    if ($Name -notmatch '^[a-z0-9]+(-[a-z0-9]+)*$') {
        throw "Agent name '$Name' must use lowercase hyphenated format."
    }
}

function Get-PropertyValue {
    param(
        [Parameter(Mandatory)]$Object,
        [Parameter(Mandatory)][string]$Name,
        $Default = $null
    )

    if ($Object.PSObject.Properties.Name -contains $Name) {
        return $Object.$Name
    }

    return $Default
}

function Expand-PromptTemplate {
    param(
        [Parameter(Mandatory)][string]$Template,
        [Parameter(Mandatory)][AllowEmptyString()][string]$Context,
        [Parameter(Mandatory)][AllowEmptyString()][string]$PreviousOutput,
        [Parameter(Mandatory)][string]$StepName,
        [Parameter(Mandatory)][string]$Agent,
        [AllowEmptyString()][string]$KnowledgeRepoUrl = '',
        [AllowEmptyString()][string]$KnowledgeRepoClonePath = '',
        [AllowEmptyString()][string]$KnowledgeRepoBranchPrefix = ''
    )

    return $Template.
        Replace('{{context}}', $Context).
        Replace('{{previousOutput}}', $PreviousOutput).
        Replace('{{stepName}}', $StepName).
        Replace('{{agent}}', $Agent).
        Replace('{{knowledgeRepoUrl}}', $KnowledgeRepoUrl).
        Replace('{{knowledgeRepoClonePath}}', $KnowledgeRepoClonePath).
        Replace('{{knowledgeRepoBranchPrefix}}', $KnowledgeRepoBranchPrefix)
}

function ConvertTo-CommandLine {
    param([Parameter(Mandatory)][string[]]$Arguments)

    return ($Arguments | ForEach-Object {
        if ($_ -match '[\s"`]') {
            '"' + ($_ -replace '"', '\"') + '"'
        }
        else {
            $_
        }
    }) -join ' '
}

function Save-Manifest {
    param(
        [Parameter(Mandatory)]$Manifest,
        [Parameter(Mandatory)][string]$Path
    )

    $Manifest.updatedAt = (Get-Date).ToString('o')
    $Manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $Path -Encoding utf8
}

try {
    $script:RepoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
    $AgentsConfig = (Resolve-Path -LiteralPath $AgentsConfig).Path
    $WorkflowConfig = (Resolve-Path -LiteralPath $WorkflowConfig).Path
    $WorkflowMetadata = (Resolve-Path -LiteralPath $WorkflowMetadata).Path

$agentsDocument = Read-JsonFile -Path $AgentsConfig
$workflowDocument = Read-JsonFile -Path $WorkflowConfig
$metadataDocument = Read-JsonFile -Path $WorkflowMetadata

if (-not (Get-PropertyValue -Object $agentsDocument -Name 'agents')) {
    throw "agents.config.json must contain an 'agents' array."
}

if (-not (Get-PropertyValue -Object $workflowDocument -Name 'workflow')) {
    throw "workflow.config.json must contain a 'workflow' array."
}

$agentMap = @{}
foreach ($agent in $agentsDocument.agents) {
    Assert-AgentName -Name $agent.name

    if ($agentMap.ContainsKey($agent.name)) {
        throw "Duplicate agent name '$($agent.name)' in agents.config.json."
    }

    $agentPath = Resolve-RepoPath -Path $agent.file
    if (-not (Test-Path -LiteralPath $agentPath -PathType Leaf)) {
        throw "Agent '$($agent.name)' references a missing file: $agentPath"
    }

    $agentMap[$agent.name] = $agent
}

$stepNames = @{}
foreach ($step in $workflowDocument.workflow) {
    if ($stepNames.ContainsKey($step.name)) {
        throw "Duplicate workflow step name '$($step.name)' in workflow.config.json."
    }

    $stepNames[$step.name] = $true
    Assert-AgentName -Name $step.agent

    if (-not $agentMap.ContainsKey($step.agent)) {
        throw "Workflow step '$($step.name)' references unknown agent '$($step.agent)'."
    }
}

$settings = Get-PropertyValue -Object $workflowDocument -Name 'settings' -Default ([pscustomobject]@{})
$outputRoot = Get-PropertyValue -Object $settings -Name 'outputRoot' -Default '.copilot-runs'
$silent = [bool](Get-PropertyValue -Object $settings -Name 'silent' -Default $true)
$noAskUser = [bool](Get-PropertyValue -Object $settings -Name 'noAskUser' -Default $true)
$defaultAllowedTools = @(Get-PropertyValue -Object $settings -Name 'defaultAllowedTools' -Default @())
$knowledgeRepo = Get-PropertyValue -Object $settings -Name 'knowledgeRepo' -Default ([pscustomobject]@{})
$knowledgeRepoUrl = Get-PropertyValue -Object $knowledgeRepo -Name 'url' -Default ''
$knowledgeRepoClonePath = Get-PropertyValue -Object $knowledgeRepo -Name 'clonePath' -Default ''
$knowledgeRepoBranchPrefix = Get-PropertyValue -Object $knowledgeRepo -Name 'branchPrefix' -Default ''

$runDirectory = Resolve-RepoPath -Path (Join-Path $outputRoot $RunId)
New-Item -ItemType Directory -Path $runDirectory -Force | Out-Null

$previousOutput = ''
$manifestPath = Join-Path $runDirectory 'manifest.json'
$manifest = [ordered]@{
    runId = $RunId
    workflow = $metadataDocument.name
    dryRun = [bool]$DryRun
    status = 'running'
    startedAt = (Get-Date).ToString('o')
    updatedAt = (Get-Date).ToString('o')
    completedAt = $null
    steps = @()
}
Save-Manifest -Manifest $manifest -Path $manifestPath

foreach ($step in $workflowDocument.workflow) {
    $prompt = Expand-PromptTemplate `
        -Template $step.prompt `
        -Context $Context `
        -PreviousOutput $previousOutput `
        -StepName $step.name `
        -Agent $step.agent `
        -KnowledgeRepoUrl $knowledgeRepoUrl `
        -KnowledgeRepoClonePath $knowledgeRepoClonePath `
        -KnowledgeRepoBranchPrefix $knowledgeRepoBranchPrefix

    $stepAllowedTools = @(Get-PropertyValue -Object $step -Name 'allowedTools' -Default @())
    $effectiveAllowedTools = @($defaultAllowedTools + $stepAllowedTools + $AllowTool | Where-Object { $_ } | Select-Object -Unique)

    $outputFile = Join-Path $runDirectory $step.output
    $promptFile = Join-Path $runDirectory ($step.output -replace '\.md$', '.prompt.md')
    Set-Content -LiteralPath $promptFile -Value $prompt -Encoding utf8

    $stepManifest = [ordered]@{
        name = $step.name
        agent = $step.agent
        status = 'running'
        startedAt = (Get-Date).ToString('o')
        completedAt = $null
        promptFile = $promptFile
        outputFile = $outputFile
        exitCode = $null
    }
    $manifest.steps += $stepManifest
    Save-Manifest -Manifest $manifest -Path $manifestPath

    $arguments = @('-p', $prompt, '--agent', $step.agent)
    if ($silent) {
        $arguments += '-s'
    }
    if ($noAskUser) {
        $arguments += '--no-ask-user'
    }
    foreach ($tool in $effectiveAllowedTools) {
        $arguments += "--allow-tool=$tool"
    }
    foreach ($directory in $AddDir) {
        $arguments += "--add-dir=$directory"
    }

    $commandLine = "$CopilotCommand " + (ConvertTo-CommandLine -Arguments $arguments)
    if ($AllowAll) {
        $commandLine = '$env:COPILOT_ALLOW_ALL = ''true''; ' + $commandLine
    }
    if (-not $Quiet) {
        Write-Host "[$($step.name)] $commandLine"
    }

    if ($DryRun) {
        $stepOutput = "# Dry run: $($step.name)`n`nCommand:`n`n``````text`n$commandLine`n``````"
        Set-Content -LiteralPath $outputFile -Value $stepOutput -Encoding utf8
        $stepManifest.exitCode = 0
    }
    else {
        $previousAllowAll = $env:COPILOT_ALLOW_ALL
        try {
            if ($AllowAll) {
                $env:COPILOT_ALLOW_ALL = 'true'
            }

            $stepOutput = & $CopilotCommand @arguments 2>&1 | Out-String
            $exitCode = $LASTEXITCODE
        }
        finally {
            $env:COPILOT_ALLOW_ALL = $previousAllowAll
        }

        Set-Content -LiteralPath $outputFile -Value $stepOutput -Encoding utf8
        $stepManifest.exitCode = $exitCode

        if ($exitCode -ne 0) {
            $stepManifest.status = 'failed'
            $stepManifest.completedAt = (Get-Date).ToString('o')
            $manifest.status = 'failed'
            $manifest.completedAt = (Get-Date).ToString('o')
            Save-Manifest -Manifest $manifest -Path $manifestPath
            throw "Copilot CLI failed for step '$($step.name)' with exit code $exitCode. Output: $outputFile"
        }
    }

    $previousOutput = ($previousOutput + "`n`n## $($step.name)`n`n" + (Get-Content -LiteralPath $outputFile -Raw)).Trim()
    $stepManifest.status = 'completed'
    $stepManifest.completedAt = (Get-Date).ToString('o')
    Save-Manifest -Manifest $manifest -Path $manifestPath
}

$manifest.status = 'completed'
$manifest.completedAt = (Get-Date).ToString('o')
Save-Manifest -Manifest $manifest -Path $manifestPath

if (-not $Quiet) {
    Write-Host "Workflow completed. Outputs written to $runDirectory"
}
}
catch {
    Show-ExceptionDetails -ErrorRecord $_

    if (-not $Quiet -and -not $NoPause) {
        Write-Host ''
        Read-Host 'Press Enter to close this window' | Out-Null
    }

    exit 1
}
