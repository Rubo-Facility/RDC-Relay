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
# Exercise the exact classifier and automatic admission gate without WMI,
# production process enumeration, or any launch. Live owned Job exclusion
# is independently covered in Test-V16HostCapturedSessions.ps1.
$static=[Reflection.BindingFlags]'Static,NonPublic'
$classify=[RdcOwnerRuntime].GetMethod('ClassifyExternalRemoteCandidate',$static)
$require=[RdcOwnerRuntime].GetMethod('RequireAutomaticRemoteAbsence',$static)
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
 $allowed=$true
 try{[void]$require.Invoke($null,[object[]]@($evidence))}catch{$allowed=$false}
 Check ($evidence.ToString() -ceq $row.Result -and $allowed -eq $row.Allow) $row.Label
}
'RDC_CRASH_RECOVERY_PASS='+$pass+' FAIL='+$fail
if($fail){exit 1}
exit 0
