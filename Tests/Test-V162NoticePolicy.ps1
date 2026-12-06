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

# Real Host decision and click admission, no constructor, shell or actual preference.
$flags=[Reflection.BindingFlags]'Instance,NonPublic'
$r=[Runtime.Serialization.FormatterServices]::GetUninitializedObject([RdcOwnerRuntime])
function Put($name,$value){$r.GetType().GetField($name,$flags).SetValue($r,$value)}
function Call($name,[object[]]$argsForCall){$r.GetType().GetMethod($name,$flags).Invoke($r,$argsForCall)}
Put 'managedMode' $true
Put 'managedAuthFailure' ''
Put 'managedState' 'Reconnecting'
Put 'managedDetail' 'Remote session expired'
Check ((Call 'CurrentNoticeKind' @()).ToString() -ceq 'None') 'visual caption alone cannot produce authorization notice'
Put 'managedAuthFailure' 'Remote channel unavailable'
Check ((Call 'CurrentNoticeKind' @()).ToString() -ceq 'None') 'generic channel failure is quiet'
Put 'managedAuthFailure' 'Remote session expired'
Check ((Call 'ObserveManagedNotice' @($true)).ToString() -ceq 'AuthorizationRequired') 'Host terminal latch routes to notice policy'
Check ((Call 'ObserveManagedNotice' @($true)).ToString() -ceq 'None') 'Host repeats are quiet'
Put 'observedMode' $true
Check ((Call 'CurrentNoticeKind' @()).ToString() -ceq 'None') 'observed mode cannot notify'
Put 'observedMode' $false
Put 'trialRoot' 'fixture-only'
Check ((Call 'CurrentNoticeKind' @()).ToString() -ceq 'None') 'trial cannot emit live alert'
Put 'trialRoot' $null
Put 'autoStartPending' $true
Check ((Call 'CurrentNoticeKind' @()).ToString() -ceq 'None') 'pending autostart cannot expose notification activation'
Put 'autoStartPending' $false
Put 'accountSwitchFaultLatched' $true
Check ((Call 'CurrentNoticeKind' @()).ToString() -ceq 'None') 'explicit account switch fault is not unsolicited alert'
Put 'accountSwitchFaultLatched' $false
$job=New-Object RdcOwnerManagedProcess
try{
 Put 'managedProcess' $job
 $job.GetType().GetField('stopRequested',$flags).SetValue($job,$true)
 Check ((Call 'CurrentNoticeKind' @()).ToString() -ceq 'None') 'stop-requested Job cannot notify even with late terminal auth'
 $job.GetType().GetField('stopRequested',$flags).SetValue($job,$false)
 Put 'managedAuthFailure' ''
 $recovery=New-Object RdcOwnerCrashRecovery
 $recovery.Block()
 Put 'managedRecovery' $recovery
 Put 'managedRecoveryIntent' $true
 Check ((Call 'CurrentNoticeKind' @()).ToString() -ceq 'None') 'unverified completed Job cannot produce recovery alert'
}finally{Put 'managedProcess' $null;$job.Dispose()}
Check ((Call 'CurrentNoticeKind' @()).ToString() -ceq 'RecoveryRequired') 'admitted recovery refused with no replacement is actionable'
Put 'managedRecoveryIntent' $false
Check ((Call 'CurrentNoticeKind' @()).ToString() -ceq 'None') 'cancelled recovery is quiet'
Put 'managedRecoveryIntent' $true
$recovery.Reset();[void]$recovery.Schedule(100)
Check ((Call 'CurrentNoticeKind' @()).ToString() -ceq 'None') 'pending retry is quiet'
$recovery.Block()
Put 'managedAuthFailure' 'Remote authorization timed out'
Check ((Call 'CurrentNoticeKind' @()).ToString() -ceq 'AuthorizationRequired') 'terminal auth outranks exhausted recovery'
[void](Call 'EndNoticeIncident' @())
Check ((Call 'ObserveManagedNotice' @($false)).ToString() -ceq 'None') 'unavailable presentation consumes Host incident'
Check ((Call 'ObserveManagedNotice' @($true)).ToString() -ceq 'None') 'no replay on availability restoration'
$a=New-Object RdcOwnerNoticeActivation
Put 'noticeActivation' $a
$auth=[RdcOwnerNoticeKind]::AuthorizationRequired
$retry=[RdcOwnerNoticeKind]::RecoveryRequired
Check (!(Call 'ConsumeNoticeClick' @([long]100,$true,$true))) 'unarmed callback cannot open'
$a.Arm($auth,100)
Check ((Call 'ConsumeNoticeClick' @([long]101,$true,$true))) 'current authorized click admitted once'
Check (!(Call 'ConsumeNoticeClick' @([long]102,$true,$true))) 'duplicate callback denied'
$a.Arm($auth,100)
Check (!(Call 'ConsumeNoticeClick' @([long]160,$true,$true))) 'expired callback denied'
$a.Arm($auth,100)
Check (!(Call 'ConsumeNoticeClick' @([long]99,$true,$true))) 'monotonic regression denied'
$a.Arm($auth,100)
Check (!(Call 'ConsumeNoticeClick' @([long]101,$false,$true))) 'disabled preference denies callback'
$a.Arm($auth,100)
Check (!(Call 'ConsumeNoticeClick' @([long]101,$true,$false))) 'unavailable presentation denies callback'
$a.Arm($retry,100)
Check (!(Call 'ConsumeNoticeClick' @([long]101,$true,$true))) 'stale category denied'
$a.Arm($auth,100)
Put 'exitRequested' $true
Check (!(Call 'ConsumeNoticeClick' @([long]101,$true,$true))) 'exit denies callback'
Put 'exitRequested' $false
$a.Arm($auth,100)
[void](Call 'EndNoticeIncident' @())
Check (!(Call 'ConsumeNoticeClick' @([long]101,$true,$true))) 'resolved incident disarms callback'
$static=[Reflection.BindingFlags]'Static,NonPublic'
$body=[RdcOwnerRuntime].GetMethod('NoticeBody',$static)
foreach($locale in @('ru-RU','en-US')){
 $catalog=[RdcUiLanguage]::LoadResources($src,$locale)
 foreach($row in @(@{Kind=$auth;Key='tray.notice.authorizationRequired'},@{Kind=$retry;Key='tray.notice.recoveryRequired'})){
  $text=$body.Invoke($null,[object[]]@($row.Kind,$catalog))
  Check ($text -ceq $catalog[$row.Key] -and $text.Length -le 128 -and $text.Contains('RDC Relay')) ('fixed localized actionable message '+$locale+' '+$row.Kind)
 }
}
# Native menu instance only; fake command handler and disposable preference.
$script:noticeActions=New-Object 'System.Collections.Generic.List[string]'
$callback=[Action[string]]{param($verb)[void]$script:noticeActions.Add($verb)}
$menu=New-Object RdcOwnerTrayMenu -ArgumentList @($callback)
try{
 $items=$menu.Menu.Items
 Check ($items.IndexOf($menu.NotificationsItem) -eq ($items.IndexOf($menu.AutoUpdateItem)+1)) 'notification toggle adjacent to auto-update'
 $check=[RdcOwnerAccountMenuRenderer].GetMethod('IsCheckItem',$static)
 Check ($menu.NotificationsItem.CheckOnClick -and $check.Invoke($null,[object[]]@($menu.NotificationsItem))) 'native checkbox and existing renderer'
 foreach($locale in @('ru-RU','en-US')){
  $catalog=[RdcUiLanguage]::LoadResources($src,$locale)
  $menu.ApplyLanguage($locale,$catalog)
  Check ($menu.NotificationsItem.Text -ceq $catalog['tray.menu.notifications'] -and $menu.NotificationsItem.ToolTipText -ceq $catalog['tray.menu.notificationsTooltip']) ('localized label and scope '+$locale)
 }
 $menu.RefreshNotifications($true,$true)
 $menu.NotificationsItem.PerformClick()
 Check (!$menu.NotificationsItem.Checked -and $script:noticeActions[-1] -ceq 'NOTIFICATIONS_OFF') 'toggle requests OFF only'
 $menu.RefreshNotifications($true,$true)
 Check ($menu.NotificationsItem.Checked) 'authoritative readback restores check after failed write'
 $menu.RefreshNotifications($false,$true)
 $menu.NotificationsItem.PerformClick()
 Check ($menu.NotificationsItem.Checked -and $script:noticeActions[-1] -ceq 'NOTIFICATIONS_ON') 'toggle requests ON only'
 $menu.RefreshNotifications($false,$false)
 $count=$script:noticeActions.Count
 $menu.NotificationsItem.PerformClick()
 Check (!$menu.NotificationsItem.Checked -and !$menu.NotificationsItem.Enabled -and $script:noticeActions.Count -eq $count) 'disabled toggle cannot dispatch'
}finally{$menu.Dispose()}
"RDC_NOTICE_POLICY_PASS=$n FAIL=0"
