# All retention tests use a fresh private Temp directory; no actual run data is touched.
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'Scripts\rc1-test-log-retention.ps1')
$root=Join-Path ([IO.Path]::GetTempPath()) ('RdcRetentionFixture-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
$now=[datetime]::UtcNow
$pass=0;$success=$false
function Check([bool]$ok,[string]$label){if(!$ok){throw ('FAIL '+$label)};$script:pass++;'PASS '+$label}
function NewRun([int]$age,[string]$profile='Fast',[bool]$dirty=$true,[string]$reason='VERIFIED_COMPLETION',[int]$size=20){
 $id=[guid]::NewGuid().ToString('N');$d=Join-Path $root $id
 [void][IO.Directory]::CreateDirectory($d)
 $f=Join-Path $d 'Test-Fixture.ps1.stdout.log'
 [IO.File]::WriteAllText($f,('x'*$size))
 $t=$now.AddDays(-$age)
 [IO.File]::SetLastWriteTimeUtc($f,$t.AddSeconds(-1))
 $sp=Join-Path $d 'summary.json'
 $r=[ordered]@{Schema=3;RunId=$id;Profile=$profile;Dirty=$dirty;Overall='PASS';Suites=@(@{Suite='Test-Fixture.ps1';Reason=$reason})}
 [IO.File]::WriteAllText($sp,($r|ConvertTo-Json -Depth 4))
 [IO.File]::SetLastWriteTimeUtc($sp,$t)
 [pscustomobject]@{Dir=$d;Log=$f;Summary=$sp;Digest=(Get-FileHash -LiteralPath $sp).Hash}
}
try{
 $old=NewRun 40
 $mid=NewRun 12
 $recent=NewRun 3
 $newest=NewRun 1
 $release=NewRun 60 Release $false
 $full=NewRun 60 Full $false
 $ordinaryFull=NewRun 60 Full $false
 $j=Get-Content -LiteralPath $ordinaryFull.Summary -Raw|ConvertFrom-Json
 $j|Add-Member -NotePropertyName RetentionProtected -NotePropertyValue $false
 [IO.File]::WriteAllText($ordinaryFull.Summary,($j|ConvertTo-Json -Depth 4))
 [IO.File]::SetLastWriteTimeUtc($ordinaryFull.Summary,$now.AddDays(-60))
 $ordinaryFull.Digest=(Get-FileHash -LiteralPath $ordinaryFull.Summary).Hash
 $pinned=NewRun 60 Fast
 $j=Get-Content -LiteralPath $pinned.Summary -Raw|ConvertFrom-Json
 $j|Add-Member -NotePropertyName RetentionProtected -NotePropertyValue $true
 [IO.File]::WriteAllText($pinned.Summary,($j|ConvertTo-Json -Depth 4))
 [IO.File]::SetLastWriteTimeUtc($pinned.Summary,$now.AddDays(-60))
 $pinned.Digest=(Get-FileHash -LiteralPath $pinned.Summary).Hash
 $unresolved=NewRun 60 Fast $true 'TIMEOUT_PID_123'
 $active=NewRun 60
 [IO.File]::Delete($active.Summary)
 $unknown=NewRun 60
 [IO.File]::WriteAllText((Join-Path $unknown.Dir 'foreign.txt'),'keep')
 $bad=NewRun 60
 [IO.File]::WriteAllText($bad.Summary,'invalid JSON')
 $missingProfile=NewRun 60
 $j=Get-Content -LiteralPath $missingProfile.Summary -Raw|ConvertFrom-Json
 $j.PSObject.Properties.Remove('Profile')
 [IO.File]::WriteAllText($missingProfile.Summary,($j|ConvertTo-Json -Depth 4))
 [IO.File]::SetLastWriteTimeUtc($missingProfile.Summary,$now.AddDays(-60))
 $futureProfile=NewRun 60 'FutureQualification'
 $wrongCaseProfile=NewRun 60 'release'
 $arrayProfile=NewRun 60
 $j=Get-Content -LiteralPath $arrayProfile.Summary -Raw|ConvertFrom-Json
 $j.Profile=@('Fast','Release')
 [IO.File]::WriteAllText($arrayProfile.Summary,($j|ConvertTo-Json -Depth 4))
 [IO.File]::SetLastWriteTimeUtc($arrayProfile.Summary,$now.AddDays(-60))
 $unknownProfiles=@($missingProfile,$futureProfile,$wrongCaseProfile,$arrayProfile)
 foreach($x in $unknownProfiles){$x.Digest=(Get-FileHash -LiteralPath $x.Summary).Hash}
 $r=Invoke-RdcTestLogRetention -Root $root -Budget 1000 -Days 30 -Keep 2 -Now $now
 Check ($r.RemovedFiles -eq 2 -and $r.RemovedBytes -eq 40 -and ![IO.File]::Exists($old.Log) -and ![IO.File]::Exists($ordinaryFull.Log)) 'age removes only old ordinary log'
 Check ([IO.File]::Exists($mid.Log) -and [IO.File]::Exists($recent.Log) -and [IO.File]::Exists($newest.Log)) 'recent ordinary runs retained'
 Check ([IO.File]::Exists($release.Log) -and [IO.File]::Exists($full.Log) -and [IO.File]::Exists($pinned.Log)) 'Release and clean Full protected'
 Check ([IO.File]::Exists($unresolved.Log) -and [IO.File]::Exists($active.Log)) 'unresolved and incomplete runs protected'
 Check ([IO.File]::Exists($unknown.Log) -and [IO.File]::Exists($bad.Log) -and $r.SkippedRuns -eq 7) 'unknown and malformed runs fail closed'
 Check (@($unknownProfiles|Where-Object {![IO.File]::Exists($_.Log)}).Count -eq 0 -and $r.Status -ceq 'PARTIAL') 'unknown, missing, wrong-case and array profiles are skipped'
 Check ((Get-FileHash -LiteralPath $old.Summary).Hash -ceq $old.Digest) 'summary bytes preserved'
 $r=Invoke-RdcTestLogRetention -Root $root -Budget 40 -Days 30 -Keep 2 -Now $now
 Check ($r.RemovedFiles -eq 1 -and ![IO.File]::Exists($mid.Log) -and $r.OrdinaryBytes -eq 40 -and !$r.OverBudget) 'budget prunes oldest ordinary logs'
 Check ([IO.File]::Exists($recent.Log) -and [IO.File]::Exists($newest.Log)) 'latest runs survive budget pressure'
 $r=Invoke-RdcTestLogRetention -Root $root -Budget 1 -Days 30 -Keep 2 -Now $now
 Check ($r.OverBudget -and $r.RemovedFiles -eq 0 -and $r.Status -ceq 'PARTIAL') 'protected newest can exceed soft cap'
 $locked=NewRun 50
 $handle=[IO.File]::Open($locked.Log,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::None)
 try{$r=Invoke-RdcTestLogRetention -Root $root -Budget 1000 -Days 30 -Keep 2 -Now $now
  Check ($r.RemovedFiles -eq 0 -and [IO.File]::Exists($locked.Log) -and $r.Status -ceq 'PARTIAL') 'open log refuses deletion'
 }finally{$handle.Dispose()}
 $r=Invoke-RdcTestLogRetention -Root $root -Budget 1000 -Days 30 -Keep 2 -Now $now
 Check ($r.RemovedFiles -eq 1 -and ![IO.File]::Exists($locked.Log)) 'released log eligible'
 $lock=[IO.File]::Open((Join-Path $root '.retention.lock'),[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
 try{$r=Invoke-RdcTestLogRetention -Root $root -Now $now;Check ($r.Status -ceq 'SKIPPED_LOCK' -and !$r.RemovedFiles) 'concurrent cleaner refused'}finally{$lock.Dispose()}
 foreach($x in @($old,$mid,$recent,$newest,$release,$full,$ordinaryFull,$pinned,$unresolved,$locked)){
  Check ((Get-FileHash -LiteralPath $x.Summary).Hash -ceq $x.Digest) 'summary unchanged across cleanup'
 }
 foreach($x in $unknownProfiles){
  Check ([IO.File]::Exists($x.Log) -and (Get-FileHash -LiteralPath $x.Summary).Hash -ceq $x.Digest) 'unknown profile logs and summary preserved under budget pressure'
 }
 $success=$true
}finally{if($success){Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction Stop}}
'RDC_TEST_LOG_RETENTION_PASS='+$pass+' FAIL=0'
