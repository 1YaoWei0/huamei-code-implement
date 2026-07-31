[CmdletBinding()]
param(
    [string]$AgentsConfig = (Join-Path $PSScriptRoot '..\agents.config.json'),
    [string]$WorkflowConfig = (Join-Path $PSScriptRoot '..\workflow.config.json'),
    [string]$WorkflowMetadata = (Join-Path $PSScriptRoot '..\workflow.metadata.json')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Read-JsonFile {
    param([Parameter(Mandatory)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing file: $Path"
    }

    return (Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json)
}

function Assert-AgentName {
    param([Parameter(Mandatory)][string]$Name)

    if ($Name -notmatch '^[a-z0-9]+(-[a-z0-9]+)*$') {
        throw "Invalid agent name '$Name'. Use lowercase hyphenated format."
    }
}

function Assert-FrontMatterName {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$ExpectedName
    )

    $content = Get-Content -LiteralPath $Path -Raw
    if ($content -notmatch "(?m)^name:\s*$([regex]::Escape($ExpectedName))\s*$") {
        throw "Agent file '$Path' does not declare expected front matter name '$ExpectedName'."
    }
}

function Get-JsonProperty {
    param(
        [Parameter(Mandatory)]$Object,
        [Parameter(Mandatory)][string]$Name
    )

    return $Object.PSObject.Properties[$Name].Value
}

$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$agentsDocument = Read-JsonFile -Path $AgentsConfig
$workflowDocument = Read-JsonFile -Path $WorkflowConfig
$metadataDocument = Read-JsonFile -Path $WorkflowMetadata

if (-not $agentsDocument.agents -or $agentsDocument.agents.Count -eq 0) {
    throw "agents.config.json must define at least one agent."
}

if (-not $workflowDocument.workflow -or $workflowDocument.workflow.Count -eq 0) {
    throw "workflow.config.json must define at least one workflow step."
}

$agentNames = @{}
foreach ($agent in $agentsDocument.agents) {
    $agentName = Get-JsonProperty -Object $agent -Name 'name'
    $agentFile = Get-JsonProperty -Object $agent -Name 'file'
    Assert-AgentName -Name $agentName

    if ($agentNames.ContainsKey($agentName)) {
        throw "Duplicate agent name '$agentName'."
    }

    $agentNames[$agentName] = $true
    $agentPath = Join-Path $repoRoot $agentFile
    if (-not (Test-Path -LiteralPath $agentPath -PathType Leaf)) {
        throw "Agent file not found for '$agentName': $agentPath"
    }

    Assert-FrontMatterName -Path $agentPath -ExpectedName $agentName
}

$stepNames = @{}
$workflowStepMap = @{}
foreach ($step in $workflowDocument.workflow) {
    $stepName = Get-JsonProperty -Object $step -Name 'name'
    $stepAgent = Get-JsonProperty -Object $step -Name 'agent'
    $stepPrompt = Get-JsonProperty -Object $step -Name 'prompt'
    $stepOutput = Get-JsonProperty -Object $step -Name 'output'

    if (-not $stepName) {
        throw "Every workflow step must include a name."
    }
    if ($stepNames.ContainsKey($stepName)) {
        throw "Duplicate workflow step name '$stepName'."
    }
    $stepNames[$stepName] = $true
    $workflowStepMap[$stepName] = $step

    Assert-AgentName -Name $stepAgent
    if (-not $agentNames.ContainsKey($stepAgent)) {
        throw "Workflow step '$stepName' references unknown agent '$stepAgent'."
    }
    if (-not $stepPrompt -or $stepPrompt -notmatch '\{\{context\}\}') {
        throw "Workflow step '$stepName' prompt must include the {{context}} placeholder."
    }
    if (-not $stepOutput -or $stepOutput -notmatch '\.md$') {
        throw "Workflow step '$stepName' output must be a markdown file."
    }

    $stepAllowedTools = @()
    if ($step.PSObject.Properties.Name -contains 'allowedTools') {
        $stepAllowedTools = @(Get-JsonProperty -Object $step -Name 'allowedTools')
    }
    $elevatedTools = @($stepAllowedTools | Where-Object { $_ -in @('shell', 'write') })
    if ($stepName -eq '06-documentation') {
        if ($elevatedTools.Count -eq 0) {
            throw "Workflow step '06-documentation' must declare 'shell' and/or 'write' in allowedTools to push knowledge base changes."
        }
    }
    else {
        if ($elevatedTools.Count -gt 0) {
            throw "Workflow step '$stepName' must not declare elevated tools ($($elevatedTools -join ', ')); only '06-documentation' is allowed shell/write access."
        }
    }
}

if (-not $metadataDocument.graph -or -not $metadataDocument.graph.nodes -or -not $metadataDocument.graph.edges) {
    throw "workflow.metadata.json must define graph.nodes and graph.edges."
}

$metadataNodeIds = @{}
foreach ($node in $metadataDocument.graph.nodes) {
    $nodeId = Get-JsonProperty -Object $node -Name 'id'
    $nodeAgent = Get-JsonProperty -Object $node -Name 'agent'
    $nodeOutput = Get-JsonProperty -Object $node -Name 'output'

    if (-not $stepNames.ContainsKey($nodeId)) {
        throw "Metadata node '$nodeId' does not match a workflow step."
    }

    $matchingStep = $workflowStepMap[$nodeId]
    if ($nodeAgent -ne (Get-JsonProperty -Object $matchingStep -Name 'agent')) {
        throw "Metadata node '$nodeId' agent does not match workflow.config.json."
    }
    if (-not $nodeOutput) {
        throw "Metadata node '$nodeId' must define output."
    }

    $metadataNodeIds[$nodeId] = $true
}

foreach ($edge in $metadataDocument.graph.edges) {
    $edgeFrom = Get-JsonProperty -Object $edge -Name 'from'
    $edgeTo = Get-JsonProperty -Object $edge -Name 'to'

    if (-not $metadataNodeIds.ContainsKey($edgeFrom)) {
        throw "Metadata edge references unknown from node '$edgeFrom'."
    }
    if (-not $metadataNodeIds.ContainsKey($edgeTo)) {
        throw "Metadata edge references unknown to node '$edgeTo'."
    }
}

$validationRun = Join-Path $repoRoot '.copilot-runs\validation-dry-run'
if (Test-Path -LiteralPath $validationRun) {
    Remove-Item -LiteralPath $validationRun -Recurse -Force
}

& (Join-Path $PSScriptRoot 'run-agents.ps1') -DryRun -Quiet -RunId 'validation-dry-run' -Context 'Validation sample task.' | Out-Null

if (-not (Test-Path -LiteralPath (Join-Path $validationRun 'manifest.json') -PathType Leaf)) {
    throw "Dry-run validation did not create a manifest."
}

$manifest = Read-JsonFile -Path (Join-Path $validationRun 'manifest.json')
if ($manifest.status -ne 'completed') {
    throw "Dry-run manifest status should be completed."
}
foreach ($step in @($manifest.steps)) {
    if ($step.status -ne 'completed') {
        throw "Dry-run step '$($step.name)' status should be completed."
    }
}

Remove-Item -LiteralPath $validationRun -Recurse -Force

Write-Host "Agent configuration validation passed."
