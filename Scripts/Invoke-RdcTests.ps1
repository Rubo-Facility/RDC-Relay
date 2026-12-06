# NEXT-R09: Fast, Full and automatic public Release artifact checks.
# Release never authorizes publication; deferred acceptance gates remain explicit.
[CmdletBinding()]
param([ValidateSet('Fast','Full','Release')][string]$Profile='Fast',
      [ValidateRange(1,90)][int]$MaxSuiteSeconds=90,
      [string]$Package='', [string]$Portable='', [string]$ExpectedVersion='',
      [string]$ExpectedSetupSha256='', [string]$ExpectedPortableSha256='',
      [string]$ExpectedSourceHead='', [switch]$PreserveEvidence)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$tests=Join-Path $root 'Tests'
$runId=[Guid]::NewGuid().ToString('N')
$reportRoot=Join-Path ([IO.Path]::GetTempPath()) 'RdcRelayTestRunner'
[void][IO.Directory]::CreateDirectory($reportRoot)
. (Join-Path $PSScriptRoot 'rc1-test-log-retention.ps1')
Assert-RdcRetentionDirectory $reportRoot
$retention=Invoke-RdcTestLogRetention -Root $reportRoot
$reportDir=Join-Path $reportRoot $runId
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
$fastPlan=@(
    @{Name='Test-V16OwnerBoundaryStatic.ps1';Marker='RC1_OWNER_BOUNDARY';Group='Fast';Timeout=60},
    @{Name='Test-V16OwnerRemoteState.ps1';Marker='RC1_OWNER_REMOTE_STATE';Group='Fast';Timeout=90},
    @{Name='Test-V160LatestContract.ps1';Marker='RDC_LATEST_CONTRACT';Group='Fast';Timeout=90},
    @{Name='Test-V16OwnerLiveActivity.ps1';Marker='RC1_LIVE_ACTIVITY';Group='Fast';Timeout=90},
    @{Name='Test-V16OwnerToolJournal.ps1';Marker='RC1_OWNER_TOOL_JOURNAL';Group='Fast';Timeout=90},
    @{Name='Test-V162PowerWindow.ps1';Marker='RDC_POWER_WINDOW';Group='Fast';Timeout=30},
    @{Name='Test-V162PowerEvidence.ps1';Marker='RDC_POWER_EVIDENCE';Group='Fast';Timeout=30},
    @{Name='Test-V162PowerProvenance.ps1';Marker='RDC_POWER_PROVENANCE';Group='Fast';Timeout=30},
    @{Name='Test-V162PowerHostIntegration.ps1';Marker='RDC_POWER_HOST_INTEGRATION';Group='Fast';Timeout=30},
    @{Name='Test-V162NoticePolicy.ps1';Marker='RDC_NOTICE_POLICY';Group='Fast';Timeout=30},
    @{Name='Test-V162TrayProcedural.ps1';Marker='RDC_TRAY_PROCEDURAL';Group='Fast';Timeout=30}
)
$fullPlan=@($fastPlan)+@(
    @{Name='Test-V16ReadyLossFailClosed.ps1';Marker='RC1_READY_LOSS_FAIL_CLOSED';Group='Core';Timeout=30},
    @{Name='Test-V16CrashRecoveryPolicy.ps1';Marker='RDC_CRASH_RECOVERY';Group='Core';Timeout=30},
    @{Name='Test-V16R2ReadinessProof.ps1';Marker='RC1_R2_READINESS_PROOF';Group='Core';Timeout=30},
    @{Name='Test-V16HostCapturedSessions.ps1';Marker='RDC_HOST_LOG';Group='Core';Timeout=45},
    @{Name='Test-V16R3ObserverBufferedLines.ps1';Marker='RC1_R3_BUFFERED_LINES';Group='Core';Timeout=30},
    @{Name='Test-V16R3ObserverStreamAfterFailure.ps1';Marker='RC1_R3_PARTIAL_STREAM';Group='Core';Timeout=30},
    @{Name='Test-V16Utf8StreamIntegrity.ps1';Marker='RC1_UTF8_STREAM';Group='Core';Timeout=30},
    @{Name='Test-V16RawLogParts.ps1';Marker='RDC_RAW_LOG_PARTS';Group='Core';Timeout=30},
    @{Name='Test-V16RawLogPumpFailures.ps1';Marker='RDC_LOG_PUMP';Group='Core';Timeout=30},
    @{Name='Test-V16RawLogSessions.ps1';Marker='RDC_LOG_SESSIONS';Group='Core';Timeout=30},
    @{Name='Test-V16OwnerGuiRemoteRevision.ps1';Marker='RC1_OWNER_GUI_REVISION';Group='Core';Timeout=30},
    @{Name='Test-V16OwnerWireContract.ps1';Marker='RDC_OWNER_WIRE_CONTRACT';Group='Ownership';Timeout=30},
    @{Name='Test-V16TicketRecovery.ps1';Marker='RC1_TICKET_TEST';Group='Ownership';Timeout=30},
    @{Name='Test-V16OwnerTreeStop.ps1';Marker='RC1_G7_TREE';Group='Ownership';Timeout=30},
    @{Name='Test-V16OwnerContract.ps1';Marker='V16_OWNER_CONTRACT';Group='Ownership';Timeout=30},
    @{Name='Test-V16ManagedGuiStartupContract.ps1';Marker='RC1_MANAGED_STARTUP_CONTRACT';Group='Ownership';Timeout=30},
    @{Name='Test-V16AutoConnectPreference.ps1';Marker='RDC_AUTOCONNECT';Group='Ownership';Timeout=30},
    @{Name='Test-V16ObservedRemote.ps1';Marker='RC1_OBSERVED_REMOTE';Group='Ownership';Timeout=30},
    @{Name='Test-V16QuotaOAuthPoll.ps1';Marker='RC1_QUOTA_OAUTH';Group='Ownership';Timeout=30},
    @{Name='Test-V16NodePrerequisite.ps1';Marker='RDC_NODE_PREREQUISITE';Group='Prerequisites';Timeout=30},
    @{Name='Test-V161PrerequisiteDiagnostics.ps1';Marker='RDC_V161_PREREQUISITE_DIAGNOSTICS';Group='Prerequisites';Timeout=30},
    @{Name='Test-V16OwnerRawLog.ps1';Marker='RDC_OWNER_RAW_LOG';Group='Prerequisites';Timeout=30},
    @{Name='Test-V16ThirdPartyNotices.ps1';Marker='RC1_THIRD_PARTY_NOTICES';Group='Prerequisites';Timeout=30},
    @{Name='Test-V16OwnerLanguage.ps1';Marker='RC1_OWNER_LANGUAGE';Group='Locale';Timeout=30},
    @{Name='Test-V16OwnerJournalLanguage.ps1';Marker='RC1_OWNER_JOURNAL_LANGUAGE';Group='Locale';Timeout=30},
    @{Name='Test-V16OwnerAccountFooterLanguage.ps1';Marker='RC1_OWNER_ACCOUNT_FOOTER';Group='Locale';Timeout=30},
    @{Name='Test-V16OwnerDialogLanguage.ps1';Marker='RC1_OWNER_DIALOG_LANGUAGE';Group='Locale';Timeout=30},
    @{Name='Test-V16OwnerHeaderStatusRu.ps1';Marker='RC1_OWNER_HEADER_STATUS';Group='Locale';Timeout=30},
    @{Name='Test-V16OwnerCompactJournal.ps1';Marker='RC1_COMPACT_JOURNAL';Group='Locale';Timeout=30},
    @{Name='Test-V16OwnerIdentityHeader.ps1';Marker='RC1_OWNER_IDENTITY';Group='Locale';Timeout=30},
    @{Name='Test-V16OwnerAdaptiveJournal.ps1';Marker='RC1_ADAPTIVE_JOURNAL';Group='Layout';Timeout=30},
    @{Name='Test-V16ActivityPaneMinimum.ps1';Marker='RC1_ACTIVITY_MINIMUM';Group='Layout';Timeout=30},
    @{Name='Test-V16OwnerWindowMinimumContract.ps1';Marker='RC1_OWNER_WINDOW_MINIMUM';Group='Layout';Timeout=30},
    @{Name='Test-V160ScrollbarCapsule.ps1';Marker='RDC_SCROLLBAR_CAPSULE';Group='Layout';Timeout=30},
    @{Name='Test-V160HeaderViewport.ps1';Marker='RDC_HEADER_VIEWPORT';Group='Layout';Timeout=30},
    @{Name='Test-V16DividerPalette.ps1';Marker='RDC_DIVIDER_PALETTE';Group='Layout';Timeout=30},
    @{Name='Test-V16UpdateNoticeGeometry.ps1';Marker='RDC_UPDATE_NOTICE_GEOMETRY';Group='Layout';Timeout=30},
    @{Name='Test-V16GpuSoftwareFallback.ps1';Marker='RDC_SOFTWARE_DIVIDER';Group='Layout';Timeout=30},
    @{Name='Test-V16OwnerStatusCapsule.ps1';Marker='RC1_STATUS_CAPSULE';Group='Rendering';Timeout=30},
    @{Name='Test-V16FullOriginalStartupHeader.ps1';Marker='FULL_ORIGINAL_HEADER';Group='Rendering';Timeout=30},
    @{Name='Test-V160Wordmark.ps1';Marker='RDC_WORDMARK';Group='Rendering';Timeout=30},
    @{Name='Test-V16OwnerEmojiPalette.ps1';Marker='RC1_OWNER_EMOJI_PALETTE';Group='Rendering';Timeout=30},
    @{Name='Test-V16OwnerEmojiFont.ps1';Marker='RC1_OWNER_EMOJI_FONT';Group='Rendering';Timeout=30},
    @{Name='Test-V16AccountButtonCentering.ps1';Marker='RC1_ACCOUNT_BUTTON_GROUP_CENTER';Group='Rendering';Timeout=30},
    @{Name='Test-V16NumericUpdateContract.ps1';Marker='RDC_NUMERIC_UPDATE_CONTRACT';Group='ReleaseSource';Timeout=30},
    @{Name='Test-RdcSetupIdentity.ps1';Marker='RDC_SETUP_IDENTITY';Group='ReleaseSource';Timeout=30},
    @{Name='Test-RdcPublicArtifactIntegrity.ps1';Marker='RDC_PUBLIC_ARTIFACT_SELFTEST';Group='ReleaseSource';Timeout=30},
    @{Name='Test-V16LegacyReleaseBuilderGate.ps1';Marker='RDC_LEGACY_RELEASE_BUILDER_GATE';Group='ReleaseSource';Timeout=30},
    @{Name='Test-V16FreshIntentRecovery.ps1';Marker='RDC_FRESH_INTENT_RECOVERY';Group='ReleaseSource';Timeout=30}
)
$releasePlan=@($fullPlan)+@(
    @{Name='Test-V16PublicArtifactIntegrity.ps1';Marker='RDC_PUBLIC_ARTIFACT_INTEGRITY';Group='Artifact';Timeout=60;Arguments='Artifact'},
    @{Name='Test-V16QualificationPackage.ps1';Marker='RDC_V16_QUALIFICATION';Group='Artifact';Timeout=60;Arguments='Public'},
    @{Name='Test-V16FullHostUpdate.ps1';Marker='RDC_FULL_HOST_UPDATE';Group='Artifact';Timeout=60;Arguments='Artifact'},
    @{Name='Test-V16ReviewR2006.ps1';Marker='RDC_R2_006';Group='Artifact';Timeout=60;Arguments='Artifact'},
    @{Name='Test-V16AppIconV04.ps1';Marker='RC1_APP_ICON_V04';Group='Artifact';Timeout=60;Arguments='Icon'}
)
$plan=switch($Profile){'Full'{$fullPlan} 'Release'{$releasePlan} default{$fastPlan}}
$artifactArgs='';$iconArgs='';$admissionReason='';$artifactIdentity=$null
# No arbitrary command-line arguments from the caller. All paths are explicit
# local absolute paths and must not contain quoting/control characters.
function LocalArtifactPath([string]$value){
 if($value -cnotmatch '\A[A-Za-z]:\\' -or $value -match '["\x00-\x1f]'){throw 'RELEASE_PATH_ARGUMENT'}
 $p=[IO.Path]::GetFullPath($value).TrimEnd('\')
 if($p.Length -le 3){throw 'RELEASE_PATH_ARGUMENT'}
 return $p
}
function QuoteArtifactArgument([string]$value){
 if($value -match '["\x00-\x1f]' -or $value.EndsWith('\')){throw 'RELEASE_QUOTE_ARGUMENT'}
 return '"'+$value+'"'
}
if($Profile -eq 'Release'){
 if(!$Package -or !$Portable -or !$ExpectedVersion -or !$ExpectedSetupSha256 -or !$ExpectedPortableSha256 -or !$ExpectedSourceHead){
  $admissionReason='RELEASE_INPUTS_REQUIRED'
 }elseif($ExpectedSourceHead -cnotmatch '\A[a-fA-F0-9]{40}\z' -or $ExpectedVersion -cnotmatch '\A(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\z' -or
    $ExpectedSetupSha256 -cnotmatch '\A[a-fA-F0-9]{64}\z' -or $ExpectedPortableSha256 -cnotmatch '\A[a-fA-F0-9]{64}\z'){
  $admissionReason='RELEASE_INPUTS_INVALID'
 }elseif($head -eq 'UNKNOWN' -or $head -cne $ExpectedSourceHead.ToLowerInvariant()){
  $admissionReason='RELEASE_SOURCE_HEAD_MISMATCH'
 }elseif($dirty){
  $admissionReason='RELEASE_REQUIRES_CLEAN_TREE'
 }else{
  try{
   if([version]$ExpectedVersion -lt [version]'1.6.0'){throw 'RELEASE_VERSION_ARGUMENT'}
   $Package=LocalArtifactPath $Package;$Portable=LocalArtifactPath $Portable
   if([IO.Path]::GetFileName($Package) -cne 'package' -or
      [IO.Path]::GetFileName($Portable) -cne ('RDC.Relay.v'+$ExpectedVersion+'.Portable.zip') -or
      [IO.Path]::GetDirectoryName($Package) -ine [IO.Path]::GetDirectoryName($Portable)){throw 'RELEASE_STAGE_LAYOUT'}
   $setup=Join-Path $Package ('RDC.Relay.Setup.v'+$ExpectedVersion+'.exe')
   $launcher=Join-Path $Package 'RDC Relay.exe'
   if(![IO.Directory]::Exists($Package) -or ![IO.File]::Exists($setup) -or ![IO.File]::Exists($Portable)){throw 'RELEASE_ARTIFACTS_MISSING'}
   $artifactArgs=' -Package '+(QuoteArtifactArgument $Package)+' -Portable '+(QuoteArtifactArgument $Portable)+' -ExpectedVersion '+$ExpectedVersion+
    ' -ExpectedSetupSha256 '+$ExpectedSetupSha256.ToUpperInvariant()+' -ExpectedPortableSha256 '+$ExpectedPortableSha256.ToUpperInvariant()
   $iconArgs=' -SetupPath '+(QuoteArtifactArgument $setup)+' -LauncherPath '+(QuoteArtifactArgument $launcher)
   $artifactIdentity=[pscustomobject]@{ExpectedSourceHead=$ExpectedSourceHead.ToLowerInvariant();Version=$ExpectedVersion;SetupSha256=$ExpectedSetupSha256.ToUpperInvariant();PortableSha256=$ExpectedPortableSha256.ToUpperInvariant()}
  }catch{$admissionReason='RELEASE_ARTIFACT_INPUT_REFUSED'}
 }
}
$deferred=@(
 'ExactPublicSetupAndPortable',
 'CompiledInstallerMaintenanceAndRollback',
 'IsolatedOSProcessIPCRegistryAndStartup',
 'InteractiveDesktopModalFocusAndTray',
 'PhysicalGPUAndMixedMonitorDPI',
 'RealRemoteTransportSleepResumeAndReboot',
 'IndependentReviewAndOwnerReleaseAcceptance'
)
# A Full PASS means all required source/isolated-fixture suites in this
# explicit plan passed. It is not OS, artifact or release qualification.
$planNames=New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
$planMarkers=New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
foreach($entry in $plan){
 if($entry.Name -cnotmatch '\ATest-[A-Za-z0-9_-]+\.ps1\z' -or $entry.Marker -cnotmatch '\A[A-Z0-9_]+\z' -or
    !$planNames.Add($entry.Name) -or !$planMarkers.Add($entry.Marker)){throw 'INVALID_OR_DUPLICATE_PLAN_ENTRY'}
}

function Add-Result($name,$status,$reason,$exitCode,$seconds,$checks){
    $results.Add([pscustomobject]@{
        Suite=$name;Group=$(if($suite -and $suite.Name -ceq $name){$suite.Group}else{'Runner'});Status=$status;Reason=$reason;ExitCode=$exitCode
        Seconds=[Math]::Round($seconds,2);Checks=$checks
    })
}
$halt=$false
if($Profile -eq 'Release' -and $admissionReason){
    Add-Result 'ReleaseAdmission' 'NOT CHECKED' $admissionReason $null 0 $null
    foreach($suite in $plan){Add-Result $suite.Name 'NOT CHECKED' 'RELEASE_ADMISSION_BLOCKED' $null 0 $null}
} elseif($head -eq 'UNKNOWN'){
    Add-Result 'SourceIdentity' 'NOT CHECKED' 'GIT_IDENTITY_UNAVAILABLE' $null 0 $null
} else {
    $exe=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    foreach($suite in $plan){
        $name=$suite.Name
        if($halt){Add-Result $name 'NOT CHECKED' 'PREVIOUS_RUN_UNRESOLVED' $null 0 $null;continue}
        if($suite.Group -eq 'Artifact' -and @($results|Where-Object Status -ne 'PASS').Count){
            Add-Result $name 'NOT CHECKED' 'PRIOR_REQUIRED_GATE_NOT_PASSED' $null 0 $null;continue
        }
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
            switch($suite.Arguments){
                'Artifact'{$psi.Arguments+=$artifactArgs}
                'Public'{$psi.Arguments+=$artifactArgs+' -PublicPreflight'}
                'Icon'{$psi.Arguments+=$iconArgs}
            }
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
# Release evidence must not be attributed to a changed checkout.
if($Profile -eq 'Release' -and !$admissionReason){
    try{
        $afterHead=(& git -C $root rev-parse HEAD).Trim()
        if($LASTEXITCODE -ne 0 -or $afterHead -cne $head){throw 'SOURCE_CHANGED'}
        $afterChanges=@(& git -C $root status --porcelain --untracked-files=normal)
        if($LASTEXITCODE -ne 0 -or $afterChanges.Count){throw 'SOURCE_CHANGED'}
    }catch{Add-Result 'ReleaseSourceIdentity' 'NOT CHECKED' 'RELEASE_SOURCE_CHANGED' $null 0 $null}
}
$passed=@($results|Where-Object Status -eq 'PASS').Count
$failed=@($results|Where-Object Status -eq 'FAIL').Count
$unchecked=@($results|Where-Object Status -eq 'NOT CHECKED').Count
$overall=if($failed){'FAIL'}elseif($unchecked -or $passed -ne $plan.Count){'NOT CHECKED'}else{'PASS'}
$automaticOverall=$overall
# A successful automated Release run is still NOT CHECKED as an overall
# release until independent OS/manual acceptance exists. No bypass switch.
if($Profile -eq 'Release'){
    if($overall -eq 'PASS'){$overall='NOT CHECKED'}
    $deferred=@(
      'CompiledMaintenancePairAndBoundedLoopback',
      'InstalledMaintenanceAndRollback',
      'IsolatedOSProcessIPCRegistryAndStartup',
      'InteractiveDesktopModalFocusAndTray',
      'PhysicalGPUAndMixedMonitorDPI',
      'RealRemoteTransportSleepResumeAndReboot',
      'IndependentReviewAndOwnerReleaseAcceptance'
    )
}
$summary=[pscustomobject]@{
    Schema=3;RunId=$runId;Profile=$Profile;Head=$head;Dirty=$dirty;Retention=$retention;RetentionProtected=([bool]$PreserveEvidence -or $Profile -eq 'Release')
    Scope=$(if($Profile -eq 'Release'){'SOURCE_AND_EXACT_PUBLIC_ARTIFACTS'}else{'SOURCE_AND_ISOLATED_FIXTURES'});PlannedSuites=$plan.Count
    AutomaticOverall=$automaticOverall;ArtifactIdentity=$artifactIdentity
    DeferredReleaseGates=@($deferred|ForEach-Object{[pscustomobject]@{Gate=$_;Status='NOT CHECKED'}})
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
