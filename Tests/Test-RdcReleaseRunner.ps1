# Test Release scheduling using only synthetic marker scripts, never real package code.
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$sourceRunner=Join-Path $repo 'Scripts\Invoke-RdcTests.ps1'
$root=Join-Path ([IO.Path]::GetTempPath()) ('RdcReleaseRunner-'+[guid]::NewGuid().ToString('N'))
$fixture=Join-Path $root 'source'
$stage=Join-Path $root "stage & fixture's"
$package=Join-Path $stage 'package'
$portable=Join-Path $stage 'RDC.Relay.v2.3.4.Portable.zip'
$setup=Join-Path $package 'RDC.Relay.Setup.v2.3.4.exe'
$launcher=Join-Path $package 'RDC Relay.exe'
$scripts=Join-Path $fixture 'Scripts';$tests=Join-Path $fixture 'Tests'
foreach($p in @($scripts,$tests,$package)){[void][IO.Directory]::CreateDirectory($p)}
$pass=0
function Check([bool]$ok,[string]$label){if(!$ok){throw ('FAIL '+$label)};$script:pass++;'PASS '+$label}
$oldTemp=$env:TEMP;$oldTmp=$env:TMP
$completed=$false
try{
 $isolatedTemp=Join-Path $root 'isolated-temp'
 [void][IO.Directory]::CreateDirectory($isolatedTemp)
 $env:TEMP=$isolatedTemp;$env:TMP=$isolatedTemp
 $runner=Join-Path $scripts 'Invoke-RdcTests.ps1'
 [IO.File]::Copy($sourceRunner,$runner,$false)
 [IO.File]::Copy((Join-Path $repo 'Scripts\rc1-test-log-retention.ps1'),(Join-Path $scripts 'rc1-test-log-retention.ps1'),$false)
 foreach($p in @($setup,$portable,$launcher)){[IO.File]::WriteAllText($p,'inert fixture, not executable')}
 $setupHash=(Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash
 $zipHash=(Get-FileHash -LiteralPath $portable -Algorithm SHA256).Hash
 $rx="@\{Name='(Test-[A-Za-z0-9_-]+\.ps1)';Marker='([A-Z0-9_]+)';Group='([A-Za-z]+)';Timeout=\d+(?:;Arguments='([A-Za-z]+)')?\}"
 $rows=@([regex]::Matches([IO.File]::ReadAllText($runner),$rx))
 Check ($rows.Count -eq 65) 'explicit 65 suite plan'
 $names=@($rows|ForEach-Object{$_.Groups[1].Value})
 $artifactNames=@('Test-V16PublicArtifactIntegrity.ps1','Test-V16QualificationPackage.ps1','Test-V16FullHostUpdate.ps1','Test-V16ReviewR2006.ps1','Test-V16AppIconV04.ps1')
 Check (($names[60..64] -join '|') -ceq ($artifactNames -join '|')) 'five mandatory artifact checks in reviewed order'
 function Literal([string]$s){"'"+$s.Replace("'","''")+"'"}
 $nl=[Environment]::NewLine
 foreach($row in $rows){
  $name=$row.Groups[1].Value;$marker=$row.Groups[2].Value;$kind=$row.Groups[4].Value
  $body=''
  if($kind -in @('Artifact','Public')){
   $body='param([string]$Package,[string]$Portable,[string]$ExpectedVersion,[string]$ExpectedSetupSha256,[string]$ExpectedPortableSha256,[switch]$PublicPreflight)'+$nl+
    'if($Package -cne '+(Literal $package)+' -or $Portable -cne '+(Literal $portable)+' -or $ExpectedVersion -cne ''2.3.4'' -or $ExpectedSetupSha256 -cne '+(Literal $setupHash)+' -or $ExpectedPortableSha256 -cne '+(Literal $zipHash)+' -or [bool]$PublicPreflight -ne $'+$(if($kind -eq 'Public'){'true'}else{'false'})+'){throw ''ARGUMENT_MISMATCH''}'+$nl
  }elseif($kind -eq 'Icon'){
   $body='param([string]$SetupPath,[string]$LauncherPath)'+$nl+'if($SetupPath -cne '+(Literal $setup)+' -or $LauncherPath -cne '+(Literal $launcher)+'){throw ''ICON_ARGUMENT_MISMATCH''}'+$nl
  }
  $body+="Write-Output '"+$marker+"_PASS=1 FAIL=0'; exit 0"
  [IO.File]::WriteAllText((Join-Path $tests $name),$body)
 }
 & git -C $fixture init --quiet
 if($LASTEXITCODE){throw 'FIXTURE_INIT'}
 & git -C $fixture config --local core.autocrlf false
 if($LASTEXITCODE){throw 'FIXTURE_CONFIG'}
 function CommitFixture{
  & git -C $fixture add -- Scripts Tests
  if($LASTEXITCODE){throw 'FIXTURE_ADD'}
  & git -C $fixture -c user.name=RdcFixture -c user.email=fixture@example.invalid -c commit.gpgsign=false commit --quiet -m fixture
  if($LASTEXITCODE){throw 'FIXTURE_COMMIT'}
  return (& git -C $fixture rev-parse HEAD).Trim()
 }
 $script:head=CommitFixture
 function RunRelease([string]$expectedHead,[string]$digest=$setupHash,[string]$version='2.3.4',[string]$packagePath=$package){
  $exe=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
  $raw=& $exe -NoProfile -NonInteractive -File $runner -Profile Release -MaxSuiteSeconds 10 -Package $packagePath -Portable $portable -ExpectedVersion $version -ExpectedSetupSha256 $digest -ExpectedPortableSha256 $zipHash -ExpectedSourceHead $expectedHead
  $code=$LASTEXITCODE
  [pscustomobject]@{Code=$code;Report=(($raw -join [Environment]::NewLine)|ConvertFrom-Json)}
 }
 function Blocked($run,[string]$reason){
  return ($run.Code -eq 2 -and $run.Report.Overall -ceq 'NOT CHECKED' -and $run.Report.AutomaticOverall -ceq 'NOT CHECKED' -and $run.Report.Passed -eq 0 -and $run.Report.Suites[0].Reason -ceq $reason -and @($run.Report.Suites|Where-Object Status -ne 'NOT CHECKED').Count -eq 0)
 }
 Check (Blocked (RunRelease ('0'*40)) 'RELEASE_SOURCE_HEAD_MISMATCH') 'wrong source commit denied before scheduling'
 Check (Blocked (RunRelease $head 'bad') 'RELEASE_INPUTS_INVALID') 'malformed digest denied'
 Check (Blocked (RunRelease $head $setupHash '1.5.18') 'RELEASE_ARTIFACT_INPUT_REFUSED') 'old version denied'
 Check (Blocked (RunRelease $head $setupHash '2.3.4' 'relative\package') 'RELEASE_ARTIFACT_INPUT_REFUSED') 'relative package path denied'
 $dirtyFile=Join-Path $fixture 'dirty.txt';[IO.File]::WriteAllText($dirtyFile,'dirty')
 try{Check (Blocked (RunRelease $head) 'RELEASE_REQUIRES_CLEAN_TREE') 'dirty checkout denied'}finally{[IO.File]::Delete($dirtyFile)}
 [IO.File]::Delete($portable)
 try{Check (Blocked (RunRelease $head) 'RELEASE_ARTIFACT_INPUT_REFUSED') 'missing portable denied'}finally{[IO.File]::WriteAllText($portable,'inert fixture, not executable')}
 $run=RunRelease $head
 $r=$run.Report
 Check ($run.Code -eq 2 -and $r.AutomaticOverall -ceq 'PASS' -and $r.Overall -ceq 'NOT CHECKED' -and !$r.ReleaseQualified -and $r.Passed -eq 65 -and !$r.Failed -and !$r.NotChecked) 'all synthetic automatic suites passed but release not qualified'
 Check (($r.Suites.Suite -join '|') -ceq ($names -join '|') -and @($r.Suites|Where-Object Group -eq 'Artifact').Count -eq 5) 'exact order and artifact group'
 Check ($r.ArtifactIdentity.ExpectedSourceHead -ceq $head -and $r.ArtifactIdentity.Version -ceq '2.3.4' -and $r.ArtifactIdentity.SetupSha256 -ceq $setupHash -and $r.ArtifactIdentity.PortableSha256 -ceq $zipHash -and !$r.Dirty) 'report binds caller supplied source and artifact identity'
 Check ($r.DeferredReleaseGates.Count -eq 7 -and @($r.DeferredReleaseGates|Where-Object Status -ne 'NOT CHECKED').Count -eq 0) 'manual and OS acceptance remain unchecked'
 [IO.File]::WriteAllText((Join-Path $tests $artifactNames[0]),'param([string]$Package,[string]$Portable,[string]$ExpectedVersion,[string]$ExpectedSetupSha256,[string]$ExpectedPortableSha256); Write-Output ''FAIL synthetic integrity''; exit 1')
 $head=CommitFixture
 $run=RunRelease $head;$r=$run.Report
 Check ($run.Code -eq 1 -and $r.AutomaticOverall -ceq 'FAIL' -and $r.Overall -ceq 'FAIL' -and $r.Passed -eq 60 -and $r.Failed -eq 1 -and $r.NotChecked -eq 4) 'failed integrity gate prevents subsequent artifact checks'
 Check (@($r.Suites|Where-Object Reason -eq 'PRIOR_REQUIRED_GATE_NOT_PASSED').Count -eq 4 -and !$r.ReleaseQualified) 'every blocked artifact explicitly reported'
 $completed=$true
}finally{
 $env:TEMP=$oldTemp;$env:TMP=$oldTmp
 # Remove only this run's newly generated GUID Temp root, including read-only Git objects.
 if($completed -and [IO.Directory]::Exists($root)){Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction Stop}
}
'RDC_RELEASE_RUNNER_SELFTEST_PASS='+$pass+' FAIL=0'
