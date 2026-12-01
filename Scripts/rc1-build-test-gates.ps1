# Build-only orchestration. Does not build, install or publish a product.
# The caller owns a clean trusted checkout and a fresh isolated stage.
function Get-RdcBuildSourceIdentity([string]$Repo){
 $ErrorActionPreference='Stop'
 $head=(& git -C $Repo rev-parse HEAD).Trim()
 if($LASTEXITCODE -ne 0 -or $head -cnotmatch '\A[a-f0-9]{40}\z'){throw 'RDC_BUILD_HEAD_UNKNOWN'}
 $branch=(& git -C $Repo branch --show-current).Trim()
 if($LASTEXITCODE -ne 0 -or !$branch){throw 'RDC_BUILD_BRANCH_UNKNOWN'}
 $changes=@(& git -C $Repo status --porcelain --untracked-files=normal)
 if($LASTEXITCODE -ne 0 -or $changes.Count){throw 'RDC_BUILD_REQUIRES_CLEAN_TREE'}
 $runner=Join-Path $Repo 'Scripts\Invoke-RdcTests.ps1'
 if(![IO.File]::Exists($runner)){throw 'RDC_BUILD_RUNNER_MISSING'}
 [pscustomobject]@{Head=$head;Branch=$branch;RunnerSha256=(Get-FileHash -LiteralPath $runner -Algorithm SHA256).Hash}
}
function Assert-RdcBuildSourceIdentity([string]$Repo,$Identity){
 $current=Get-RdcBuildSourceIdentity $Repo
 if($current.Head -cne $Identity.Head -or $current.Branch -cne $Identity.Branch -or $current.RunnerSha256 -cne $Identity.RunnerSha256){throw 'RDC_BUILD_SOURCE_CHANGED'}
}
function Invoke-RdcBuildTestGate {
 param(
  [Parameter(Mandatory=$true)][string]$Repo,
  [Parameter(Mandatory=$true)]$Identity,
  [Parameter(Mandatory=$true)][ValidateSet('Full','Release')][string]$Profile,
  [string]$Package='', [string]$Portable='', [string]$Version='',
  [string]$SetupSha256='', [string]$PortableSha256=''
 )
 $ErrorActionPreference='Stop'
 Assert-RdcBuildSourceIdentity $Repo $Identity
 $runner=Join-Path $Repo 'Scripts\Invoke-RdcTests.ps1'
 $exe=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
 $arguments=@('-Profile',$Profile,'-PreserveEvidence')
 if($Profile -eq 'Release'){
  if($Version -cnotmatch '\A(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\z' -or $SetupSha256 -cnotmatch '\A[A-F0-9]{64}\z' -or $PortableSha256 -cnotmatch '\A[A-F0-9]{64}\z'){throw 'RDC_BUILD_ARTIFACT_IDENTITY'}
  $setup=Join-Path $Package ('RDC.Relay.Setup.v'+$Version+'.exe')
  if((Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash -cne $SetupSha256 -or (Get-FileHash -LiteralPath $Portable -Algorithm SHA256).Hash -cne $PortableSha256){throw 'RDC_BUILD_ARTIFACT_CHANGED'}
  $arguments+=@('-Package',$Package,'-Portable',$Portable,'-ExpectedVersion',$Version,'-ExpectedSetupSha256',$SetupSha256,'-ExpectedPortableSha256',$PortableSha256,'-ExpectedSourceHead',$Identity.Head)
 }
 # Native child exit is captured immediately. Never interpret exit 2 alone as success.
 $output=@(& $exe -NoProfile -NonInteractive -File $runner @arguments)
 $code=$LASTEXITCODE
 try{$report=($output -join [Environment]::NewLine)|ConvertFrom-Json -ErrorAction Stop}catch{throw ('RDC_BUILD_GATE_REPORT_INVALID '+$Profile)}
 if($report.Schema -ne 3 -or $report.RunId -cnotmatch '\A[a-f0-9]{32}\z' -or $report.Profile -cne $Profile -or
    $report.Head -cne $Identity.Head -or $report.Dirty -isnot [bool] -or $report.Dirty -or
    $report.RunnerSha256 -cne $Identity.RunnerSha256 -or $report.RetentionProtected -isnot [bool] -or !$report.RetentionProtected -or $report.ReleaseQualified -isnot [bool] -or $report.ReleaseQualified){throw ('RDC_BUILD_GATE_IDENTITY '+$Profile)}
 $reportPath=Join-Path ([IO.Path]::GetTempPath()) ('RdcRelayTestRunner\'+$report.RunId+'\summary.json')
 if(![IO.File]::Exists($reportPath) -or (Get-Item -LiteralPath $reportPath).Length -gt 1MB){throw 'RDC_BUILD_GATE_REPORT_MISSING'}
 $persisted=Get-Content -LiteralPath $reportPath -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 if(($persisted|ConvertTo-Json -Depth 8 -Compress) -cne ($report|ConvertTo-Json -Depth 8 -Compress)){throw 'RDC_BUILD_GATE_REPORT_MISMATCH'}
 $expected=if($Profile -eq 'Full'){58}else{63}
 $expectedScope=if($Profile -eq 'Full'){'SOURCE_AND_ISOLATED_FIXTURES'}else{'SOURCE_AND_EXACT_PUBLIC_ARTIFACTS'}
 $seen=New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
 if($report.AutomaticOverall -cne 'PASS' -or $report.Scope -cne $expectedScope -or $report.PlannedSuites -ne $expected -or
    $report.Passed -ne $expected -or $report.Failed -ne 0 -or $report.NotChecked -ne 0 -or @($report.Suites).Count -ne $expected){throw ('RDC_BUILD_GATE_NOT_PASSED '+$Profile+' '+$report.RunId)}
 foreach($suite in $report.Suites){
  if($suite.Suite -cnotmatch '\ATest-[A-Za-z0-9_-]+\.ps1\z' -or !$seen.Add($suite.Suite) -or $suite.Status -cne 'PASS' -or $suite.Reason -cne 'VERIFIED_COMPLETION' -or $suite.ExitCode -ne 0 -or $suite.Checks -le 0){throw 'RDC_BUILD_GATE_SUITE_INVALID'}
 }
 if($Profile -eq 'Full'){
  if($code -ne 0 -or $report.Overall -cne 'PASS' -or $null -ne $report.ArtifactIdentity){throw 'RDC_BUILD_FULL_STATUS'}
 }else{
  $a=$report.ArtifactIdentity
  if($code -ne 2 -or $report.Overall -cne 'NOT CHECKED' -or $a.ExpectedSourceHead -cne $Identity.Head -or
     $a.Version -cne $Version -or $a.SetupSha256 -cne $SetupSha256 -or $a.PortableSha256 -cne $PortableSha256){throw 'RDC_BUILD_RELEASE_STATUS'}
  if($report.DeferredReleaseGates.Count -ne 7 -or @($report.DeferredReleaseGates|Where-Object Status -ne 'NOT CHECKED').Count){throw 'RDC_BUILD_RELEASE_DEFERRED_STATUS'}
  foreach($name in @('Test-V16PublicArtifactIntegrity.ps1','Test-V16QualificationPackage.ps1','Test-V16FullHostUpdate.ps1','Test-V16ReviewR2006.ps1','Test-V16AppIconV04.ps1')){
   if(!$seen.Contains($name)){throw 'RDC_BUILD_RELEASE_ARTIFACT_GATE_MISSING'}
  }
  if((Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash -cne $SetupSha256 -or (Get-FileHash -LiteralPath $Portable -Algorithm SHA256).Hash -cne $PortableSha256){throw 'RDC_BUILD_ARTIFACT_CHANGED'}
 }
 Assert-RdcBuildSourceIdentity $Repo $Identity
 [pscustomobject]@{Profile=$Profile;RunId=$report.RunId;ReportSha256=(Get-FileHash -LiteralPath $reportPath -Algorithm SHA256).Hash;AutomaticOverall=$report.AutomaticOverall;Overall=$report.Overall;Suites=$report.Passed;RunnerExitCode=$code}
}
