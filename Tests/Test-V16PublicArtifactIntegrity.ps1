# Release gate for exact public-name artifacts in a trusted isolated build stage.
param(
 [Parameter(Mandatory=$true)][string]$Package,
 [Parameter(Mandatory=$true)][string]$Portable,
 [Parameter(Mandatory=$true)][string]$ExpectedVersion,
 [Parameter(Mandatory=$true)][string]$ExpectedSetupSha256,
 [Parameter(Mandatory=$true)][string]$ExpectedPortableSha256
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Read-RdcPublicArtifactIntegrity.ps1')
$result=Read-RdcPublicArtifactIntegrity -Package $Package -Portable $Portable -ExpectedVersion $ExpectedVersion -ExpectedSetupSha256 $ExpectedSetupSha256 -ExpectedPortableSha256 $ExpectedPortableSha256
$result|ConvertTo-Json -Compress
'RDC_PUBLIC_ARTIFACT_INTEGRITY_PASS=1 FAIL=0'
