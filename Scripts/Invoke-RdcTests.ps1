# NEXT-R09 phase 1: explicit, reviewed Fast profile. Development only.
# Full/Release are deliberately fail-closed until inventory and gates are reviewed.
[CmdletBinding()]
param([ValidateSet('Fast','Full','Release')][string]$Profile='Fast',
      [ValidateRange(1,90)][int]$MaxSuiteSeconds=90)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$tests=Join-Path $root 'Tests'
$runId=[Guid]::NewGuid().ToString('N')
$reportDir=Join-Path ([IO.Path]::GetTempPath()) ('RdcRelayTestRunner\'+$runId)
[void][IO.Directory]::CreateDirectory($reportDir)
$utf8=New-Object Text.UTF8Encoding($false)
$results=New-Object 'System.Collections.Generic.List[object]'
$clock=[Diagnostics.Stopwatch]::StartNew()
$head='UNKNOWN';$dirty=$true
try {
    $head=(& git -C $root rev-parse HEAD).Trim()
    if($LASTEXITCODE -ne 0 -or $head -notmatch '^[a-f0-9]{40}$'){throw 'HEAD_UNKNOWN'}
    $changes=@(& git -C $root status --porcelain --untracked-files=normal)
    if($LASTEXITCODE -ne 0){throw 'STATUS_UNKNOWN'}
    $dirty=($changes.Count -gt 0)
} catch {
    $head='UNKNOWN'
}
# Completion marker is a contract, not a count of printed PASS lines.
# Every entry is fixed in source; no wildcard or arbitrary external scripts.
$plan=@(
    @{Name='Test-V16OwnerBoundaryStatic.ps1';Marker='RC1_OWNER_BOUNDARY';Timeout=60},
    @{Name='Test-V16OwnerRemoteState.ps1';Marker='RC1_OWNER_REMOTE_STATE';Timeout=90},
    @{Name='Test-V160LatestContract.ps1';Marker='RDC_LATEST_CONTRACT';Timeout=90},
    @{Name='Test-V16OwnerLiveActivity.ps1';Marker='RC1_LIVE_ACTIVITY';Timeout=90},
    @{Name='Test-V16OwnerToolJournal.ps1';Marker='RC1_OWNER_TOOL_JOURNAL';Timeout=90}
)
function Add-Result($name,$status,$reason,$exitCode,$seconds,$checks){
    $results.Add([pscustomobject]@{
        Suite=$name;Status=$status;Reason=$reason;ExitCode=$exitCode
        Seconds=[Math]::Round($seconds,2);Checks=$checks
    })
}
$halt=$false
if($Profile -ne 'Fast'){
    Add-Result $Profile 'NOT CHECKED' 'PROFILE_NOT_QUALIFIED' $null 0 $null
} elseif($head -eq 'UNKNOWN'){
    Add-Result 'SourceIdentity' 'NOT CHECKED' 'GIT_IDENTITY_UNAVAILABLE' $null 0 $null
} else {
    $exe=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    foreach($suite in $plan){
        $name=$suite.Name
        if($halt){Add-Result $name 'NOT CHECKED' 'PREVIOUS_RUN_UNRESOLVED' $null 0 $null;continue}
        $file=Join-Path $tests $name
        if(-not [IO.File]::Exists($file)){
            Add-Result $name 'NOT CHECKED' 'MISSING_TEST' $null 0 $null;continue
        }
        $stdout=Join-Path $reportDir ($name+'.stdout.log')
        $stderr=Join-Path $reportDir ($name+'.stderr.log')
        $sw=[Diagnostics.Stopwatch]::StartNew()
        $p=$null;$outStream=$null;$errStream=$null;$started=$false
        try {
            # Direct Process.Start holds the actual child handle, including quick exits.
            # No execution-policy change, elevation, product launch or network probe.
            $psi=New-Object Diagnostics.ProcessStartInfo
            $psi.FileName=$exe
            $psi.Arguments='-NoProfile -NonInteractive -File "'+$file+'"'
            $psi.WorkingDirectory=$tests
            $psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
            $psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
            $p=New-Object Diagnostics.Process
            $p.StartInfo=$psi
            $outStream=[IO.File]::Open($stdout,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read)
            $errStream=[IO.File]::Open($stderr,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read)
            $started=$p.Start()
            if(-not $started){throw 'PROCESS_START_FAILED'}
            # Read bounded chunks ourselves, not an unbounded CopyToAsync.
            # At most 2 MiB per stream is ever persisted, including on timeout.
            $limit=2097152
            $streams=@(
                @{Input=$p.StandardOutput.BaseStream;Output=$outStream;Buffer=(New-Object byte[] 16384);Pending=$null;Done=$false;Bytes=0},
                @{Input=$p.StandardError.BaseStream;Output=$errStream;Buffer=(New-Object byte[] 16384);Pending=$null;Done=$false;Bytes=0}
            )
            foreach($stream in $streams){
                $stream.Pending=$stream.Input.ReadAsync($stream.Buffer,0,$stream.Buffer.Length)
            }
            $reason=''
            $exitObserved=$null
            $deadline=[Math]::Min($suite.Timeout,$MaxSuiteSeconds)
            while($true){
                foreach($stream in $streams){
                    if($stream.Done -or -not $stream.Pending.IsCompleted){continue}
                    $n=$stream.Pending.GetAwaiter().GetResult()
                    if($n -eq 0){$stream.Done=$true;continue}
                    $take=[Math]::Min($n,$limit-$stream.Bytes)
                    if($take -gt 0){
                        $stream.Output.Write($stream.Buffer,0,$take)
                        $stream.Bytes+=$take
                    }
                    if($take -lt $n){$reason='OUTPUT_LIMIT';break}
                    $stream.Pending=$stream.Input.ReadAsync($stream.Buffer,0,$stream.Buffer.Length)
                }
                if($reason){break}
                if($p.HasExited){
                    if($null -eq $exitObserved){$exitObserved=$sw.Elapsed.TotalSeconds}
                    if($streams[0].Done -and $streams[1].Done){break}
                    if($sw.Elapsed.TotalSeconds-$exitObserved -ge 2){$reason='OUTPUT_DRAIN_TIMEOUT';break}
                }
                if($sw.Elapsed.TotalSeconds -ge $deadline){$reason='TIMEOUT';break}
                Start-Sleep -Milliseconds 10
            }
            if($reason){
                # Never kill an unknown tree or continue alongside an unresolved test.
                Add-Result $name 'NOT CHECKED' ($reason+'_PID_'+$p.Id) $null $sw.Elapsed.TotalSeconds $null
                $halt=$true
                continue
            }
            $code=$p.ExitCode
            $outStream.Dispose();$outStream=$null
            $errStream.Dispose();$errStream=$null
            if($code -ne 0 -or (Get-Item -LiteralPath $stderr).Length -ne 0){
                Add-Result $name 'FAIL' 'CHILD_ERROR' $code $sw.Elapsed.TotalSeconds $null;continue
            }
            $output=[IO.File]::ReadAllText($stdout)
            $pattern='(?m)^'+[regex]::Escape($suite.Marker)+'_PASS=([0-9]+)(?: FAIL=0)?\s*$'
            $matchesFound=[regex]::Matches($output,$pattern)
            if($matchesFound.Count -ne 1 -or $output -match '(?m)^(?:FAIL|NOT CHECKED)(?:\s|=)' -or [int]$matchesFound[0].Groups[1].Value -le 0){
                Add-Result $name 'FAIL' 'COMPLETION_CONTRACT' $code $sw.Elapsed.TotalSeconds $null;continue
            }
            Add-Result $name 'PASS' 'VERIFIED_COMPLETION' $code $sw.Elapsed.TotalSeconds ([int]$matchesFound[0].Groups[1].Value)
        } catch {
            Add-Result $name 'NOT CHECKED' 'RUNNER_EXCEPTION' $null $sw.Elapsed.TotalSeconds $null
            if($started){$halt=$true}
        } finally {
            if($started){$p.StandardOutput.Dispose();$p.StandardError.Dispose()}
            if($outStream){$outStream.Dispose()}
            if($errStream){$errStream.Dispose()}
            if($p){$p.Dispose()}
        }
    }
}
$passed=@($results|Where-Object Status -eq 'PASS').Count
$failed=@($results|Where-Object Status -eq 'FAIL').Count
$unchecked=@($results|Where-Object Status -eq 'NOT CHECKED').Count
$overall=if($failed){'FAIL'}elseif($unchecked -or $passed -ne $plan.Count){'NOT CHECKED'}else{'PASS'}
$summary=[pscustomobject]@{
    Schema=1;RunId=$runId;Profile=$Profile;Head=$head;Dirty=$dirty
    RunnerSha256=(Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256).Hash
    MaxSuiteSeconds=$MaxSuiteSeconds
    Overall=$overall;ReleaseQualified=$false
    Passed=$passed;Failed=$failed;NotChecked=$unchecked
    Seconds=[Math]::Round($clock.Elapsed.TotalSeconds,2);Suites=@($results.ToArray())
}
[IO.File]::WriteAllText((Join-Path $reportDir 'summary.json'),($summary|ConvertTo-Json -Depth 5),$utf8)
$summary|ConvertTo-Json -Depth 5 -Compress
if($overall -eq 'PASS'){exit 0}
if($overall -eq 'FAIL'){exit 1}
exit 2
