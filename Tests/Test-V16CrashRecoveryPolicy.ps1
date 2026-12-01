# R08 deterministic monotonic policy. No real Remote, browser, network, UI.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$src=Join-Path $root 'Source'
$files=@('RdcOwnerWire.cs','RdcOwnerProcess.cs','RdcOwnerTicketStore.cs','RdcOwnerRemoteState.cs','RdcOwnerManagedProcess.cs','RdcOwnerLogParts.cs','RdcOwnerStartup.cs','RdcUiLanguage.cs','RdcOwnerRuntime.cs')|ForEach-Object{Join-Path $src $_}
Add-Type -Path $files -ReferencedAssemblies @('System.Core.dll','System.Web.Extensions.dll','System.Security.dll','System.Windows.Forms.dll','System.Drawing.dll','System.Management.dll','System.dll')
$pass=0;$fail=0
function Check([bool]$ok,[string]$name){if($ok){$script:pass++;'PASS '+$name}else{$script:fail++;'FAIL '+$name}}
$p=New-Object RdcOwnerCrashRecovery
$now=[long]1000
Check (!$p.Take($now) -and !$p.Pending) 'no recovery without verified exit admission'
$i=0
foreach($delay in @(5,15,30,60,120)){
 $i++
 Check ($p.Schedule($now) -and $p.Pending -and !$p.Schedule($now+1)) ('attempt '+$i+' scheduled once')
 Check (!$p.Take($now+$delay-1)) ('attempt '+$i+' not early')
 $now+=$delay
 Check ($p.Take($now) -and $p.Attempts -eq $i -and !$p.Take($now)) ('attempt '+$i+' consumed once')
}
Check (!$p.Schedule($now) -and $p.Exhausted -and !$p.Take($now+1000)) 'sixth attempt forbidden'
$p.Reset()
Check ($p.Schedule(2000) -and !$p.Take(1999)) 'monotonic regression cannot accelerate pending attempt'
$p.Reset()
Check (!$p.Pending -and $p.Attempts -eq 0 -and !$p.Take(9000)) 'explicit stop or manual launch cancels scheduled attempt'
Check ($p.Schedule(3000) -and $p.Take(3005)) 'new incident starts from first delay'
Check (!$p.ObserveReady(3010,$true) -and !$p.ObserveReady(3069,$true) -and $p.Attempts -eq 1) 'brief Ready does not reset budget'
Check (!$p.ObserveReady(3070,$false) -and !$p.ObserveReady(3071,$true) -and !$p.ObserveReady(3130,$true)) 'lost Ready resets stable interval only'
Check ($p.ObserveReady(3131,$true) -and $p.Attempts -eq 0 -and !$p.Pending) '60 continuous seconds of verified Ready resets incident'
$p.Schedule(4000)|Out-Null;$p.Take(4005)|Out-Null;$p.Block()
Check ($p.Exhausted -and !$p.Schedule(5000) -and !$p.Take(5000)) 'blocked preflight cannot loop'
# Exercise the exact classifier and shared admission gate without WMI,
# production process enumeration, or any launch. Live owned Job exclusion
# is independently covered in Test-V16HostCapturedSessions.ps1.
$static=[Reflection.BindingFlags]'Static,NonPublic'
$classify=[RdcOwnerRuntime].GetMethod('ClassifyExternalRemoteCandidate',$static)
$require=[RdcOwnerRuntime].GetMethod('RequireRemoteAbsence',$static)
foreach($row in @(
 @{Name='RDC Relay.exe';Line=$null;Result='Absent';Allow=$true;Label='own Host not a Remote candidate'},
 @{Name='node.exe';Line='node.exe desktop-commander remote';Result='Present';Allow=$false;Label='external Remote'},
 @{Name='CMD.EXE';Line='cmd.exe /c npm run fixture';Result='Absent';Allow=$true;Label='known unrelated shell'},
 @{Name='node.exe';Line='node.exe unrelated-app.js';Result='Absent';Allow=$true;Label='known unrelated Node'},
 @{Name='node.exe';Line=$null;Result='Unknown';Allow=$false;Label='missing Node command line'},
 @{Name='cmd.exe';Line='  ';Result='Unknown';Allow=$false;Label='blank shell command line'},
 @{Name=$null;Line=$null;Result='Unknown';Allow=$false;Label='incomplete candidate row'}
)){
 $evidence=$classify.Invoke($null,[object[]]@($row.Name,$row.Line))
 $denial=''
 try{[void]$require.Invoke($null,[object[]]@($evidence))}catch{$denial=$_.Exception.GetBaseException().Message}
 $expected=if($row.Result -ceq 'Absent'){''}elseif($row.Result -ceq 'Present'){'RC1_EXISTING_REMOTE_ADOPTED_NO_DUPLICATE'}else{'RC1_EXTERNAL_REMOTE_SCAN_UNAVAILABLE'}
 Check ($evidence.ToString() -ceq $row.Result -and ($denial -ceq '') -eq $row.Allow -and $denial -ceq $expected) $row.Label
}
# Exact production enumeration summarizer with synthetic candidate rows.
# Reflection invocation stays inside the helper so PowerShell never enumerates
# the throwing iterator itself. No real WMI or process data is accessed.
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Reflection;
public static class RdcExternalRemoteScanFixture {
 static IEnumerable<KeyValuePair<string,string>> Rows(int scenario) {
  if(scenario==0)yield break;
  if(scenario==5)throw new InvalidOperationException("inert enumeration fault");
  yield return new KeyValuePair<string,string>("node.exe","unrelated.js");
  if(scenario==6)throw new InvalidOperationException("inert mid-enumeration fault");
  if(scenario==2||scenario==3)
   yield return new KeyValuePair<string,string>("cmd.exe",null);
  if(scenario==3||scenario==4)
   yield return new KeyValuePair<string,string>("node.exe","desktop-commander remote");
 }
 public static object Observe(MethodInfo method,int scenario) {
  return method.Invoke(null,new object[]{Rows(scenario)});
 }
}
'@
$summarize=[RdcOwnerRuntime].GetMethod('SummarizeExternalRemotePresence',$static)
$notice=[RdcOwnerRuntime].GetMethod('ExternalRemoteGuardNoticeKey',$static)
foreach($row in @(
 @{Id=0;Result='Absent';Code='';Label='empty completed scan'},
 @{Id=1;Result='Absent';Code='';Label='complete unrelated candidate'},
 @{Id=2;Result='Unknown';Code='RC1_EXTERNAL_REMOTE_SCAN_UNAVAILABLE';Label='incomplete candidate after unrelated row'},
 @{Id=3;Result='Present';Code='RC1_EXISTING_REMOTE_ADOPTED_NO_DUPLICATE';Label='confirmed Remote dominates earlier Unknown'},
 @{Id=4;Result='Present';Code='RC1_EXISTING_REMOTE_ADOPTED_NO_DUPLICATE';Label='confirmed Remote after unrelated row'},
 @{Id=5;Result='Unknown';Code='RC1_EXTERNAL_REMOTE_SCAN_UNAVAILABLE';Label='scan fails before first row'},
 @{Id=6;Result='Unknown';Code='RC1_EXTERNAL_REMOTE_SCAN_UNAVAILABLE';Label='scan fails after unrelated row'}
)){
 $evidence=[RdcExternalRemoteScanFixture]::Observe($summarize,[int]$row.Id)
 $denial=''
 try{[void]$require.Invoke($null,[object[]]@($evidence))}catch{$denial=$_.Exception.GetBaseException().Message}
 Check ($evidence.ToString() -ceq $row.Result -and $denial -ceq $row.Code) ('scan summary: '+$row.Label)
}
foreach($row in @(
 @{Code='RC1_EXTERNAL_REMOTE_SCAN_UNAVAILABLE';Key='owner.error.externalRemoteUnknown'},
 @{Code='RC1_LEGACY_SHELL_SCAN_UNAVAILABLE';Key='owner.error.externalRemoteUnknown'},
 @{Code='RC1_EXISTING_REMOTE_ADOPTED_NO_DUPLICATE';Key='owner.error.externalRemotePresent'},
 @{Code='RC1_ACCOUNT_SWITCH_EXTERNAL_REMOTE';Key='owner.error.externalRemotePresent'},
 @{Code='RC1_LEGACY_GUI_STILL_ACTIVE';Key='owner.error.externalRemotePresent'},
 @{Code='RC1_ACCOUNT_SWITCH_LEGACY_SHELL';Key='owner.error.externalRemotePresent'}
)){
 $failure=New-Object InvalidOperationException -ArgumentList $row.Code
 Check ($notice.Invoke($null,[object[]]@($failure.PSObject.BaseObject)) -ceq $row.Key) ('safe localized refusal mapping '+$row.Code)
}
$other=New-Object InvalidOperationException -ArgumentList 'fixture unrelated failure'
Check ($null -eq $notice.Invoke($null,[object[]]@($other.PSObject.BaseObject))) 'unrelated errors keep existing feedback'
# Verify production wiring and order without invoking the installed Host.
$code=[IO.File]::ReadAllText((Join-Path $src 'RdcOwnerRuntime.cs'))
function Section([string]$begin,[string]$end){
 $a=$code.IndexOf($begin,[StringComparison]::Ordinal)
 if($a -lt 0){throw ('missing route '+$begin)}
 $b=$code.IndexOf($end,$a+$begin.Length,[StringComparison]::Ordinal)
 if($b -lt 0){throw ('missing route end '+$end)}
 $code.Substring($a,$b-$a)
}
$guard='RequireRemoteAbsence(ScanExternalRemote());'
$idle=Section 'if(idleUpgradeSignal!=null' 'if(reopenAfterModeChange'
Check ($idle.Contains($guard) -and $idle.IndexOf($guard) -lt $idle.IndexOf('exitRequested=true;') -and $idle.Contains('catch(Exception problem)')) 'cooperative idle exit requires proven absence before setting exit'
$promotion=Section 'public bool CanPromoteObservedRemote()' 'string ResolvePinnedNpx()'
Check ([regex]::Matches($promotion,[regex]::Escape($guard)).Count -eq 2 -and [regex]::Matches($promotion,[regex]::Escape('catch{return false;}')).Count -eq 2 -and $promotion.LastIndexOf($guard) -lt $promotion.IndexOf('remoteSupervisor.PromoteObservedToManaged();')) 'observer admission and final promotion both deny unverified scans'
$switch=Section 'void BeginManagedAccountSwitch()' 'void AdvanceManagedAccountSwitch()'
Check ([regex]::Matches($switch,[regex]::Escape($guard)).Count -eq 2 -and $switch.IndexOf('StopManagedRemote();') -lt $switch.IndexOf($guard) -and $switch.LastIndexOf($guard) -lt $switch.IndexOf('worker.Start(npx,') -and $switch.Contains('accountSwitchFaultLatched=true;autoStartPending=false;')) 'owned stop then two guarded checks before official logout; failure latches stopped state'
$recover=Section 'void RecoverManagedLogsIfSafe()' 'public void Run()'
Check ($recover.Contains($guard) -and $recover.IndexOf($guard) -lt $recover.IndexOf('sessions.Recover()') -and $recover.Contains('catch(Exception error)')) 'standalone log recovery requires absence'
$start=Section 'void RequireManagedLaunchExternalAbsence()' 'void FinishManagedLog('
Check ($start.Contains($guard) -and $start.Contains('StartManagedRemote(){StartManagedRemoteCore();}') -and $start.IndexOf('RequireManagedLaunchExternalAbsence();') -lt $start.IndexOf('ResolvePinnedNpxWithDiagnostics(observations)') -and $start.Contains('observations.ToArray(),RequireManagedLaunchExternalAbsence,powerEpoch);')) 'manual, initial automatic and crash launch use one guarded production capture route'
$preflight=Section 'var preflightInfo=new RdcOwnerFailedSessionInfo' '// The capture path rechecks'
Check ($preflight.Contains('RequireManagedLaunchExternalAbsence();') -and $preflight.IndexOf('RequireManagedLaunchExternalAbsence();') -lt $preflight.IndexOf('store.RecordPreflightFailure')) 'prerequisite failure report cannot recover shared logs after absence becomes uncertain'
Check (-not $code.Contains('AnotherDesktopCommanderRemote()') -and -not $code.Contains('ScanExternalRemote()==ExternalRemotePresence.Present')) 'no former lossy boolean external presence guard remains'
$gui=[IO.File]::ReadAllText((Join-Path $src 'rc1-owner-gui.ps1'))
Check ($code.Contains('ExternalRemoteGuardNoticeKey(failure)') -and $code.Contains('ExternalRemoteGuardNoticeKey(problem)') -and $gui.Contains('RC1_BAD_OR_DENIED_REPLY_MANAGED_EXTERNAL_REMOTE_UNKNOWN') -and $gui.Contains('RC1_BAD_OR_DENIED_REPLY_MANAGED_EXTERNAL_REMOTE_PRESENT')) 'both tray and authenticated GUI distinguish present and unknown refusals'
'RDC_CRASH_RECOVERY_PASS='+$pass+' FAIL='+$fail
if($fail){exit 1}
exit 0
