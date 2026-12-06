# Test the runner itself in a fresh, inert synthetic Git fixture.
# No product code, installer, Remote, GUI, credentials or network is used.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$runner=Join-Path $root 'Scripts\Invoke-RdcTests.ps1'
$fixture=Join-Path ([IO.Path]::GetTempPath()) ('RdcRunnerSelfTest-'+[guid]::NewGuid().ToString('N'))
$tests=Join-Path $fixture 'Tests'
$scripts=Join-Path $fixture 'Scripts'
[void][IO.Directory]::CreateDirectory($tests)
[void][IO.Directory]::CreateDirectory($scripts)
$names=@('Test-V16OwnerBoundaryStatic.ps1','Test-V16OwnerRemoteState.ps1','Test-V160LatestContract.ps1','Test-V16OwnerLiveActivity.ps1','Test-V16OwnerToolJournal.ps1','Test-V162PowerWindow.ps1','Test-V162PowerEvidence.ps1','Test-V162PowerProvenance.ps1','Test-V162PowerHostIntegration.ps1','Test-V162NoticePolicy.ps1','Test-V162TrayProcedural.ps1')
$markers=@('RC1_OWNER_BOUNDARY','RC1_OWNER_REMOTE_STATE','RDC_LATEST_CONTRACT','RC1_LIVE_ACTIVITY','RC1_OWNER_TOOL_JOURNAL','RDC_POWER_WINDOW','RDC_POWER_EVIDENCE','RDC_POWER_PROVENANCE','RDC_POWER_HOST_INTEGRATION','RDC_NOTICE_POLICY','RDC_TRAY_PROCEDURAL')
$pass=0
function Check([bool]$condition,[string]$label){
    if(-not $condition){throw ('FAIL '+$label)}
    $script:pass++
}
function Set-Fixture([string]$first){
    for($i=0;$i -lt $names.Count;$i++){
        $text="Write-Output '"+$markers[$i]+"_PASS=1 FAIL=0'; exit 0"
        if($i -eq 0){$text=$first}
        [IO.File]::WriteAllText((Join-Path $tests $names[$i]),$text)
    }
}
function Run-Case([string]$label,[string]$expected,[int]$exitCode,[string]$reason,[int]$seconds=90,[string]$profile='Fast'){
    $exe=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $raw=& $exe -NoProfile -NonInteractive -File (Join-Path $scripts 'Invoke-RdcTests.ps1') -Profile $profile -MaxSuiteSeconds $seconds
    $actualCode=$LASTEXITCODE
    $json=($raw -join [Environment]::NewLine)|ConvertFrom-Json
    Check ($actualCode -eq $exitCode) ($label+' exit code')
    Check ($json.Overall -ceq $expected) ($label+' overall')
    Check ($json.Suites[0].Reason -like $reason) ($label+' reason')
    Check ($json.ReleaseQualified -eq $false) ($label+' no release qualification')
    $report=Join-Path ([IO.Path]::GetTempPath()) ('RdcRelayTestRunner\'+$json.RunId)
    Check ([IO.File]::Exists((Join-Path $report 'summary.json'))) ($label+' persisted report')
    $saved=Get-Content -LiteralPath (Join-Path $report 'summary.json') -Raw|ConvertFrom-Json
    Check ($saved.Overall -ceq $json.Overall -and $saved.RunId -ceq $json.RunId) ($label+' report matches')
    Check ($json.RunnerSha256 -ceq (Get-FileHash -LiteralPath $runner -Algorithm SHA256).Hash) ($label+' exact runner')
    if($reason -like 'TIMEOUT*' -or $reason -like 'OUTPUT_LIMIT*'){
        Check ($json.NotChecked -eq 11 -and $json.Suites[1].Reason -ceq 'PREVIOUS_RUN_UNRESOLVED') ($label+' no further scheduling')
        Check ((Get-Item -LiteralPath (Join-Path $report ($names[0]+'.stdout.log'))).Length -le 2097152) ($label+' stdout cap')
        Check ((Get-Item -LiteralPath (Join-Path $report ($names[0]+'.stderr.log'))).Length -le 2097152) ($label+' stderr cap')
    }
    Write-Output ('PASS '+$label)
}
$oldTemp=$env:TEMP;$oldTmp=$env:TMP
$completed=$false
try{
 $isolatedTemp=Join-Path $fixture 'isolated-temp'
 [void][IO.Directory]::CreateDirectory($isolatedTemp)
 $env:TEMP=$isolatedTemp;$env:TMP=$isolatedTemp
    Copy-Item -LiteralPath $runner -Destination (Join-Path $scripts 'Invoke-RdcTests.ps1')
    Copy-Item -LiteralPath (Join-Path $root 'Scripts\rc1-test-log-retention.ps1') -Destination $scripts
    & git -C $fixture init --quiet
    if($LASTEXITCODE -ne 0){throw 'FIXTURE_INIT'}
    & git -C $fixture -c user.name=RdcFixture -c user.email=fixture@example.invalid -c commit.gpgsign=false commit --quiet --allow-empty -m fixture
    if($LASTEXITCODE -ne 0){throw 'FIXTURE_COMMIT'}
    Set-Fixture "Write-Output 'RC1_OWNER_BOUNDARY_PASS=1 FAIL=0'; exit 0"
    Run-Case 'valid eleven suites' PASS 0 VERIFIED_COMPLETION

    # Derive the inert fixture filenames from literal declarations, not by
    # executing a project test. Independently assert the approved plan size,
    # grouping, Fast prefix and mandatory last recovery gate.
    $rows=@([regex]::Matches([IO.File]::ReadAllText($runner),"@\{Name='(Test-[A-Za-z0-9_-]+\.ps1)';Marker='([A-Z0-9_]+)';Group='([A-Za-z]+)';Timeout=\d+\}"))
    Check ($rows.Count -eq 60) 'reviewed Full plan size'
    $fullNames=@($rows|ForEach-Object{$_.Groups[1].Value})
    Check (@($fullNames|Select-Object -Unique).Count -eq 60 -and ($fullNames[0..10] -join '|') -ceq ($names -join '|')) 'no duplicate names and Fast prefix retained'
    Check ($fullNames[-1] -ceq 'Test-V16FreshIntentRecovery.ps1') 'required recovery gate present'
    foreach($row in $rows){
      $name=$row.Groups[1].Value;$marker=$row.Groups[2].Value
      [IO.File]::WriteAllText((Join-Path $tests $name),("Write-Output '"+$marker+"_PASS=1 FAIL=0'; exit 0"))
    }
    $exe=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $raw=& $exe -NoProfile -NonInteractive -File (Join-Path $scripts 'Invoke-RdcTests.ps1') -Profile Full -MaxSuiteSeconds 10
    $code=$LASTEXITCODE
    $full=($raw -join [Environment]::NewLine)|ConvertFrom-Json
    Check ($code -eq 0 -and $full.Overall -ceq 'PASS' -and $full.Passed -eq 60 -and $full.PlannedSuites -eq 60 -and !$full.Failed -and !$full.NotChecked) 'Full runs all required fixture suites'
    Check (($full.Suites.Suite -join '|') -ceq ($fullNames -join '|')) 'Full exact order'
    Check ($full.Scope -ceq 'SOURCE_AND_ISOLATED_FIXTURES' -and !$full.ReleaseQualified -and $full.DeferredReleaseGates.Count -eq 7 -and @($full.DeferredReleaseGates|Where-Object Status -ne 'NOT CHECKED').Count -eq 0) 'Full never claims release or deferred gate qualification'
    Check ($full.Suites[-1].Group -ceq 'ReleaseSource') 'group metadata'
    # Ensure a late missing required suite cannot produce a passing Full.
    [IO.File]::Delete((Join-Path $tests $fullNames[-1]))
    $raw=& $exe -NoProfile -NonInteractive -File (Join-Path $scripts 'Invoke-RdcTests.ps1') -Profile Full -MaxSuiteSeconds 10
    $code=$LASTEXITCODE
    $partial=($raw -join [Environment]::NewLine)|ConvertFrom-Json
    Check ($code -eq 2 -and $partial.Overall -ceq 'NOT CHECKED' -and $partial.Passed -eq 59 -and $partial.NotChecked -eq 1 -and $partial.Suites[-1].Reason -ceq 'MISSING_TEST') 'late missing Full suite fails closed'
    Write-Output 'PASS Full profile and mandatory late gate'

    Run-Case 'Release without explicit inputs' 'NOT CHECKED' 2 RELEASE_INPUTS_REQUIRED 90 Release
    Set-Fixture "Write-Output 'RC1_OWNER_BOUNDARY_PASS=1 FAIL=0'; exit 7"
    Run-Case 'nonzero child exit' FAIL 1 CHILD_ERROR
    Set-Fixture "[Console]::Error.WriteLine('fixture stderr'); Write-Output 'RC1_OWNER_BOUNDARY_PASS=1 FAIL=0'; exit 0"
    Run-Case 'unexpected stderr' FAIL 1 CHILD_ERROR
    Set-Fixture "Write-Output 'PASS fixture'; exit 0"
    Run-Case 'missing completion marker' FAIL 1 COMPLETION_CONTRACT
    Set-Fixture "Write-Output 'RC1_OWNER_BOUNDARY_PASS=1 FAIL=0'; Write-Output 'RC1_OWNER_BOUNDARY_PASS=1 FAIL=0'; exit 0"
    Run-Case 'duplicate marker' FAIL 1 COMPLETION_CONTRACT
    Set-Fixture "Write-Output 'FAIL fixture'; Write-Output 'RC1_OWNER_BOUNDARY_PASS=1 FAIL=0'; exit 0"
    Run-Case 'explicit failure despite exit zero' FAIL 1 COMPLETION_CONTRACT
    Set-Fixture "Write-Output 'NOT CHECKED fixture'; Write-Output 'RC1_OWNER_BOUNDARY_PASS=1 FAIL=0'; exit 0"
    Run-Case 'explicit unchecked despite exit zero' FAIL 1 COMPLETION_CONTRACT
    Set-Fixture "Write-Output 'RC1_OWNER_BOUNDARY_PASS=0 FAIL=0'; exit 0"
    Run-Case 'zero assertions' FAIL 1 COMPLETION_CONTRACT
    Set-Fixture "exit 0"
    Remove-Item -LiteralPath (Join-Path $tests $names[0])
    Run-Case 'missing suite' 'NOT CHECKED' 2 MISSING_TEST
    Set-Fixture "Start-Sleep -Seconds 3; exit 0"
    Run-Case 'finite synthetic timeout' 'NOT CHECKED' 2 'TIMEOUT_PID_*' 1
    # The synthetic child terminates by itself; no forced stop.
    Start-Sleep -Seconds 4
    Set-Fixture "[Console]::Out.Write(('x'*2200000)); exit 0"
    Run-Case 'stdout hard cap' 'NOT CHECKED' 2 'OUTPUT_LIMIT_PID_*'
    Set-Fixture "[Console]::Error.Write(('x'*2200000)); exit 0"
    Run-Case 'stderr hard cap' 'NOT CHECKED' 2 'OUTPUT_LIMIT_PID_*'
    Start-Sleep -Seconds 1
    $completed=$true
    Write-Output ('RDC_TEST_RUNNER_SELFTEST_PASS='+$pass+' FAIL=0')
}finally{
 $env:TEMP=$oldTemp;$env:TMP=$oldTmp
    # On success remove only this GUID-named fixture and its synthetic reports.
    if($completed -and [IO.Directory]::Exists($fixture)){Remove-Item -LiteralPath $fixture -Recurse -Force}
}
