# Exercise actual Host capture/start/refresh/stop with a local synthetic npx.cmd.
# No normal Host construction, WMI discovery, npx/npm, real Remote, or IPC.
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$src=Join-Path $repo 'Source'
$files=@('RdcOwnerWire.cs','RdcOwnerProcess.cs','RdcOwnerTicketStore.cs','RdcOwnerRemoteState.cs','RdcOwnerManagedProcess.cs','RdcOwnerLogParts.cs','RdcOwnerStartup.cs','RdcUiLanguage.cs','RdcOwnerRuntime.cs')|ForEach-Object{Join-Path $src $_}
Add-Type -Path $files -ReferencedAssemblies @('System.Core.dll','System.Web.Extensions.dll','System.Security.dll','System.Windows.Forms.dll','System.Drawing.dll','System.Management.dll','System.dll')
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class RdcEndSessionProbe {
 [DllImport("user32.dll",EntryPoint="SendMessageW")]
 public static extern IntPtr Send(IntPtr hwnd,uint msg,IntPtr wParam,IntPtr lParam);
 [DllImport("user32.dll")]
 public static extern bool IsWindowVisible(IntPtr hwnd);
 [DllImport("user32.dll")]
 public static extern IntPtr GetParent(IntPtr hwnd);
 public static Action ReflectLaunch(object runtime,System.Reflection.MethodInfo method,object[] args){
  return delegate {
   try{method.Invoke(runtime,args);}
   catch(System.Reflection.TargetInvocationException error){throw error.InnerException;}
  };
 }
}
'@
$window=$null
$root=Join-Path ([IO.Path]::GetTempPath()) ('RDC-HOST-LOG-'+[Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
$fake=Join-Path $root 'npx.cmd'
$logs=Join-Path $root 'Logs'
$flags=[Reflection.BindingFlags]'Instance,NonPublic'
$runtime=[Runtime.Serialization.FormatterServices]::GetUninitializedObject([RdcOwnerRuntime])
$state=New-Object RdcOwnerRemoteState
$state.EnableManaged()
$pass=0
function Check([bool]$ok,[string]$name){if(-not $ok){throw ('FAIL '+$name)};$script:pass++;Write-Output ('PASS '+$name)}
function Set-Field([string]$name,[object]$value){$runtime.GetType().GetField($name,$flags).SetValue($runtime,$value)}
function Get-Field([string]$name){$runtime.GetType().GetField($name,$flags).GetValue($runtime)}
function Call-Host([string]$name,[object[]]$parameters){$method=$runtime.GetType().GetMethod($name,$flags);if($parameters.Count -eq 2){$method.Invoke($runtime,[object[]]@([string]$parameters[0],[string]$parameters[1]))}else{$method.Invoke($runtime,$null)}}
function Wait-State([string]$expected){
 $timer=[Diagnostics.Stopwatch]::StartNew()
 do{[void](Call-Host RefreshManagedRemote @());if($state.Snapshot()['state'] -ceq $expected){return $true};Start-Sleep -Milliseconds 25}while($timer.ElapsedMilliseconds -lt 6000)
 return $false
}
function Read-Previous{
 $parts=@(Get-ChildItem -LiteralPath (Join-Path $logs 'PreviousSession') -File -Filter '*.log')
 if($parts.Count -ne 1){throw 'FIXTURE_EXPECT_ONE_PART'}
 [IO.File]::ReadAllText($parts[0].FullName)
}
try{
 Set-Field 'gate' (New-Object object)
 Set-Field 'sourceRoot' $root
 Set-Field 'managedMode' $true
 Set-Field 'remoteSupervisor' $state
 Set-Field 'toolJournal' (New-Object RdcOwnerToolJournal)
 Set-Field 'managedLogStream' (New-Object RdcOwnerUtf8LogBuffer)
 Set-Field 'events' (New-Object 'System.Collections.Generic.List[System.Collections.Generic.Dictionary[string,object]]')
 Set-Field 'managedBannerArt' (New-Object 'System.Collections.Generic.List[string]')
 Set-Field 'managedStartupHeader' (New-Object 'System.Collections.Generic.List[string]')
 # Execute the actual capture entry with an injected, inert scan callback.
 # No real WMI, npx or Remote. Both late changes must prevent even the fake
 # child launch. An initial refusal must not create/recover the log store.
 $guardCapture=$runtime.GetType().GetMethod('StartManagedCaptureWithDiagnostics',$flags)
 $require=[RdcOwnerRuntime].GetMethod('RequireRemoteAbsence',[Reflection.BindingFlags]'Static,NonPublic')
 $presenceType=$require.GetParameters()[0].ParameterType
 $script:absentEvidence=[Enum]::Parse($presenceType,'Absent')
 $script:guardChecks=0
 $script:denyAt=1
 $script:denyEvidence=[Enum]::Parse($presenceType,'Unknown')
 $scanGuard=[Action]{
  $script:guardChecks++
  $evidence=if($script:guardChecks -eq $script:denyAt){$script:denyEvidence}else{$script:absentEvidence}
  [void]$require.Invoke($null,[object[]]@($evidence))
 }
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo guard-fixture-only'+[Environment]::NewLine+'exit /b 9'+[Environment]::NewLine)
 $denial=''
 try{[void]$guardCapture.Invoke($runtime,[object[]]@([string]$fake,[string]$logs,$null,$scanGuard.PSObject.BaseObject))}catch{$denial=$_.Exception.GetBaseException().Message}
 Check ($denial -ceq 'RC1_EXTERNAL_REMOTE_SCAN_UNAVAILABLE' -and $script:guardChecks -eq 1 -and $null -eq (Get-Field 'managedProcess') -and -not (Test-Path -LiteralPath $logs)) 'unknown before log recovery creates no store and launches no Job'
 foreach($name in @('Present','Unknown')){
  $script:guardChecks=0;$script:denyAt=2;$script:denyEvidence=[Enum]::Parse($presenceType,$name)
  $denial=''
  try{[void]$guardCapture.Invoke($runtime,[object[]]@([string]$fake,[string]$logs,$null,$scanGuard.PSObject.BaseObject))}catch{$denial=$_.Exception.GetBaseException().Message}
  $expectedDenial=if($name -ceq 'Present'){'RC1_EXISTING_REMOTE_ADOPTED_NO_DUPLICATE'}else{'RC1_EXTERNAL_REMOTE_SCAN_UNAVAILABLE'}
  Check ($denial -ceq $expectedDenial -and $script:guardChecks -eq 2 -and $null -eq (Get-Field 'managedProcess') -and $null -eq (Get-Field 'managedLogSessions') -and -not (Test-Path -LiteralPath (Join-Path $logs 'CurrentSession'))) ('absence becomes '+$name+' before spawn; no Job or unfinished capture')
 }
 $script:guardChecks=0;$script:denyAt=0
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo Desktop Commander Remote is connected'+[Environment]::NewLine+'echo test-raw-stderr 1>&2'+[Environment]::NewLine+'ping.exe -n 30 127.0.0.1 > NUL'+[Environment]::NewLine)
 [void]$guardCapture.Invoke($runtime,[object[]]@([string]$fake,[string]$logs,$null,$scanGuard.PSObject.BaseObject))
 Check ($script:guardChecks -eq 2) 'confirmed absence rechecked before recovery and fake spawn'
 Check (Wait-State 'Ready') 'actual Host parser consumes captured pipe and establishes Ready'
 Check (Test-Path -LiteralPath (Join-Path $logs 'CurrentSession\.rdc-accepted-v1')) 'Host persists acceptance only after readiness evidence'
 Check (-not (Test-Path -LiteralPath (Join-Path $logs 'PreviousSession'))) 'new accepted current is not prematurely published'
 [void](Call-Host StopManagedRemote @())
 Check ($state.Snapshot()['state'] -ceq 'Disconnected' -and $null -eq (Get-Field 'managedLogPump')) 'explicit Stop drains and closes actual Host capture'
 $first=Read-Previous
 Check ($first.Contains('Desktop Commander Remote is connected') -and $first.Contains('test-raw-stderr')) 'completed session includes both original streams'
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo Device startup failed: test'+[Environment]::NewLine+'exit /b 9'+[Environment]::NewLine)
 [void](Call-Host StartManagedCapture @($fake,$logs))
 Check (Wait-State 'Disconnected') 'failed synthetic Job exits and Host notices'
 $timer=[Diagnostics.Stopwatch]::StartNew()
 while($null -ne (Get-Field 'managedLogSessions') -and $timer.ElapsedMilliseconds -lt 4000){[void](Call-Host RefreshManagedRemote @());Start-Sleep -Milliseconds 25}
 Check ($null -eq (Get-Field 'managedLogSessions') -and -not (Test-Path -LiteralPath (Join-Path $logs 'CurrentSession'))) 'failed current finalized after verified Job completion'
 $failed=Join-Path $logs 'Last unsuccessful sessions.log'
 $failedText=[IO.File]::ReadAllText($failed)
 Check ($failedText.Contains('cmd_exit=9') -and $failedText.Contains('Device startup failed: test') -and $failedText.Contains('stop_requested=no')) 'Host records verified exit code and captured failed output'
 Check ((Read-Previous) -ceq $first) 'failed launch does not replace successful previous'
 # R08 actual owned capture and Job admission; callback counts launches.
 $advance=$runtime.GetType().GetMethod('AdvanceManagedCrashRecovery',$flags)
 $script:recoveryLaunches=0
 $launch=[Action]{ $script:recoveryLaunches++ }
 [void]$advance.Invoke($runtime,[object[]]@([long]1000,$launch))
 Check ($script:recoveryLaunches -eq 0 -and !(Get-Field 'managedRecoveryExitEligible')) 'initial failure before verified Ready does not schedule restart'
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo Desktop Commander Remote is connected'+[Environment]::NewLine+'ping.exe -n 2 127.0.0.1 > NUL'+[Environment]::NewLine+'exit /b 9'+[Environment]::NewLine)
 [void](Call-Host StartManagedCapture @($fake,$logs))
 Check (Wait-State 'Ready') 'recovery fixture acquires verified live Ready'
 $job=Get-Field 'managedProcess';$timer=[Diagnostics.Stopwatch]::StartNew()
 while($job.Running -and $timer.ElapsedMilliseconds -lt 5000){[void]$advance.Invoke($runtime,[object[]]@([long]1000,$launch));Start-Sleep -Milliseconds 25}
 Check (!$job.Running -and $script:recoveryLaunches -eq 0) 'live owned job never triggers recovery'
 $timer.Restart()
 do{[void](Call-Host RefreshManagedRemote @());if($null -eq (Get-Field 'managedLogSessions')){break};Start-Sleep -Milliseconds 25}while($timer.ElapsedMilliseconds -lt 4000)
 [void]$advance.Invoke($runtime,[object[]]@([long]1000,$launch))
 Check ($state.Snapshot()['status'] -ceq 'Automatic recovery attempt 1 of 5 pending' -and $script:recoveryLaunches -eq 0) 'verified unexpected full exit schedules first attempt'
 [void]$advance.Invoke($runtime,[object[]]@([long]1004,$launch))
 Check ($script:recoveryLaunches -eq 0) 'actual Host adapter respects delay'
 [void](Call-Host StopManagedRemote @())
 [void]$advance.Invoke($runtime,[object[]]@([long]2000,$launch))
 Check ($script:recoveryLaunches -eq 0 -and $state.Snapshot()['status'] -ceq 'Host-owned Remote stopped') 'explicit Stop cancels pending recovery without another launch'
 # Complete all five admitted starts with actual synthetic captured Jobs.
 # The launch seam never calls the real npx/WMI/preflight path.
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo Desktop Commander Remote is connected'+[Environment]::NewLine+'ping.exe -n 2 127.0.0.1 > NUL'+[Environment]::NewLine+'exit /b 9'+[Environment]::NewLine)
 [void](Call-Host StartManagedCapture @($fake,$logs))
 Check (Wait-State 'Ready') 'second incident has verified Ready'
 function Wait-CrashFinalized {
  $watch=[Diagnostics.Stopwatch]::StartNew()
  do {
   [void](Call-Host RefreshManagedRemote @())
   if(!(Get-Field 'managedProcess').Running -and $null -eq (Get-Field 'managedLogSessions')){return $true}
   Start-Sleep -Milliseconds 20
  }while($watch.ElapsedMilliseconds -lt 5000)
  return $false
 }
 Check (Wait-CrashFinalized) 'second incident fully exits and drains'
 $script:recoveryLaunches=0
 $launch=[Action]{
  $script:recoveryLaunches++
  [void](Call-Host StartManagedCapture @($fake,$logs))
 }
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'exit /b 9'+[Environment]::NewLine)
 $clock=[long]3000
 $i=0
 foreach($delay in @(5,15,30,60,120)){
  $i++
  [void]$advance.Invoke($runtime,[object[]]@($clock,$launch))
  Check ($state.Snapshot()['status'] -ceq ('Automatic recovery attempt '+$i+' of 5 pending')) ('real owned incident schedules attempt '+$i)
  [void]$advance.Invoke($runtime,[object[]]@([long]($clock+$delay-1),$launch))
  Check ($script:recoveryLaunches -eq ($i-1)) ('no early launch '+$i)
  $clock+=$delay
  [void]$advance.Invoke($runtime,[object[]]@($clock,$launch))
  Check ($script:recoveryLaunches -eq $i -and (Wait-CrashFinalized)) ('one inert captured Job launched and finalized for attempt '+$i)
 }
 [void]$advance.Invoke($runtime,[object[]]@($clock,$launch))
 [void]$advance.Invoke($runtime,[object[]]@([long]($clock+1000),$launch))
 Check ($script:recoveryLaunches -eq 5 -and $state.Snapshot()['status'] -ceq 'Automatic recovery exhausted; start Remote manually') 'real Host incident exhausts budget without sixth start'
 [void](Call-Host StopManagedRemote @())
 # EOF review regression: exact same inert job, differing only at final
 # physical line. PowerShell writes bytes directly without implicit LF.
 $emit=Join-Path $root 'emit-tail.ps1'
 $payload=Join-Path $root 'tail.bin'
 [IO.File]::WriteAllText($emit,'$b=[IO.File]::ReadAllBytes((Join-Path $PSScriptRoot ''tail.bin''));$o=[Console]::OpenStandardOutput();$o.Write($b,0,$b.Length);$o.Flush();exit 9')
 $terminal='Remote session expired and could not be renewed.'
 $utf8=New-Object Text.UTF8Encoding($false)
 $variants=@(
  @{Name='LF';Bytes=$utf8.GetBytes($terminal+[char]10);Terminal=$true},
  @{Name='no LF';Bytes=$utf8.GetBytes($terminal);Terminal=$true},
  @{Name='truncated text';Bytes=$utf8.GetBytes('Remote session expired and could not be');Terminal=$false},
  @{Name='incomplete UTF8';Bytes=[byte[]]@(0xE2,0x82);Terminal=$false},
  @{Name='positive tail';Bytes=$utf8.GetBytes('Desktop Commander Remote is connected');Terminal=$false}
 )
 foreach($v in $variants){
  [IO.File]::WriteAllBytes($payload,$v.Bytes)
  [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo Desktop Commander Remote is connected'+[Environment]::NewLine+'ping.exe -n 2 127.0.0.1 > NUL'+[Environment]::NewLine+'powershell.exe -NoProfile -NonInteractive -File "'+$emit+'"'+[Environment]::NewLine+'exit /b 9'+[Environment]::NewLine)
  [void](Call-Host StartManagedCapture @($fake,$logs))
  Check (Wait-State 'Ready') ('EOF fixture first reaches live Ready '+$v.Name)
  # Do not refresh until the entire private Job is dead.
  $job=Get-Field 'managedProcess';$watch=[Diagnostics.Stopwatch]::StartNew()
  while($job.Running -and $watch.ElapsedMilliseconds -lt 5000){Start-Sleep -Milliseconds 20}
  Check (Wait-CrashFinalized) ('EOF fixture exits and finalizes '+$v.Name)
  $script:recoveryLaunches=0;$clock=[long]7000
  [void]$advance.Invoke($runtime,[object[]]@($clock,$launch))
  [void]$advance.Invoke($runtime,[object[]]@([long]($clock+1000),$launch))
  $report=$state.Snapshot()
  Check ($script:recoveryLaunches -eq 0 -and $report.state -ceq 'Fault' -and $report.transportReady -ceq 'not_connected' -and $(if($v.Terminal){$report.status -ceq 'Remote session expired'}else{$report.status -ceq 'Automatic recovery blocked; start Remote manually'})) ('EOF never schedules an automatic start '+$v.Name)
  [void](Call-Host StopManagedRemote @())
 }
 # The next independently started session crashes. The eligible normal
 # restart then enters native authorization (simulated by inert output).
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo Desktop Commander Remote is connected'+[Environment]::NewLine+'ping.exe -n 2 127.0.0.1 > NUL'+[Environment]::NewLine+'exit /b 9'+[Environment]::NewLine)
 [void](Call-Host StartManagedCapture @($fake,$logs))
 Check (Wait-State 'Ready') 'auth recovery incident initially ready'
 Check (Wait-CrashFinalized) 'auth recovery incident fully exited'
 $script:recoveryLaunches=0
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo Authenticating with Remote MCP server...'+[Environment]::NewLine+'ping.exe -n 3 127.0.0.1 > NUL'+[Environment]::NewLine+'exit /b 9'+[Environment]::NewLine)
 [void]$advance.Invoke($runtime,[object[]]@([long]8000,$launch))
 [void]$advance.Invoke($runtime,[object[]]@([long]8005,$launch))
 Check ($script:recoveryLaunches -eq 1 -and (Wait-State 'AuthPending')) 'normal crash restart can enter upstream authorization'
 $authJob=Get-Field 'managedProcess'
 [void]$advance.Invoke($runtime,[object[]]@([long]9000,$launch))
 Check ($authJob.Running -and !$authJob.StopRequested -and $script:recoveryLaunches -eq 1 -and [object]::ReferenceEquals($authJob,(Get-Field 'managedProcess'))) 'live authorization is left entirely untouched by crash recovery'
 Check (Wait-CrashFinalized) 'authorization fixture exits without a user stop'
 [void]$advance.Invoke($runtime,[object[]]@([long]9100,$launch))
 [void]$advance.Invoke($runtime,[object[]]@([long]9900,$launch))
 Check ($script:recoveryLaunches -eq 1 -and !$authJob.StopRequested -and (Get-Field 'managedRecoveryAuthPending')) 'exited unresolved authorization is not admitted to a new automatic restart'
 [void](Call-Host StopManagedRemote @())
 $first=Read-Previous
 $failedText=[IO.File]::ReadAllText($failed)
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo Desktop Commander Remote is connected'+[Environment]::NewLine+'echo second-session'+[Environment]::NewLine+'ping.exe -n 30 127.0.0.1 > NUL'+[Environment]::NewLine)
 [void](Call-Host StartManagedCapture @($fake,$logs))
 Check (Wait-State 'Ready') 'next valid session can start after failed launch'
 [void](Call-Host StopManagedRemote @())
 Check ((Read-Previous).Contains('second-session') -and -not (Read-Previous).Contains('test-raw-stderr')) 'next valid completion replaces previous only once'
 Check ([IO.File]::ReadAllText($failed) -ceq $failedText) 'successful session leaves failed report intact'
 [void](Call-Host RefreshManagedRemote @())
 Check ($state.Snapshot()['status'] -ceq 'Host-owned Remote stopped') 'poll after intentional Stop preserves explicit stopped reason'
 # Do not poll until this exact inert captured process has already exited.
 # The final capture drain must see terminal authorization, not promote
 # the dead process from a misleading positive marker.
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo Device startup failed: Authorization timeout - user did not authorize within the time limit'+[Environment]::NewLine+'echo Desktop Commander Remote is connected'+[Environment]::NewLine+'exit /b 9'+[Environment]::NewLine)
 [void](Call-Host StartManagedCapture @($fake,$logs))
 $job=Get-Field 'managedProcess';$timer=[Diagnostics.Stopwatch]::StartNew()
 while($job.Running -and $timer.ElapsedMilliseconds -lt 5000){Start-Sleep -Milliseconds 25}
 Check (!$job.Running -and !$job.StopRequested) 'synthetic terminal authorization attempt exits before any refresh'
 $timer.Restart()
 do{
  [void](Call-Host RefreshManagedRemote @())
  if($null -eq (Get-Field 'managedLogSessions')){break}
  Start-Sleep -Milliseconds 25
 }while($timer.ElapsedMilliseconds -lt 4000)
 $auth=$state.Snapshot()
 Check ($null -eq (Get-Field 'managedLogSessions') -and $auth.state -ceq 'Fault' -and $auth.status -ceq 'Remote authorization timed out' -and $auth.processAlive -ceq 'observed_exited' -and $auth.transportReady -ceq 'not_connected') 'terminal authorization observed in final capture drain without reviving exited Remote'
 [void](Call-Host RefreshManagedRemote @())
 Check ($state.Snapshot()['status'] -ceq 'Remote authorization timed out' -and (Get-Field 'managedAuthFailure') -ceq 'Remote authorization timed out' -and !$runtime.TryAutoStartManagedRemote()) 'authorization failure survives later polls and forbids autostart'
 # R02: the same private capture and Job, with a suspend/wake boundary.
 $power=$runtime.GetType().GetMethod('QueuePowerBoundary',$flags)
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo Desktop Commander Remote is connected'+[Environment]::NewLine+'ping.exe -n 3 127.0.0.1 > NUL'+[Environment]::NewLine+'exit /b 9'+[Environment]::NewLine)
 [void](Call-Host StartManagedCapture @($fake,$logs))
 Check (Wait-State 'Ready') 'power recovery fixture reaches Ready'
 $job=Get-Field 'managedProcess';$script:recoveryLaunches=0
 [void]$power.Invoke($runtime,[object[]]@($true));[void]$power.Invoke($runtime,[object[]]@($false))
 [void]$runtime.ObservedPowerBoundary
 $deadline=[long](Get-Field 'powerResumeNotBefore')
 [void]$advance.Invoke($runtime,[object[]]@([long]($deadline+100),$launch))
 Check ($job.Running -and !$job.StopRequested -and $script:recoveryLaunches -eq 0 -and $state.Snapshot().state -ceq 'Reconnecting') 'wake never restarts the live owned Job even beyond grace'
 Check (Wait-CrashFinalized) 'power recovery fixture fully exits and drains'
 # Reuse the real completed private Job in an uninitialized decision-only Host.
 # No constructor, timer, actual notification, provider or preference is touched.
 $decision=[Runtime.Serialization.FormatterServices]::GetUninitializedObject([RdcOwnerRuntime])
 $decision.GetType().GetField('managedMode',$flags).SetValue($decision,$true)
 $decision.GetType().GetField('managedProcess',$flags).SetValue($decision,$job)
 $decision.GetType().GetField('managedRecoveryIntent',$flags).SetValue($decision,$true)
 $budget=New-Object RdcOwnerCrashRecovery;$budget.Block()
 $decision.GetType().GetField('managedRecovery',$flags).SetValue($decision,$budget)
 $kindMethod=$decision.GetType().GetMethod('CurrentNoticeKind',$flags)
 Check ($kindMethod.Invoke($decision,$null).ToString() -ceq 'RecoveryRequired') 'verified completed Job and terminal recovery produce actionable notice'
 $budget.Reset();[void]$budget.Schedule(100)
 Check ($kindMethod.Invoke($decision,$null).ToString() -ceq 'None') 'same completed Job with pending recovery remains quiet'
 $decision.GetType().GetField('managedProcess',$flags).SetValue($decision,$null)
 [void]$advance.Invoke($runtime,[object[]]@([long]($deadline-10),$launch))
 [void]$advance.Invoke($runtime,[object[]]@([long]($deadline-1),$launch))
 Check ($script:recoveryLaunches -eq 0 -and (Get-Field 'managedRecovery').Attempts -eq 0 -and (Get-Field 'managedRecovery').Pending) 'due retry waits for grace without consuming budget'
 # A real pre-spawn refusal, injected at the second absence scan, must
 # return the reservation instead of exhausting or consuming the budget.
 $script:guardChecks=0
 $boundaryGuard=[Action]{
  $script:guardChecks++
  if($script:guardChecks -eq 2){[void]$power.Invoke($runtime,[object[]]@($true));[void]$power.Invoke($runtime,[object[]]@($false))}
 }
 $prior=Read-Previous
 $interruptedLaunch=[RdcEndSessionProbe]::ReflectLaunch($runtime,$guardCapture,[object[]]@([string]$fake,[string]$logs,$null,$boundaryGuard.PSObject.BaseObject))
 [void]$advance.Invoke($runtime,[object[]]@($deadline,$interruptedLaunch))
 Check ($script:guardChecks -eq 2 -and (Get-Field 'managedRecovery').Attempts -eq 0 -and (Get-Field 'managedRecovery').Pending -and [object]::ReferenceEquals($job,(Get-Field 'managedProcess')) -and (Read-Previous) -ceq $prior) 'pre-spawn power refusal returns retry reservation and keeps verified exit'
 $deadline=[long](Get-Field 'powerResumeNotBefore')
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo Desktop Commander Remote is connected'+[Environment]::NewLine+'ping.exe -n 30 127.0.0.1 > NUL'+[Environment]::NewLine)
 [void]$advance.Invoke($runtime,[object[]]@($deadline,$launch))
 Check ($script:recoveryLaunches -eq 1 -and (Wait-State 'Ready') -and ![object]::ReferenceEquals($job,(Get-Field 'managedProcess'))) 'verified replacement Job and new capture admit fresh Ready'
 [void](Call-Host StopManagedRemote @())
 # A boundary arriving in the last absence scan must deny even an inert spawn.
 $priorJob=Get-Field 'managedProcess';$prior=Read-Previous
 $script:guardChecks=0
 $boundaryGuard=[Action]{
  $script:guardChecks++
  if($script:guardChecks -eq 2){[void]$power.Invoke($runtime,[object[]]@($true));[void]$power.Invoke($runtime,[object[]]@($false))}
 }
 $denial=''
 try{[void]$guardCapture.Invoke($runtime,[object[]]@([string]$fake,[string]$logs,$null,$boundaryGuard.PSObject.BaseObject))}catch{$denial=$_.Exception.GetBaseException().Message}
 Check ($denial -ceq 'RC1_POWER_TRANSITION' -and $script:guardChecks -eq 2 -and [object]::ReferenceEquals($priorJob,(Get-Field 'managedProcess')) -and !$priorJob.Running -and $null -eq (Get-Field 'managedLogSessions') -and (Read-Previous) -ceq $prior) 'coalesced power transition before spawn preserves completed Job and previous log'
 # Final auth drain must remain authoritative after sleep, including no LF.
 [IO.File]::WriteAllBytes($payload,$utf8.GetBytes($terminal))
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo Desktop Commander Remote is connected'+[Environment]::NewLine+'ping.exe -n 2 127.0.0.1 > NUL'+[Environment]::NewLine+'powershell.exe -NoProfile -NonInteractive -File "'+$emit+'"'+[Environment]::NewLine+'exit /b 9'+[Environment]::NewLine)
 [void](Call-Host StartManagedCapture @($fake,$logs))
 Check (Wait-State 'Ready') 'post-wake EOF fixture reaches Ready before boundary'
 [void]$power.Invoke($runtime,[object[]]@($true));[void]$power.Invoke($runtime,[object[]]@($false))
 [void]$runtime.ObservedPowerBoundary
 $job=Get-Field 'managedProcess';$watch=[Diagnostics.Stopwatch]::StartNew()
 while($job.Running -and $watch.ElapsedMilliseconds -lt 5000){Start-Sleep -Milliseconds 20}
 Check (Wait-CrashFinalized) 'quarantined Job completes with terminal auth suffix'
 $script:recoveryLaunches=0
 $deadline=[long](Get-Field 'powerResumeNotBefore')
 [void]$advance.Invoke($runtime,[object[]]@([long]($deadline+1000),$launch))
 Check ($script:recoveryLaunches -eq 0 -and $state.Snapshot().state -ceq 'Fault' -and $state.Snapshot().status -ceq 'Remote session expired') 'terminal auth without LF survives power and forbids retry'
 [void](Call-Host StopManagedRemote @())
 # A completed inert logout worker must not convert a stale confirmation
 # into browser pairing after wake. A separate hard exit guard forbids real startup.
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'exit /b 0'+[Environment]::NewLine)
 $logoutJob=New-Object RdcOwnerManagedProcess
 try{
  $logoutJob.Start($fake,'--yes @wonderwhy-er/desktop-commander@latest remote --logout',$root,(Join-Path $root 'logout-fixture.log'))
  $watch=[Diagnostics.Stopwatch]::StartNew();$exitCode=0
  while(!$logoutJob.TryGetCompletedExitCode([ref]$exitCode) -and $watch.ElapsedMilliseconds -lt 4000){Start-Sleep -Milliseconds 20}
  Check ($logoutJob.TryGetCompletedExitCode([ref]$exitCode) -and $exitCode -eq 0) 'inert logout worker completed successfully'
  Set-Field 'accountLogoutProcess' $logoutJob
  Set-Field 'accountLogoutPowerEpoch' ([long]$runtime.ObservedPowerBoundary)
  Set-Field 'accountLogoutDeadlineUtc' ([DateTime]::UtcNow.AddSeconds(60))
  Set-Field 'exitRequested' $true
  Set-Field 'autoStartPending' $true
  [void]$power.Invoke($runtime,[object[]]@($true));[void]$power.Invoke($runtime,[object[]]@($false))
  [void]$runtime.ObservedPowerBoundary
  [void](Call-Host AdvanceManagedAccountSwitch @())
  Check ([object]::ReferenceEquals($logoutJob,(Get-Field 'accountLogoutProcess'))) 'completed logout continuation waits during wake grace'
  Set-Field 'powerResumeNotBefore' ([long]0)
  [void](Call-Host AdvanceManagedAccountSwitch @())
  Check ($null -eq (Get-Field 'accountLogoutProcess') -and (Get-Field 'accountSwitchFaultLatched') -and !(Get-Field 'autoStartPending') -and $state.Snapshot().status -ceq 'Authorization revoked; start Remote manually after power transition') 'completed logout after power boundary latches manual start without repeating logout or pairing'
 }finally{
  Set-Field 'exitRequested' $false
  Set-Field 'accountLogoutProcess' $null
  Set-Field 'accountSwitchFaultLatched' $false
  if($logoutJob.HasStarted -and $logoutJob.Running){if(!$logoutJob.StopOwnedOnly(10000)){throw 'LOGOUT_FIXTURE_SURVIVOR'}}
  $logoutJob.Dispose()
 }
 # Deliver real native messages only to our isolated hidden test HWND.
 # No OS shutdown, broadcast, logoff, reboot or real Host process is used.
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo Desktop Commander Remote is connected'+[Environment]::NewLine+'echo windows-end-session'+[Environment]::NewLine+'ping.exe -n 30 127.0.0.1 > NUL'+[Environment]::NewLine)
 [void](Call-Host StartManagedCapture @($fake,$logs))
 Check (Wait-State 'Ready') 'new session ready for Windows notification test'
 Check ([string]::IsNullOrEmpty((Get-Field 'managedAuthFailure'))) 'new explicit owned launch resets prior terminal auth hold'
 $before=Read-Previous
 $action=[Delegate]::CreateDelegate([Action],$runtime,$runtime.GetType().GetMethod('ConfirmWindowsEndSession',$flags))
 $window=New-Object RdcOwnerEndSessionWindow -ArgumentList $action
 Check ($window.Handle -ne [IntPtr]::Zero -and -not [RdcEndSessionProbe]::IsWindowVisible($window.Handle) -and [RdcEndSessionProbe]::GetParent($window.Handle) -eq [IntPtr]::Zero) 'native notification window is hidden and top-level'
 $job=Get-Field 'managedProcess'
 $watch=[Diagnostics.Stopwatch]::StartNew()
 $reply=[RdcEndSessionProbe]::Send($window.Handle,0x11,[IntPtr]::Zero,[IntPtr]::Zero)
 Check ($reply.ToInt64() -eq 1 -and $watch.ElapsedMilliseconds -lt 1000 -and $job.Running) 'query immediately permits end-session without stopping Remote'
 [void][RdcEndSessionProbe]::Send($window.Handle,0x16,[IntPtr]::Zero,[IntPtr]::Zero)
 Check ($job.Running -and (Get-Field 'windowsEnding') -eq 0 -and (Read-Previous) -ceq $before -and (Test-Path -LiteralPath (Join-Path $logs 'CurrentSession'))) 'cancelled Windows end-session neither stops nor rotates'
 $watch.Restart()
 [void][RdcEndSessionProbe]::Send($window.Handle,0x16,[IntPtr]1,[IntPtr]::Zero)
 Check ($watch.ElapsedMilliseconds -lt 3000 -and -not $job.Running -and (Get-Field 'windowsEnding') -eq 1) 'confirmed notification stops verified Job within callback budget'
 Check ($null -eq (Get-Field 'managedLogSessions') -and -not (Test-Path -LiteralPath (Join-Path $logs 'CurrentSession')) -and (Read-Previous).Contains('windows-end-session')) 'confirmed shutdown drains then publishes successful session'
 $after=Read-Previous
 [void][RdcEndSessionProbe]::Send($window.Handle,0x16,[IntPtr]1,[IntPtr]::Zero)
 Check ((Read-Previous) -ceq $after) 'duplicate confirmation is idempotent'
 $denied=$false
 try{[void](Call-Host StartManagedCapture @($fake,$logs))}catch{$denied=$_.Exception.ToString().Contains('RC1_WINDOWS_ENDING')}
 Check $denied 'confirmed end-session denies new Remote launch'
 $window.Dispose();$window=$null
 # Fresh synthetic lifetime. An unaccepted authorization attempt must
 # preserve previous even if Windows ends the session while it is pending.
 Set-Field 'windowsEnding' 0
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo waiting for authentication'+[Environment]::NewLine+'ping.exe -n 30 127.0.0.1 > NUL'+[Environment]::NewLine)
 [void](Call-Host StartManagedCapture @($fake,$logs))
 Check (Wait-State 'AuthPending') 'unaccepted session waiting for authorization'
 $window=New-Object RdcOwnerEndSessionWindow -ArgumentList $action
 [void][RdcEndSessionProbe]::Send($window.Handle,0x16,[IntPtr]1,[IntPtr]([long]2147483648))
 Check ((Read-Previous) -ceq $after -and -not (Test-Path -LiteralPath (Join-Path $logs 'CurrentSession'))) 'confirmed logoff during failed/pending startup preserves previous'
 $window.Dispose();$window=$null
 # An in-flight action can hold Host gate. Confirmation never waits for it.
 Set-Field 'windowsEnding' 0
 [IO.File]::WriteAllText($fake,"@echo off"+[Environment]::NewLine+'echo Desktop Commander Remote is connected'+[Environment]::NewLine+'echo deferred-recovery'+[Environment]::NewLine+'ping.exe -n 30 127.0.0.1 > NUL'+[Environment]::NewLine)
 [void](Call-Host StartManagedCapture @($fake,$logs))
 Check (Wait-State 'Ready') 'accepted current before simulated shutdown contention'
 $job=Get-Field 'managedProcess'
 $window=New-Object RdcOwnerEndSessionWindow -ArgumentList $action
 $g=Get-Field 'gate'
 [Threading.Monitor]::Enter($g)
 try{
  $watch.Restart()
  [void][RdcEndSessionProbe]::Send($window.Handle,0x16,[IntPtr]1,[IntPtr]::Zero)
  Check ($watch.ElapsedMilliseconds -lt 1000 -and (Get-Field 'windowsEnding') -eq 1 -and $job.Running -and (Read-Previous) -ceq $after) 'busy gate defers to recovery without blocking end-session or shifting previous'
 }finally{[Threading.Monitor]::Exit($g)}
 # Model OS teardown AFTER callback: only stop the exact fixture Job, let
 # its pump drain, then release the session lease WITHOUT Host publication.
 Check ($job.StopOwnedOnly(10000)) 'simulated teardown drains fixture Job'
 $pump=Get-Field 'managedLogPump'
 Check ($pump.WaitForCompletion(3000) -and $pump.CleanEof) 'simulated teardown leaves committed raw parts'
 $store=Get-Field 'managedLogSessions'
 $store.Dispose();$job.Dispose()
 Set-Field 'managedLogSessions' $null;Set-Field 'managedLogPump' $null;Set-Field 'managedProcess' $null
 Check ((Read-Previous) -ceq $after -and (Test-Path -LiteralPath (Join-Path $logs 'CurrentSession'))) 'interrupted callback leaves recoverable current and intact previous'
 $recovered=New-Object RdcOwnerLogSessions -ArgumentList $logs
 try{$recovered.Recover()}finally{$recovered.Dispose()}
 Check ((Read-Previous).Contains('deferred-recovery') -and -not (Test-Path -LiteralPath (Join-Path $logs 'CurrentSession'))) 'next session store recovers accepted log after incomplete Windows shutdown'
 $window.Dispose();$window=$null
 Set-Field 'windowsEnding' 0;Set-Field 'managedMode' $false;Set-Field 'observedMode' $true
 $observedPrevious=Read-Previous
 $window=New-Object RdcOwnerEndSessionWindow -ArgumentList $action
 [void][RdcEndSessionProbe]::Send($window.Handle,0x16,[IntPtr]1,[IntPtr]::Zero)
 Check ((Read-Previous) -ceq $observedPrevious -and -not (Test-Path -LiteralPath (Join-Path $logs 'CurrentSession'))) 'observed mode cannot publish or modify owned session storage'

}finally{
 if($window){$window.Dispose()}
 $job=Get-Field 'managedProcess'
 $pump=Get-Field 'managedLogPump'
 $store=Get-Field 'managedLogSessions'
 $safe=$true
 if($job -and $job.HasStarted){
  try{$code=0;if(-not $job.TryGetCompletedExitCode([ref]$code)){$safe=$job.StopOwnedOnly(10000)}}catch{$safe=$false}
 }
 if($pump -and -not $pump.WaitForCompletion(3000)){$safe=$false}
 if(-not $safe){throw 'HOST_LOG_FIXTURE_SURVIVOR_RETAIN'}
 if($store){$store.Dispose()}
 if($job){$job.Dispose()}
 if([IO.Path]::GetFileName($root) -cnotmatch '^RDC-HOST-LOG-[a-f0-9]{32}$' -or [IO.Path]::GetDirectoryName($root) -cne [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd([char]92)){throw 'HOST_LOG_FIXTURE_SCOPE'}
 foreach($e in Get-ChildItem -LiteralPath $root -Force){
  if(($e.Attributes -band [IO.FileAttributes]::ReparsePoint) -or @('Logs','npx.cmd','emit-tail.ps1','tail.bin','logout-fixture.log') -cnotcontains $e.Name -or ($e.Name -cne 'Logs' -and $e.PSIsContainer)){throw 'HOST_LOG_FIXTURE_UNKNOWN'}
 }
 if([IO.Directory]::Exists($logs)){
  foreach($e in Get-ChildItem -LiteralPath $logs -Force){
   if(($e.Attributes -band [IO.FileAttributes]::ReparsePoint) -or @('CurrentSession','PreviousSession','RetiredSession','.rdc-session-lock-v1','Last unsuccessful sessions.log') -cnotcontains $e.Name){throw 'HOST_LOG_FIXTURE_UNKNOWN'}
   if($e.PSIsContainer){
    foreach($f in Get-ChildItem -LiteralPath $e.FullName -Force){
     if($f.PSIsContainer -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $f.Name -cnotmatch '^(\.rdc-(session|accepted)-v1|\d{4}-\d{2}-\d{2}_part-\d+\.log)$'){throw 'HOST_LOG_FIXTURE_UNKNOWN_PART'}
    }
   }
  }
 }
 [IO.Directory]::Delete($root,$true)
}
Write-Output ('RDC_HOST_LOG_PASS='+$pass)
