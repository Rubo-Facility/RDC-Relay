# Full Host/GUI release pipeline, qualification stage.
# Public publication remains intentionally disabled until the activation,
# ARP/uninstall and update-channel migration contracts pass OS-level trials.
param([switch]$Qualify,[switch]$PublicPreflight,[string]$QualificationVersion='1.6.0')
$ErrorActionPreference='Stop'
if(-not $Qualify){throw 'RDC_V16_PUBLICATION_NOT_READY_USE_QUALIFY'}
$repo=Split-Path -Parent $PSScriptRoot
$branch=(git -C $repo branch --show-current).Trim()
if($LASTEXITCODE -ne 0){throw 'RDC_V16_QUALIFICATION_TOPIC_BRANCH_REQUIRED'}
if($branch -cnotin @('fix/rc1-tray-exit-prompt','integration/v1.6.0-replacement') -and !($branch -ceq 'integration/next-r09-qualification' -and $PublicPreflight -and $QualificationVersion -ceq '1.6.0') -and !($branch -ceq 'integration/v1.6.1-qualification' -and $PublicPreflight -and $QualificationVersion -ceq '1.6.1') -and !($branch -ceq 'integration/v1.6.2-qualification' -and !$PublicPreflight -and $QualificationVersion -ceq '1.6.2')){throw 'RDC_V16_QUALIFICATION_TOPIC_BRANCH_REQUIRED'}
if(@(git -C $repo status --porcelain).Count){throw 'RDC_V16_QUALIFICATION_REQUIRES_CLEAN_TREE'}
$arguments=@{Build=$true;ReleaseQualification=$true;QualificationVersion=$QualificationVersion;PublicPreflight=[bool]$PublicPreflight}
& (Join-Path $PSScriptRoot 'build-rc1-full.ps1') @arguments
$code=$LASTEXITCODE
if($PublicPreflight -and $code -eq 2){exit 2}
if($code -ne 0){throw 'RDC_V16_QUALIFICATION_FAILED'}