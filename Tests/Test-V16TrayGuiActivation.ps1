# RC1 G122: isolated Owner GUI activation contract; never launches Host or Remote.
# Windows PowerShell 5.1 STA; creates ONLY a hidden test Form with a synthetic title.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
$root=Split-Path -Parent $PSScriptRoot
$path=Join-Path $root 'Source\RdcOwnerRuntime.cs'
$src=[IO.File]::ReadAllText($path,[Text.Encoding]::UTF8)
$pass=0;$fail=0
function Check([bool]$ok,[string]$label){
 if($ok){$script:pass++;Write-Output ('PASS '+$label)}
 else{$script:fail++;Write-Output ('FAIL '+$label)}
}
Check ($src.Contains('gui.Refresh();') -and
 $src.Contains('gui.StartTime.ToUniversalTime().Ticks!=childBorn') -and
 $src.Contains('gui.SessionId!=childSession') -and
 $src.Contains('gui.Id!=childPid')) 'Host checks owned GUI identity and refreshes HWND before reuse'
Check ($src.Contains('FindOwnedWindow(childPid)') -and
 $src.Contains('OpenOwned(target,childPid)') -and
 $src.Contains('if(gui!=null)') -and
 $src.Contains('return; // verified live child: never launch a second GUI')) 'live window rediscovery cannot create second GUI'
$attentionStart=$src.IndexOf('if(result=="ATTENTION"){',[StringComparison]::Ordinal)
$attentionEnd=if($attentionStart -ge 0){$src.IndexOf('}else if(result=="NO_WINDOW")',$attentionStart,[StringComparison]::Ordinal)}else{-1}
$attentionBranch=if($attentionEnd -gt $attentionStart){$src.Substring($attentionStart,$attentionEnd-$attentionStart)}else{''}
Check ($src.Contains('FlashWindowEx(ref flash)') -and
 $src.Contains('return "ATTENTION";') -and
 $attentionBranch.Contains('Append("gui","foreground activation deferred to Windows")') -and
 -not $attentionBranch.Contains('NotifyGuiOpenIssue')) 'foreground denial only flashes taskbar without false already-open tray warning'
Check (-not $src.Contains('AttachThreadInput') -and
 -not $src.Contains('keybd_event') -and
 -not $src.Contains('SWP_TOPMOST') -and
 -not $src.Contains('SendKeys.Send')) 'no foreground theft, synthetic input, or persistent TopMost'
Check ($src.Contains('guiWindowWarned=true; // one check per GUI generation') -and
 $src.Contains('TotalSeconds>=RdcOwnerGuiStartupNotice.GraceSeconds') -and
 $src.Contains('if(RdcOwnerGuiStartupNotice.IsDue(guiSpawnUtc,DateTime.UtcNow,guiWindowWarned,false))') -and
 $src.Contains('if(RdcOwnerGuiStartupNotice.IsDue(guiSpawnUtc,DateTime.UtcNow,guiWindowWarned,hasOwnedWindow))') -and
 $src.Contains('TotalSeconds<8')) 'both startup probe and tray retry share an eight-second one-shot no-window warning gate'
$noticeStart=$src.IndexOf('public static class RdcOwnerGuiStartupNotice {',[StringComparison]::Ordinal)
$noticeEnd=$src.IndexOf('// Mirror of the GUI renderer, unchanged',$noticeStart,[StringComparison]::Ordinal)
if($noticeStart -lt 0 -or $noticeEnd -le $noticeStart){throw 'GUI_STARTUP_NOTICE_HELPER_MISSING'}
$noticeCode="using System;"+[Environment]::NewLine+$src.Substring($noticeStart,$noticeEnd-$noticeStart)
Add-Type -TypeDefinition $noticeCode
$now=[DateTime]::UtcNow
Check ([RdcOwnerGuiStartupNotice]::GraceSeconds -eq 8 -and
 -not [RdcOwnerGuiStartupNotice]::IsDue($now,$now,$false,$false) -and
 -not [RdcOwnerGuiStartupNotice]::IsDue($now,$now.AddMilliseconds(7999),$false,$false)) 'no premature warning on initial spawn or repeated tray click before 8 seconds'
