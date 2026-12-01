#requires -Version 5.1
# 数字卷号完整组还原；-LegacyManifest 保留旧清单/gzip；确认前不写业务。
param([switch]$Check, [string]$Path, [string]$ReleaseDirectory, [switch]$LegacyManifest, [switch]$PauseOnExit)
$jobsToolsLoaded = $false
try {
    $inPlace = -not [string]::IsNullOrEmpty($ReleaseDirectory)
    if ($inPlace) {
        if ($Path -or $LegacyManifest) { throw '-ReleaseDirectory 不能和 -Path 或 -LegacyManifest 混用。' }
        $Path = $ReleaseDirectory
    }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Common/JobsTools.ps1')
    $jobsToolsLoaded = $true
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Common/FileVolumes.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Common/FileVolumeWorkflow.ps1')
    Invoke-JobsPortableVolumeTool -Tool 'MergeFile' -Check:$Check -Path $Path -LegacyManifest:$LegacyManifest -DefaultRoot $PSScriptRoot -InPlace:$inPlace
    exit 0
} catch [System.Management.Automation.PipelineStoppedException] {
    $PauseOnExit = $false
    exit 130
} catch {
    Write-Host ('✖ ' + $_.Exception.Message) -ForegroundColor Red
    exit 1
}
finally {
    if ($PauseOnExit -and $jobsToolsLoaded) { Wait-JobsConsoleExit }
}
