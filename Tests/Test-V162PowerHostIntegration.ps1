# Exercise the real Host state/decoder/observer paths without constructing a
# live Host, opening a provider connection, or launching any process.
$ErrorActionPreference='Stop'
$src=Join-Path (Split-Path -Parent $PSScriptRoot) 'Source'
$files=@('RdcOwnerWire.cs','RdcOwnerProcess.cs','RdcOwnerTicketStore.cs','RdcOwnerRemoteState.cs','RdcOwnerManagedProcess.cs','RdcOwnerLogParts.cs','RdcOwnerStartup.cs','RdcUiLanguage.cs','RdcOwnerRuntime.cs')|ForEach-Object{Join-Path $src $_}
Add-Type -Path $files -ReferencedAssemblies @('System.Core.dll','System.Web.Extensions.dll','System.Security.dll','System.Windows.Forms.dll','System.Drawing.dll','System.Management.dll','System.dll')
. (Join-Path $src 'rc1-remote-observer.ps1')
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
$recovery=New-Object RdcOwnerCrashRecovery;[void]$recovery.Schedule(0);[void]$recovery.Take(5);[void]$recovery.ObserveReady(6,$true)
Put $r 'managedRecovery' $recovery
Feed $r 'Desktop Commander Remote is con'
Boundary $r $true;Boundary $r $false
Check ($r.ObservedPowerBoundary -eq 4) 'coalesced suspend and wake retained'
$deadline=[long](Get $r 'powerResumeNotBefore')
Check ((Invoke-Private $r 'PowerAutomaticLaunchDeferred' @([long]($deadline-1))) -and !(Invoke-Private $r 'PowerAutomaticLaunchDeferred' @($deadline))) 'automatic launches wait for monotonic wake grace'
$epoch=[long](Invoke-Private $r 'RequirePowerActionEpoch' @())
Check ($epoch -eq 4) 'explicit action allowed during wake grace'
Boundary $r $true;Boundary $r $false
$denied='';try{[void](Invoke-Private $r 'RequireUnchangedPowerAction' @($epoch))}catch{$denied=$_.Exception.GetBaseException().Message}
Check ($denied -ceq 'RC1_POWER_TRANSITION') 'coalesced boundary rejects in-flight action epoch'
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
Boundary $r $true
Check (!$r.CanPromoteObservedRemote()) 'no promotion during suspension'
# Bind the actual queued callback to a disposable native window only.
# No production Host constructor or system-wide broadcast is involved.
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
$callback=[Delegate]::CreateDelegate([Action[bool]],$r,$r.GetType().GetMethod('QueuePowerBoundary',$flags))
$end=[Delegate]::CreateDelegate([Action],[PowerHostWindowFixture].GetMethod('End'))
$win=New-Object RdcOwnerEndSessionWindow -ArgumentList @($end,$callback)
try{
 Check ([PowerHostWindowFixture]::Send($win.Handle,4) -eq 1) 'native suspend acknowledged'
 Check ($s.Snapshot().state -ceq 'Ready') 'OS callback queues only, no synchronous state mutation'
 Check ($r.ObservedPowerBoundary -eq 3 -and $s.Snapshot().state -ceq 'Reconnecting') 'serialized application consumes native boundary'
 [void][PowerHostWindowFixture]::Send($win.Handle,18)
 [void][PowerHostWindowFixture]::Send($win.Handle,7)
 Check ($r.ObservedPowerBoundary -eq 4) 'paired native resume consumed once'
 Feed $r ("Device ready:"+[char]10)
 Check ($s.Snapshot().state -ceq 'Reconnecting') 'native window to real parser rejects old proof'
}finally{$win.Dispose()}
"RDC_POWER_HOST_INTEGRATION_PASS=$n"