Check ([RdcOwnerGuiStartupNotice]::IsDue($now,$now.AddSeconds(8),$false,$false) -and
 [RdcOwnerGuiStartupNotice]::IsDue($now,$now.AddSeconds(12),$false,$false)) 'missing HWND after 8 seconds qualifies for warning'
Check (-not [RdcOwnerGuiStartupNotice]::IsDue($now,$now.AddSeconds(8),$true,$false) -and
 -not [RdcOwnerGuiStartupNotice]::IsDue($now,$now.AddSeconds(8),$false,$true) -and
 -not [RdcOwnerGuiStartupNotice]::IsDue([DateTime]::MinValue,$now,$false,$false)) 'one-shot and visible/unknown GUI state never trigger false warning'
Check ($src.Contains('OpenGui();') -and
 $src.Contains('tray.DoubleClick+=(s,e)=>OpenGui();') -and
 $src.Contains('trayMenu=new RdcOwnerTrayMenu(HandleTrayMenuAction)') -and
 $src.Contains('if(command=="OPEN"){OpenGui();return;}') -and
 $src.Contains('reopenSignal.WaitOne(0)')) 'tray menu, tray double-click and launcher event retain common OpenGui route'
$start=$src.LastIndexOf('public static class RdcOwnerActivate {',[StringComparison]::Ordinal)
if($start -lt 0){throw 'ACTIVATION_HELPER_MISSING'}
$end=$src.IndexOf('// Multi-size PNG-backed Windows icons',$start,[StringComparison]::Ordinal)
if($end -lt $start){throw 'G122_ACTIVATION_HELPER_END_MISSING'}
$code="using System;"+[Environment]::NewLine+$src.Substring($start,$end-$start)
Add-Type -TypeDefinition $code -ReferencedAssemblies System.Windows.Forms,System.Drawing
Check ([RdcOwnerActivate]::OpenOwned([IntPtr]::Zero,$PID) -ceq 'NO_WINDOW') 'null HWND returns no-window status without side effects'
$native=[IO.File]::ReadAllText((Join-Path $root 'Source\remote-window.ps1'),[Text.Encoding]::UTF8)
$nativeStart=$native.IndexOf('public static class RdcNativeWindow {')
$nativeEnd=$native.IndexOf('public class RdcMenuColorTable',$nativeStart)
if($nativeStart -lt 0 -or $nativeEnd -le $nativeStart){throw 'NATIVE_MARKER_HELPER_MISSING'}
Add-Type -TypeDefinition ('using System;using System.Runtime.InteropServices;using System.Windows.Forms;'+$native.Substring($nativeStart,$nativeEnd-$nativeStart)+'public class RdcActivationFixtureForm : Form { public void RecreateForTest(){RecreateHandle();} }') -ReferencedAssemblies System.Windows.Forms,System.Drawing
$guiCode=[IO.File]::ReadAllText((Join-Path $root 'Source\rc1-owner-gui.ps1'),[Text.Encoding]::UTF8)
$hello=$guiCode.IndexOf("throw 'RC1_OWNER_SNAPSHOT_MISMATCH'")
$mark=$guiCode.IndexOf('[RdcNativeWindow]::RegisterOwnerMainWindow($form)')
Check ($hello -ge 0 -and $mark -gt $hello -and [regex]::Matches($guiCode,'RegisterOwnerMainWindow').Count -eq 1 -and [regex]::Matches($guiCode,'\$form.Text=Get-RdcOwnerMainCaption').Count -eq 2) 'marker is only on authenticated main form and initial/locale caption use common helper'
Check ($src.Contains('IntPtr target=RdcOwnerActivate.FindOwnedWindow(childPid);') -and -not $src.Contains('IntPtr target=gui.MainWindowHandle;')) 'visible HWND cannot bypass exact main form selector'
Add-Type -Path (Join-Path $root 'Source\RdcUiLanguage.cs') -ReferencedAssemblies System.dll,System.Core.dll,System.Web.Extensions.dll
. (Join-Path $root 'Source\rc1-owner-gui.ps1')
foreach($locale in @('ru-RU','en-US')){
 $script:ownerUiTexts=[RdcUiLanguage]::LoadResources((Join-Path $root 'Source'),$locale)
 $script:ownerObservedMode=$false;$script:ownerManagedMode=$true
 Check ((Get-RdcOwnerMainCaption) -ceq 'RDC Relay') ($locale+' managed main caption')
 $script:ownerObservedMode=$true;$script:ownerManagedMode=$false
 Check ((Get-RdcOwnerMainCaption) -ceq 'RDC Relay') ($locale+' observed main caption')
 $script:ownerObservedMode=$false
 $expected=if($locale -eq 'ru-RU'){'RDC Relay — режим проверки'}else{'RDC Relay — Test mode'}
 Check ((Get-RdcOwnerMainCaption) -ceq $expected) ($locale+' fake title retains visible test mode')
}
$script:ownerUiTexts=$null
Check ((Get-RdcOwnerMainCaption) -ceq 'RDC Relay — режим проверки') 'missing locale fallback still marks fake mode'
$fake=New-Object RdcActivationFixtureForm
$other=New-Object Windows.Forms.Form
try{
 $fake.Text='RDC Relay'
 $other.Text='RDC Relay'
 $fakeHandle=$fake.Handle
 $otherHandle=$other.Handle
 Check ($fakeHandle -ne [IntPtr]::Zero -and $otherHandle -ne [IntPtr]::Zero) 'hidden isolated WinForms test handles created'
 Check ([RdcOwnerActivate]::FindOwnedWindow($PID) -eq [IntPtr]::Zero) 'unmarked pre-HELLO and same-caption dialog rejected'
 [RdcNativeWindow]::RegisterOwnerMainWindow($fake)
 Check ([RdcOwnerActivate]::FindOwnedWindow($PID) -eq $fakeHandle) 'marked hidden main form selected, same-caption helper excluded'
 Check ([RdcOwnerActivate]::OpenOwned($otherHandle,$PID) -ceq 'NO_WINDOW') 'same-process same-caption modal cannot activate'
 Check ([RdcOwnerActivate]::OpenOwned($fakeHandle,($PID+17777)) -ceq 'NOT_OWNED') 'correct window cannot activate under spoofed GUI PID'
 Check ([RdcOwnerActivate]::FindOwnedWindow(($PID+17777)) -eq [IntPtr]::Zero) 'wrong PID does not allow title-only adoption'
 foreach($title in @('RDC Relay — Test mode','RDC Relay — режим проверки','RDC Relay')){
  $fake.Text=$title
  Check ([RdcOwnerActivate]::FindOwnedWindow($PID) -eq $fakeHandle) ('exact marked caption accepted: '+$title)
 }
 foreach($title in @('RDC Relay — About','RDC Relay extra','rdc relay','Unrelated helper window renamed')){
  $fake.Text=$title
  Check ([RdcOwnerActivate]::FindOwnedWindow($PID) -eq [IntPtr]::Zero) ('nonexact caption rejected: '+$title)
 }
 $fake.Text='RDC Relay'
 $fake.RecreateForTest()
 Check ([RdcOwnerActivate]::FindOwnedWindow($PID) -eq $fake.Handle) 'marker reapplied on WinForms handle recreation'
 [RdcNativeWindow]::RegisterOwnerMainWindow($other)
 Check ([RdcOwnerActivate]::FindOwnedWindow($PID) -eq [IntPtr]::Zero) 'ambiguous marked forms fail closed'
}finally{
 $other.Dispose()
 $fake.Dispose()
}
Write-Output ('RC1_GUI_ACTIVATION_CONTRACT_PASS='+$pass+' FAIL='+$fail)
if($fail){exit 1}
exit 0