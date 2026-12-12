# Test orchestration with inert synthetic runner reports in a private Git fixture.
# Never compile or launch Setup, Launcher, Remote or the real builder's build route.
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
. (Join-Path $repo 'Scripts\rc1-build-test-gates.ps1')
$pass=0
function Check([bool]$ok,[string]$label){if(!$ok){throw ('FAIL '+$label)};$script:pass++;'PASS '+$label}
function Refuse([scriptblock]$call,[string]$reason){
 try{[void](& $call);return $false}catch{
  if($_.Exception.Message -notlike ($reason+'*')){Write-Host ('EXPECTED='+$reason+' ACTUAL='+$_.Exception.Message)}
  return $_.Exception.Message -like ($reason+'*')
 }
}
$root=Join-Path ([IO.Path]::GetTempPath()) ('RdcBuildGates-'+[guid]::NewGuid().ToString('N'))
$fixture=Join-Path $root 'source'
$scripts=Join-Path $fixture 'Scripts'
$stage=Join-Path $root "stage with space & quote's"
$package=Join-Path $stage 'package'
foreach($p in @($scripts,$package)){[void][IO.Directory]::CreateDirectory($p)}
$setup=Join-Path $package 'RDC.Relay.Setup.v2.3.4.exe'
$portable=Join-Path $stage 'RDC.Relay.v2.3.4.Portable.zip'
$oldScenario=$env:RDC_BUILD_GATE_FIXTURE_SCENARIO
$oldIndex=$env:RDC_BUILD_GATE_FIXTURE_INDEX
$oldFixture=$env:RDC_BUILD_GATE_FIXTURE_ROOT
$oldTemp=$env:TEMP;$oldTmp=$env:TMP
$completed=$false
try{
 $isolatedTemp=Join-Path $root 'isolated-temp'
 [void][IO.Directory]::CreateDirectory($isolatedTemp)
 $env:TEMP=$isolatedTemp;$env:TMP=$isolatedTemp
 $env:RDC_BUILD_GATE_FIXTURE_INDEX=Join-Path $root 'runs.txt'
 $env:RDC_BUILD_GATE_FIXTURE_ROOT=$fixture
 $env:RDC_BUILD_GATE_FIXTURE_SCENARIO='valid'
 foreach($p in @($setup,$portable)){[IO.File]::WriteAllText($p,'inert bytes')}
 $setupHash=(Get-FileHash -LiteralPath $setup).Hash;$portableHash=(Get-FileHash -LiteralPath $portable).Hash
 $actual=[IO.File]::ReadAllText((Join-Path $repo 'Scripts\Invoke-RdcTests.ps1'))
 $rows=@([regex]::Matches($actual,"@\{Name='(Test-[A-Za-z0-9_-]+\.ps1)';Marker='([A-Z0-9_]+)';Group='([A-Za-z]+)';Timeout=\d+(?:;Arguments='([A-Za-z]+)')?\}"))
 Check ($rows.Count -eq 65) 'fixture uses explicit reviewed suite names'
 $names=@($rows|ForEach-Object{$_.Groups[1].Value})
 [IO.File]::WriteAllText((Join-Path $scripts 'names.json'),($names|ConvertTo-Json))
 $runner=@'
param([string]$Profile,[string]$Package,[string]$Portable,[string]$ExpectedVersion,[string]$ExpectedSetupSha256,[string]$ExpectedPortableSha256,[string]$ExpectedSourceHead,[switch]$PreserveEvidence)
$ErrorActionPreference='Stop'
$scenario=$env:RDC_BUILD_GATE_FIXTURE_SCENARIO
$root=Split-Path -Parent $PSScriptRoot
$head=(& git -C $root rev-parse HEAD).Trim()
$id=[guid]::NewGuid().ToString('N')
[IO.File]::AppendAllText($env:RDC_BUILD_GATE_FIXTURE_INDEX,$id+[Environment]::NewLine)
$names=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'names.json') -Raw|ConvertFrom-Json
$release=$Profile -eq 'Release'
$count=if($release){65}else{60}
if($release -and ($ExpectedSourceHead -cne $head -or $ExpectedVersion -cne '2.3.4' -or (Get-FileHash -LiteralPath $Portable).Hash -cne $ExpectedPortableSha256 -or (Get-FileHash -LiteralPath (Join-Path $Package 'RDC.Relay.Setup.v2.3.4.exe')).Hash -cne $ExpectedSetupSha256)){throw 'FIXTURE_ARGUMENTS'}
$report=[ordered]@{
 Schema=3;RunId=$id;Profile=$Profile;Head=$head;Dirty=$false;RetentionProtected=[bool]$PreserveEvidence
 Scope=$(if($release){'SOURCE_AND_EXACT_PUBLIC_ARTIFACTS'}else{'SOURCE_AND_ISOLATED_FIXTURES'})
 PlannedSuites=$count;AutomaticOverall='PASS';ArtifactIdentity=$(if($release){[ordered]@{ExpectedSourceHead=$ExpectedSourceHead;Version=$ExpectedVersion;SetupSha256=$ExpectedSetupSha256;PortableSha256=$ExpectedPortableSha256}}else{$null})
 DeferredReleaseGates=@(1..7|ForEach-Object{[ordered]@{Gate=('fixture'+$_);Status='NOT CHECKED'}})
 RunnerSha256=(Get-FileHash -LiteralPath $PSCommandPath).Hash
 Overall=$(if($release){'NOT CHECKED'}else{'PASS'});ReleaseQualified=$false;Passed=$count;Failed=0;NotChecked=0
 Suites=@($names[0..($count-1)]|ForEach-Object{[ordered]@{Suite=$_;Status='PASS';Reason='VERIFIED_COMPLETION';ExitCode=0;Checks=1}})
}
$code=if($release){2}else{0}
switch($scenario){
 'malformed'{'not-json';exit 2}
 'failed'{$report.AutomaticOverall='FAIL';$report.Overall='FAIL';$report.Passed--; $report.Failed=1;$code=1}
 'incomplete'{$report.Passed--;$report.NotChecked=1;$report.AutomaticOverall='NOT CHECKED';$report.Overall='NOT CHECKED';$code=2}
 'duplicate'{$report.Suites[-1].Suite=$report.Suites[0].Suite}
 'wronghead'{$report.Head='0'*40}
 'wrongrunner'{$report.RunnerSha256='A'*64}
 'unprotected'{$report.RetentionProtected=$false}
 'badartifact'{$report.ArtifactIdentity.SetupSha256='A'*64}
 'falsequalified'{$report.ReleaseQualified=$true}
 'wrongexit'{$code=0}
 'wrongdeferred'{$report.DeferredReleaseGates[0].Status='PASS'}
 'mutateartifact'{[IO.File]::AppendAllText($Portable,'changed')}
 'mutatesource'{[IO.File]::WriteAllText((Join-Path $env:RDC_BUILD_GATE_FIXTURE_ROOT 'dirty.txt'),'changed')}
}
$dir=Join-Path ([IO.Path]::GetTempPath()) ('RdcRelayTestRunner\'+$id)
if($scenario -ne 'missingreport'){
 [void][IO.Directory]::CreateDirectory($dir)
 [IO.File]::WriteAllText((Join-Path $dir 'summary.json'),($report|ConvertTo-Json -Depth 8))
}
if($scenario -eq 'mismatchreport'){$report.Passed--}
$report|ConvertTo-Json -Depth 8 -Compress
exit $code
'@
 [IO.File]::WriteAllText((Join-Path $scripts 'Invoke-RdcTests.ps1'),$runner)
 & git -C $fixture init --quiet
 if($LASTEXITCODE){throw 'FIXTURE_INIT'}
 & git -C $fixture config --local core.autocrlf false
 if($LASTEXITCODE){throw 'FIXTURE_CONFIG'}
 & git -C $fixture add -- Scripts
 if($LASTEXITCODE){throw 'FIXTURE_ADD'}
 & git -C $fixture -c user.name=RdcFixture -c user.email=fixture@example.invalid -c commit.gpgsign=false commit --quiet -m fixture
 if($LASTEXITCODE){throw 'FIXTURE_COMMIT'}
 $identity=Get-RdcBuildSourceIdentity $fixture
 function FullGate{Invoke-RdcBuildTestGate -Repo $fixture -Identity $identity -Profile Full}
 function ReleaseGate{Invoke-RdcBuildTestGate -Repo $fixture -Identity $identity -Profile Release -Package $package -Portable $portable -Version '2.3.4' -SetupSha256 $setupHash -PortableSha256 $portableHash}
 $full=FullGate
 Check ($full.Overall -ceq 'PASS' -and $full.Suites -eq 60 -and $full.RunnerExitCode -eq 0 -and $full.ReportSha256 -match '^[A-F0-9]{64}$') 'prebuild Full accepted'
 $rel=ReleaseGate
 Check ($rel.Overall -ceq 'NOT CHECKED' -and $rel.AutomaticOverall -ceq 'PASS' -and $rel.Suites -eq 65 -and $rel.RunnerExitCode -eq 2) 'postbuild automatic PASS does not imply publication'
 foreach($case in @(
  @('malformed','RDC_BUILD_GATE_REPORT_INVALID'),@('failed','RDC_BUILD_GATE_NOT_PASSED'),
  @('incomplete','RDC_BUILD_GATE_NOT_PASSED'),@('duplicate','RDC_BUILD_GATE_SUITE_INVALID'),
  @('wronghead','RDC_BUILD_GATE_IDENTITY'),@('wrongrunner','RDC_BUILD_GATE_IDENTITY'),@('unprotected','RDC_BUILD_GATE_IDENTITY'),
  @('missingreport','RDC_BUILD_GATE_REPORT_MISSING'),@('mismatchreport','RDC_BUILD_GATE_REPORT_MISMATCH')
 )){
  $env:RDC_BUILD_GATE_FIXTURE_SCENARIO=$case[0]
  Check (Refuse {FullGate} $case[1]) ('prebuild refuses '+$case[0])
 }
 foreach($case in @(
  @('failed','RDC_BUILD_GATE_NOT_PASSED'),@('incomplete','RDC_BUILD_GATE_NOT_PASSED'),
  @('badartifact','RDC_BUILD_RELEASE_STATUS'),@('falsequalified','RDC_BUILD_GATE_IDENTITY'),
  @('wrongexit','RDC_BUILD_RELEASE_STATUS'),@('wrongdeferred','RDC_BUILD_RELEASE_DEFERRED_STATUS')
 )){
  $env:RDC_BUILD_GATE_FIXTURE_SCENARIO=$case[0]
  Check (Refuse {ReleaseGate} $case[1]) ('postbuild refuses '+$case[0])
 }
 $env:RDC_BUILD_GATE_FIXTURE_SCENARIO='valid'
 $count=@(Get-Content -LiteralPath $env:RDC_BUILD_GATE_FIXTURE_INDEX).Count
 [IO.File]::AppendAllText($portable,'changed')
 try{Check (Refuse {ReleaseGate} 'RDC_BUILD_ARTIFACT_CHANGED') 'changed archive refused before runner'}finally{[IO.File]::WriteAllText($portable,'inert bytes')}
 Check (@(Get-Content -LiteralPath $env:RDC_BUILD_GATE_FIXTURE_INDEX).Count -eq $count) 'no child scheduled for wrong digest'
 $env:RDC_BUILD_GATE_FIXTURE_SCENARIO='mutateartifact'
 try{Check (Refuse {ReleaseGate} 'RDC_BUILD_ARTIFACT_CHANGED') 'archive change during gate refused'}finally{[IO.File]::WriteAllText($portable,'inert bytes')}
 $env:RDC_BUILD_GATE_FIXTURE_SCENARIO='mutatesource'
 try{Check (Refuse {FullGate} 'RDC_BUILD_REQUIRES_CLEAN_TREE') 'source change during prebuild refused'}finally{[IO.File]::Delete((Join-Path $fixture 'dirty.txt'))}
 $env:RDC_BUILD_GATE_FIXTURE_SCENARIO='valid'
 [IO.File]::WriteAllText((Join-Path $fixture 'dirty.txt'),'changed')
 try{Check (Refuse {FullGate} 'RDC_BUILD_REQUIRES_CLEAN_TREE') 'dirty source refused before gate'}finally{[IO.File]::Delete((Join-Path $fixture 'dirty.txt'))}
 $builder=[IO.File]::ReadAllText((Join-Path $repo 'Scripts\build-rc1-full.ps1'))
 $pre=$builder.IndexOf('Invoke-RdcBuildTestGate -Repo $repo -Identity $buildIdentity -Profile Full')
 $create=$builder.IndexOf('[IO.Directory]::CreateDirectory($payload)')
 $compile=$builder.IndexOf('& $compiler /nologo')
 $archive=$builder.IndexOf('$verify=[IO.Compression.ZipFile]::OpenRead($portable)')
 $post=$builder.IndexOf('Invoke-RdcBuildTestGate -Repo $repo -Identity $buildIdentity -Profile Release')
 $emit=$builder.IndexOf("Write-Output ('RC1_FULL_PACKAGE='+")
 Check ($pre -gt 0 -and $pre -lt $create -and $create -lt $compile -and $compile -lt $archive -and $archive -lt $post -and $post -lt $emit) 'actual builder gate order before compile and after ZIP, before success output'
 Check ($builder.Contains('RC1_WRONG_FEATURE_BRANCH') -and $builder.IndexOf('RC1_WRONG_FEATURE_BRANCH') -lt $pre -and $builder.Contains('NONPUBLIC_RELEASE_PROFILE_UNSUPPORTED')) 'branch restriction and private release distinction retained'
 $privateBranch='!($branch -ceq ''integration/v1.6.2-qualification'' -and $ReleaseQualification -and !$PublicPreflight -and $QualificationVersion -ceq ''1.6.2'')'
 $wrapper=[IO.File]::ReadAllText((Join-Path $repo 'Scripts\\build-v16-release.ps1'))
 $wrapperBranch='!($branch -ceq ''integration/v1.6.2-qualification'' -and !$PublicPreflight -and $QualificationVersion -ceq ''1.6.2'')'
 Check ($builder.Contains($privateBranch) -and $wrapper.Contains($wrapperBranch)) '1.6.2 branch is restricted to private numeric qualification; public preflight remains denied'
 $pending=Join-Path $stage 'build-test-evidence.json';$temp=$pending+'.tmp'
 [IO.File]::WriteAllText($pending,'pending');[IO.File]::WriteAllText($temp,'verified')
 [IO.File]::Replace($temp,$pending,($pending+'.pending.bak'))
 Check ([IO.File]::ReadAllText($pending) -ceq 'verified' -and [IO.File]::ReadAllText($pending+'.pending.bak') -ceq 'pending' -and ![IO.File]::Exists($temp)) 'evidence replacement retains pending backup'
 $completed=$true
}finally{
 $env:TEMP=$oldTemp;$env:TMP=$oldTmp
 $env:RDC_BUILD_GATE_FIXTURE_SCENARIO=$oldScenario
 $env:RDC_BUILD_GATE_FIXTURE_INDEX=$oldIndex
 $env:RDC_BUILD_GATE_FIXTURE_ROOT=$oldFixture
 if($completed -and [IO.Directory]::Exists($root)){Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction Stop}
}
'RDC_BUILD_TEST_GATES_PASS='+$pass+' FAIL=0'
