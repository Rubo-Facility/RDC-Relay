# NEXT-R05 pure policy fixture. No Windows notification, Remote, GUI or network.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$src=Join-Path $root 'Source'
$files=@('RdcOwnerWire.cs','RdcOwnerProcess.cs','RdcOwnerTicketStore.cs','RdcOwnerRemoteState.cs','RdcOwnerManagedProcess.cs','RdcOwnerLogParts.cs','RdcOwnerStartup.cs','RdcUiLanguage.cs','RdcOwnerRuntime.cs')|ForEach-Object{Join-Path $src $_}
Add-Type -Path $files -ReferencedAssemblies @('System.Core.dll','System.Web.Extensions.dll','System.Security.dll','System.Windows.Forms.dll','System.Drawing.dll','System.Management.dll','System.dll')
$n=0
function Check([bool]$ok,[string]$name){if(!$ok){throw ('FAIL '+$name)};$script:n++;'PASS '+$name}
$p=New-Object RdcOwnerNoticePolicy
function Observe([bool]$auth=$false,[bool]$recovery=$false,[bool]$enabled=$true,[bool]$available=$true){
 $p.Observe($auth,$recovery,$enabled,$available).ToString()
}
Check ((Observe) -ceq 'None') 'no terminal evidence is quiet'
Check ((Observe $true) -ceq 'AuthorizationRequired') 'confirmed terminal auth selects one notice'
Check ((Observe $true) -ceq 'None') 'repeated terminal evidence deduplicated'
Check ((Observe) -ceq 'None') 'transient missing evidence is quiet'
Check ((Observe $true) -ceq 'None') 'transient oscillation does not reopen incident'
Check ((Observe $false $true) -ceq 'None') 'generic failure cannot replay beneath latched auth'
$p.EndIncident()
Check ((Observe $false $true) -ceq 'RecoveryRequired') 'new terminal recovery incident'
Check ((Observe $false $true) -ceq 'None') 'recovery repeated ticks deduplicated'
Check ((Observe $true $true) -ceq 'AuthorizationRequired') 'higher priority auth can escalate once'
Check ((Observe $true $true) -ceq 'None') 'escalation does not repeat'
$p.EndIncident()
Check ((Observe $true $true) -ceq 'AuthorizationRequired') 'simultaneous incident coalesces to auth'
Check ((Observe $false $true) -ceq 'None') 'coalesced lower priority is not replayed'
$p.EndIncident()
Check ((Observe $true $false $false) -ceq 'None') 'disabled preference suppresses auth'
Check ((Observe $true) -ceq 'None') 'enabling does not replay suppressed auth'
$p.EndIncident()
Check ((Observe $false $true $false) -ceq 'None') 'disabled preference suppresses recovery'
Check ((Observe $false $true) -ceq 'None') 'enabling does not replay suppressed recovery'
$p.EndIncident()
Check ((Observe $true $true $true $false) -ceq 'None') 'presentation unavailable suppresses both'
Check ((Observe $true $true) -ceq 'None') 'availability restoration does not replay'
$p.EndIncident()
Check ((Observe $false $true $true $false) -ceq 'None') 'blocked recovery notice consumed'
Check ((Observe $true $true) -ceq 'AuthorizationRequired') 'new higher priority evidence still eligible'
$p.EndIncident()
Check ((Observe $false $true) -ceq 'RecoveryRequired') 'explicit new intent resets both categories'
# Mock a failing presentation sink without any shell or UI. Decision already consumed.
$attempts=0
try{$attempts++;throw 'synthetic sink failure'}catch{}
foreach($i in 1..1000){if((Observe $false $true) -cne 'None'){$attempts++}}
Check ($attempts -eq 1) 'failed sink cannot trigger repeated presentation'
$p.EndIncident()
Check ((Observe $true $false $false $false) -ceq 'None') 'shutdown with disabled preference is quiet'
Check ((Observe $false $true) -ceq 'None') 'auth priority survives suppression'
$p.EndIncident()
Check ((Observe) -ceq 'None') 'confirmed resolution alone is quiet'
Check ((Observe $true) -ceq 'AuthorizationRequired') 'new verified incident after resolution eligible'
# Per-user preference contract, but only on a fresh disposable root.
$prefRoot=Join-Path ([IO.Path]::GetTempPath()) ('RDC-R05-PREF-'+[Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($prefRoot)
try{
 $pref=Join-Path $prefRoot 'notifications.preference'
 Check ([RdcOwnerNoticePreference]::Enabled($pref)) 'missing valid preference defaults on'
 Check (![RdcOwnerNoticePreference]::Enabled('')) 'blank path fails closed'
 Check (![RdcOwnerNoticePreference]::Enabled('relative.preference')) 'relative path fails closed'
 Check (![RdcOwnerNoticePreference]::Enabled('C:relative.preference')) 'drive relative path fails closed'
 Check (![RdcOwnerNoticePreference]::Enabled('\\unreachable.invalid\share\notice')) 'nonlocal path refused before I/O'
 Check (![RdcOwnerNoticePreference]::Enabled($prefRoot)) 'directory cannot be a setting'
 [RdcOwnerNoticePreference]::Set($pref,$false)
 Check (([IO.File]::ReadAllText($pref) -ceq 'disabled-v1') -and ![RdcOwnerNoticePreference]::Enabled($pref)) 'disable persists exact marker'
 [RdcOwnerNoticePreference]::Set($pref,$true)
 Check (([IO.File]::ReadAllText($pref) -ceq 'enabled-v1') -and [RdcOwnerNoticePreference]::Enabled($pref)) 'atomic replacement enables setting'
 foreach($invalid in @('','ENABLED-v1','enabled-v1 ','unknown-v1',('x'*2048))){
  [IO.File]::WriteAllText($pref,$invalid,[Text.Encoding]::ASCII)
  Check (![RdcOwnerNoticePreference]::Enabled($pref)) 'malformed token fails closed'
 }
 $locked=[IO.File]::Open($pref,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
 try{Check (![RdcOwnerNoticePreference]::Enabled($pref)) 'unreadable locked marker fails closed'}finally{$locked.Dispose()}
 [RdcOwnerNoticePreference]::Set($pref,$true)
 Check ([RdcOwnerNoticePreference]::Enabled($pref)) 'explicit write repairs malformed token'
 $bad=Join-Path $pref 'child.preference'
 Check (![RdcOwnerNoticePreference]::Enabled($bad)) 'file ancestor fails closed'
 $denied=$false;try{[RdcOwnerNoticePreference]::Set($bad,$false)}catch{$denied=$true}
 Check ($denied -and [RdcOwnerNoticePreference]::Enabled($pref)) 'failed write leaves previous preference intact'
 $nested=Join-Path $prefRoot 'nested\notifications.preference'
 [RdcOwnerNoticePreference]::Set($nested,$false)
 Check (![RdcOwnerNoticePreference]::Enabled($nested)) 'missing safe parent created for explicit write'
 $target=Join-Path $prefRoot 'target';$link=Join-Path $prefRoot 'junction'
 [void][IO.Directory]::CreateDirectory($target)
 $targetPref=Join-Path $target 'notifications.preference'
 [IO.File]::WriteAllText($targetPref,'enabled-v1',[Text.Encoding]::ASCII)
 try{
  [void](New-Item -ItemType Junction -Path $link -Target $target -ErrorAction Stop)
  $redirected=Join-Path $link 'notifications.preference'
  Check (![RdcOwnerNoticePreference]::Enabled($redirected)) 'junction ancestor refused on read'
  $denied=$false;try{[RdcOwnerNoticePreference]::Set($redirected,$false)}catch{$denied=$true}
  Check ($denied -and [IO.File]::ReadAllText($targetPref) -ceq 'enabled-v1') 'junction write refused without target mutation'
 }finally{if(Test-Path -LiteralPath $link){[IO.Directory]::Delete($link)}}
 Check (@(Get-ChildItem -LiteralPath $prefRoot -Recurse -Filter '*.tmp').Count -eq 0) 'no temporary marker remains'
}finally{Remove-Item -LiteralPath $prefRoot -Recurse -Force}
"RDC_NOTICE_POLICY_PASS=$n FAIL=0"
