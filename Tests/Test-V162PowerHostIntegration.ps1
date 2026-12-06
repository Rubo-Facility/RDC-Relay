# Exercise the real Host state/decoder/observer paths without constructing a
# live Host, opening a provider connection, or launching any process.
$ErrorActionPreference='Stop'
$src=Join-Path (Split-Path -Parent $PSScriptRoot) 'Source'
$files=@('RdcOwnerWire.cs','RdcOwnerProcess.cs','RdcOwnerTicketStore.cs','RdcOwnerRemoteState.cs','RdcOwnerManagedProcess.cs','RdcOwnerLogParts.cs','RdcOwnerStartup.cs','RdcUiLanguage.cs','RdcOwnerRuntime.cs')|ForEach-Object{Join-Path $src $_}
Add-Type -Path $files -ReferencedAssemblies @('System.Core.dll','System.Web.Extensions.dll','System.Security.dll','System.Windows.Forms.dll','System.Drawing.dll','System.Management.dll','System.dll')
. (Join-Path $src 'rc1-remote-observer.ps1')
. (Join-Path $src 'rc1-owner-gui.ps1')
$flags=[Reflection.BindingFlags]'Instance,NonPublic'
$n=0
function Check([bool]$ok,[string]$name){if(!$ok){throw ('FAIL '+$name)};$script:n++;'PASS '+$name}
function Put($obj,$name,$value){$obj.GetType().GetField($name,$script:flags).SetValue($obj,$value)}
function Get($obj,$name){$obj.GetType().GetField($name,$script:flags).GetValue($obj)}
function Invoke-Private($obj,$name,[object[]]$argsForCall){$obj.GetType().GetMethod($name,$script:flags).Invoke($obj,$argsForCall)}
function New-Fixture([bool]$observed){
 $r=[Runtime.Serialization.FormatterServices]::GetUninitializedObject([RdcOwnerRuntime])
 $s=New-Object RdcOwnerRemoteState
 Put $r 'gate' (New-Object object)
 Put $r 'remoteSupervisor' $s
 Put $r 'toolJournal' (New-Object RdcOwnerToolJournal)
 Put $r 'events' (New-Object 'System.Collections.Generic.List[System.Collections.Generic.Dictionary[string,object]]')
 Put $r 'managedLogStream' (New-Object RdcOwnerUtf8LogBuffer)
 Put $r 'managedBannerArt' (New-Object 'System.Collections.Generic.List[string]')
 Put $r 'managedStartupHeader' (New-Object 'System.Collections.Generic.List[string]')
 Put $r 'managedStartupComplete' $true
 Put $r 'managedBannerScanned' 100
 Put $r 'managedAuthFailure' ''
 Put $r 'managedAccount' 'fixture@example.invalid'
 Put $r 'managedDeviceId' 'fixture-device'
 Put $r 'managedQuotaIdleAccount' 'fixture@example.invalid'
 Put $r 'managedDeliveryRecoveryAccount' 'fixture@example.invalid'
 Put $r 'managedReadyEvidenceUtc' ([DateTime]::UtcNow)
 Put $r 'managedSessionRenewedUtc' ([DateTime]::UtcNow)
 if($observed){
  Put $r 'observedMode' $true
  $s.AttachObservedReadOnly(54321);$s.UpdateObservedReadOnly($true,'Ready','fixture')
 }else{
  Put $r 'managedMode' $true;Put $r 'managedState' 'Ready';Put $r 'managedDetail' 'fixture'
  $p=New-Object RdcOwnerManagedProcess;Put $p 'pid' 12345
  Put $r 'managedProcess' $p
  $s.EnableManaged();$s.ManagedStatus(12345,$true,'Ready','fixture')
 }
 return @{R=$r;S=$s}
}
function Boundary($r,[bool]$entering){[void](Invoke-Private $r 'QueuePowerBoundary' @($entering))}
function Feed($r,[string]$raw){$b=[Text.Encoding]::UTF8.GetBytes($raw);[void](Invoke-Private $r 'AcceptManagedBytes' @($b,$b.Length))}
$m=New-Fixture $false;$r=$m.R;$s=$m.S
$s.AddSyntheticLogLine('Remote tool started')
Put $r 'lastTrayQuotaAccount' 'fixture@example.invalid'
Put $r 'lastTrayRemainingPercent' ([int]94)
Put $r 'nextTrayQuotaCheckUtc' ([DateTime]::UtcNow.AddSeconds(15))
$recovery=New-Object RdcOwnerCrashRecovery;[void]$recovery.Schedule(0);[void]$recovery.Take(5);[void]$recovery.ObserveReady(6,$true)
Put $r 'managedRecovery' $recovery
Feed $r 'Desktop Commander Remote is con'
$notice=New-Object RdcOwnerNoticeActivation
$notice.Arm([RdcOwnerNoticeKind]::AuthorizationRequired,100)
Put $r 'noticeActivation' $notice
Boundary $r $true;Boundary $r $false
Check ($r.ObservedPowerBoundary -eq 4) 'coalesced suspend and wake retained'
Check (!$notice.TryTake([RdcOwnerNoticeKind]::AuthorizationRequired,101,$true,$true)) 'coalesced power transition invalidates prior notification click'
$deadline=[long](Get $r 'powerResumeNotBefore')
Check ((Invoke-Private $r 'PowerAutomaticLaunchDeferred' @([long]($deadline-1))) -and !(Invoke-Private $r 'PowerAutomaticLaunchDeferred' @($deadline))) 'automatic launches wait for monotonic wake grace'
$epoch=[long](Invoke-Private $r 'RequirePowerActionEpoch' @())
Check ($epoch -eq 4) 'explicit action allowed during wake grace'
Boundary $r $true;Boundary $r $false
$denied='';try{[void](Invoke-Private $r 'RequireUnchangedPowerAction' @($epoch))}catch{$denied=$_.Exception.GetBaseException().Message}
Check ($denied -ceq 'RC1_POWER_TRANSITION') 'coalesced boundary rejects in-flight action epoch'
# IPC may apply first; tray still has to clear its own cached presentation.
Check ((Invoke-Private $r 'ResetTrayPowerPresentation' @()) -and (Get $r 'lastTrayQuotaAccount') -ceq '' -and $null -eq (Get $r 'lastTrayRemainingPercent') -and (Get $r 'nextTrayQuotaCheckUtc') -eq [DateTime]::MinValue) 'serialized boundary invalidates independent tray cache'
Check (!(Invoke-Private $r 'ResetTrayPowerPresentation' @())) 'same applied boundary does not repaint tray twice'
Put $r 'exitRequested' $true # hard fixture guard: no actual startup route
$denied='';try{[void](Invoke-Private $r 'StartManagedRemoteCoreAtEpoch' @($epoch))}catch{$denied=$_.Exception.GetBaseException().Message}
Check ($denied -ceq 'RC1_POWER_TRANSITION') 'launch entry retains caller epoch instead of acquiring a newer one'
$denied='';try{[void](Invoke-Private $r 'StartManagedCaptureAtEpoch' @('invalid','invalid',$null,$null,$epoch))}catch{$denied=$_.Exception.GetBaseException().Message}
Check ($denied -ceq 'RC1_POWER_TRANSITION') 'capture entry rejects old caller epoch before path or Job access'
Put $r 'exitRequested' $false
Check ($s.Snapshot().state -ceq 'Reconnecting' -and $s.Snapshot().status -ceq [RdcOwnerRemoteState]::PowerUnconfirmedDetail) 'runtime revokes supervisor and managed readiness'
Check ((Get $r 'managedState') -ceq 'Reconnecting' -and (Get $r 'managedReadyEvidenceUtc') -eq [DateTime]::MinValue -and (Get $r 'managedSessionRenewedUtc') -eq [DateTime]::MinValue) 'private readiness and renewal revoked'
Check ((Get $r 'managedQuotaIdleAccount') -ceq '' -and (Get $r 'managedDeliveryRecoveryAccount') -ceq '' -and $r.QuotaManagedAccount -ceq '') 'quota eligibility and targeted recovery cleared'
Check ($s.Snapshot().toolActivity -ceq 'idle' -and $s.Snapshot().processPid -eq 12345 -and $s.Snapshot().canStop) 'activity reset without surrendering owned process'
Check ($recovery.Attempts -eq 1 -and !$recovery.ObserveReady(100,$true)) 'sustained Ready reset without resetting attempt budget'
$before=$s.Snapshot().logCursor
Feed $r ("nected"+[char]10+"Desktop Commander Remote is connected"+[char]10+"[DEBUG] Manual token refresh ok"+[char]10)
Check ($s.Snapshot().state -ceq 'Reconnecting' -and $s.Snapshot().logCursor -eq $before) 'actual managed parser rejects split, queued Ready and renewal'
Feed $r ("Authenticating with Remote MCP server"+[char]10)
Check ((Get $r 'managedRecoveryAuthPending') -and $s.Snapshot().state -ceq 'Reconnecting') 'historical auth pending inhibits automatic recovery without positive display'
Feed $r ("Remote session expired and could not be renewed"+[char]10)
Check ($s.Snapshot().state -ceq 'Fault' -and (Get $r 'managedAuthFailure') -ceq 'Remote session expired') 'actual parser preserves terminal auth latch'
Feed $r ("Device ready:"+[char]10)
Check ($s.Snapshot().status -ceq 'Remote session expired') 'late Ready cannot override terminal auth'
Boundary $r $true
Check (!$r.TryAutoStartManagedRemote()) 'automatic startup paused before any launch route'
$denied='';try{[void](Invoke-Private $r 'ReconnectManagedRemote' @())}catch{$denied=$_.Exception.GetBaseException().Message}
Check ($denied -ceq 'RC1_POWER_SUSPENDED') 'reconnect denies before prerequisite or stop path'
$denied='';try{[void](Invoke-Private $r 'BeginManagedAccountSwitch' @())}catch{$denied=$_.Exception.GetBaseException().Message}
Check ($denied -ceq 'RC1_POWER_SUSPENDED') 'account switch denies before stop or logout path'
Check ($s.Snapshot().status -ceq 'Remote session expired') 'second boundary preserves terminal auth'
$o=New-Fixture $true;$r=$o.R;$s=$o.S
$ob=@{State='Ready';Detail='fixture';LastReadyProofTicks=[DateTime]::UtcNow.Ticks;MissingSinceTicks=42L;PendingLines=[string[]]@('Desktop Commander Remote is connected','Channel closed','Desktop Commander Remote is connected');PendingLineIndex=0}
Boundary $r $true;Boundary $r $false
Sync-Rc1ObservedPowerBoundary $r $ob
Check ($ob.State -ceq 'Reconnecting' -and $ob.LastReadyProofTicks -eq 0 -and $ob.MissingSinceTicks -eq 0) 'observer cache and elapsed absence reset'
$r.UpdateObservedRemote($true,'Ready','cached ready')
Check ($s.Snapshot().state -ceq 'Reconnecting') 'Host rejects cached Ready even if observer attempts publication'
Invoke-Rc1ObservedPendingLines $r $ob
$r.UpdateObservedRemote($true,$ob.State,$ob.Detail)
Check ($ob.State -ceq 'Fault' -and $s.Snapshot().state -ceq 'Fault' -and $ob.LastReadyProofTicks -eq 0) 'observer pending positive records denied and fault preserved'
Check (!$s.Snapshot().canStop -and !$s.Snapshot().canReconnect) 'adopted process remains read-only'
$r.ObservedMarker('Remote connected')
$r.UpdateObservedRemote($true,'Ready','stale ready')
Check ($s.Snapshot().state -ceq 'Fault') 'observed late positive cannot erase fault'
Check (!$r.CanPromoteObservedRemote() -and !$r.PromoteObservedRemoteToManaged()) 'observer absence admission deferred during wake grace before WMI'
$r.RetargetObservedRemote(54322)
$r.UpdateObservedRemote($true,'Ready','unverified replacement history')
Check ($s.Snapshot().processPid -eq 54322 -and $s.Snapshot().state -ne 'Ready' -and !$s.Snapshot().canReconnect) 'observed retarget does not clear provenance quarantine or acquire control'
$snap=Invoke-Private $r 'Snapshot' @()
Check ($snap.powerBoundaryRevision -eq $r.ObservedPowerBoundary -and !$snap.quotaAccountEligible -and !$snap.remoteConnected) 'IPC snapshot carries applied boundary and revoked quota/connectivity'
Boundary $r $true
Check (!$r.CanPromoteObservedRemote()) 'no promotion during suspension'
# Exercise the exact GUI snapshot consumer without creating a live form.
$script:ownerQuotaAccount='fixture@example.invalid'
$script:ownerQuotaPowerRevision=0L
$script:ownerQuotaNextCheckUtc=[DateTime]::UtcNow.AddSeconds(15)
$qs=@{quotaAccountEligible=$true;remoteIdentity=@{user='fixture@example.invalid'};powerBoundaryRevision=0L}
$oldQuotaCheck=$script:ownerQuotaNextCheckUtc
Sync-Rc1OwnerQuotaSnapshot $qs $true
Check ($script:ownerQuotaNextCheckUtc -eq $oldQuotaCheck) 'unchanged GUI snapshot retains normal quota polling cadence'
$qs.powerBoundaryRevision=4L;$qs.quotaAccountEligible=$false
Sync-Rc1OwnerQuotaSnapshot $qs $true
Check ($script:ownerQuotaAccount -ceq '' -and $script:ownerQuotaNextCheckUtc -eq [DateTime]::MinValue) 'GUI power snapshot revokes displayed quota on next same tick'
$qs.quotaAccountEligible=$true
Sync-Rc1OwnerQuotaSnapshot $qs $true
$script:ownerQuotaNextCheckUtc=[DateTime]::UtcNow.AddSeconds(15)
$qs.powerBoundaryRevision=8L
Sync-Rc1OwnerQuotaSnapshot $qs $true
Check ($script:ownerQuotaAccount -ceq 'fixture@example.invalid' -and $script:ownerQuotaNextCheckUtc -eq [DateTime]::MinValue) 'same-account new generation crossing power boundary forces cache revalidation'
Sync-Rc1OwnerQuotaSnapshot $qs $false
Check ($script:ownerQuotaAccount -ceq '') 'GUI adopted mode cannot display owned quota'
# Exercise the exact native-window factory used by the production constructor.
# No full Host constructor or system-wide broadcast is involved.
$runtimeSource=[IO.File]::ReadAllText((Join-Path $src 'RdcOwnerRuntime.cs'))
Check ($runtimeSource.Contains('endSessionWindow=CreateEndSessionWindow();') -and !$runtimeSource.Contains('endSessionWindow=new RdcOwnerEndSessionWindow(ConfirmWindowsEndSession);')) 'production constructor uses activated power window factory'
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class PowerHostWindowFixture {
 [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h,int m,IntPtr w,IntPtr l);
 public static long Send(IntPtr h,int p){
  if(h==IntPtr.Zero||h==new IntPtr(65535))throw new InvalidOperationException();
  return SendMessage(h,0x218,new IntPtr(p),IntPtr.Zero).ToInt64();
 }
 public static void End(){}
}
"@
$m=New-Fixture $false;$r=$m.R;$s=$m.S
$win=Invoke-Private $r 'CreateEndSessionWindow' @()
try{
 Check ([PowerHostWindowFixture]::Send($win.Handle,4) -eq 1) 'native suspend acknowledged'
 Check ($s.Snapshot().state -ceq 'Ready') 'OS callback queues only, no synchronous state mutation'
 Check ($r.ObservedPowerBoundary -eq 3 -and $s.Snapshot().state -ceq 'Reconnecting') 'serialized application consumes native boundary'
 [void][PowerHostWindowFixture]::Send($win.Handle,18)
 [void][PowerHostWindowFixture]::Send($win.Handle,7)
 Check ($r.ObservedPowerBoundary -eq 4) 'paired native resume consumed once'
 Feed $r ("Device ready:"+[char]10)
 Check ($s.Snapshot().state -ceq 'Reconnecting') 'native window to real parser rejects old proof'
 [void][PowerHostWindowFixture]::Send($win.Handle,18)
 [void][PowerHostWindowFixture]::Send($win.Handle,7)
 Check ($r.ObservedPowerBoundary -eq 6 -and $s.Snapshot().state -ceq 'Reconnecting') 'ambiguous resume-only event conservatively revalidates without paired repeat'
 [void][PowerHostWindowFixture]::Send($win.Handle,4)
 [void][PowerHostWindowFixture]::Send($win.Handle,7)
 [void][PowerHostWindowFixture]::Send($win.Handle,7)
 Check ($r.ObservedPowerBoundary -eq 10 -and !(Invoke-Private $r 'PowerSuspended' @())) 'new suspend with fallback resume and duplicate user event is a single cycle'
}finally{$win.Dispose()}
"RDC_POWER_HOST_INTEGRATION_PASS=$n"