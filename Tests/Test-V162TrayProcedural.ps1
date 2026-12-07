# NEXT-R07 candidate raster differential. No Host, Remote, GUI, or shell icon.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$src=Join-Path $root 'Source'
$kit=Join-Path $root 'Assets\TrayV04Final'
$files=@('RdcOwnerWire.cs','RdcOwnerProcess.cs','RdcOwnerTicketStore.cs','RdcOwnerRemoteState.cs','RdcOwnerManagedProcess.cs','RdcOwnerLogParts.cs','RdcOwnerStartup.cs','RdcUiLanguage.cs','RdcOwnerRuntime.cs')|ForEach-Object{Join-Path $src $_}
Add-Type -Path $files -ReferencedAssemblies @('System.Core.dll','System.Web.Extensions.dll','System.Security.dll','System.Windows.Forms.dll','System.Drawing.dll','System.Management.dll','System.dll')
$n=0
function Check([bool]$ok,[string]$name){if(!$ok){throw ('FAIL '+$name)};$script:n++;'PASS '+$name}
$refs=@{'ready-16.svg'='CBCD4991AAA563A96D0B412027B4E767AFA63DDC4471579B29C80FBB61C6D02D';'ready-20.svg'='4BCA1FE4E65E8C2174D518D8B3721C6B51DF79B7637FB6E6179D268FA73F4F8E';'ready-32.svg'='6BC5677335E396BC5C2A0175F0C668A3EF9CB437E1ECF3355188178A1E5C5692'}
foreach($name in $refs.Keys){
 Check ((Get-FileHash -LiteralPath (Join-Path $root "docs\dev\design\R07-SVG-Reference\$name")).Hash -ceq $refs[$name]) "source SVG hash $name"
}
$sizes=@(16,20,24,32,40,48,64)
foreach($s in $sizes){Check ([RdcOwnerTrayProcedural]::SupportsSize($s)) "approved size $s"}
foreach($s in @(-1,0,15,17,21,31,65,256,2147483647)){
 Check (-not [RdcOwnerTrayProcedural]::SupportsSize($s)) "unapproved size rejected $s"
}
foreach($bad in @('', 'working-00','working-36','working-1','connecting-mix-0','authorization-mix-075','READY','../ready')){
 $rejected=$false
 try{$b=[RdcOwnerTrayProcedural]::Render(16,$bad);$b.Dispose()}catch{if($_.Exception.InnerException -is [ArgumentException]){$rejected=$true}else{throw}}
 Check $rejected "unknown frame rejected '$bad'"
}
$rejected=$false
try{$b=[RdcOwnerTrayProcedural]::Render(17,'ready');$b.Dispose()}catch{if($_.Exception.InnerException -is [ArgumentOutOfRangeException]){$rejected=$true}else{throw}}
Check $rejected 'Render rejects unsupported DPI size'
# Compare exact embedded PNGs, not Windows' ICO selection/rescaling.
$helper=@'
using System;
using System.IO;
using System.Drawing;
public static class R07RasterProbe {
 public static double[] Compare(Bitmap candidate,byte[] ico,int index,int size){
  int offset=6+index*16;
  if(ico[offset]!=size||ico[offset+1]!=size)throw new InvalidDataException("ICO_SIZE");
  int len=BitConverter.ToInt32(ico,offset+8),pos=BitConverter.ToInt32(ico,offset+12);
  using(var stream=new MemoryStream(ico,pos,len,false))
  using(var original=new Bitmap(stream)){
   if(original.Width!=size||original.Height!=size||candidate.Width!=size||candidate.Height!=size)throw new InvalidDataException("RASTER_SIZE");
   double alpha=0,black=0,white=0,intersection=0,union=0;
   int refCore=0,candidateCore=0,refBottom=0,candidateBottom=0,opaqueCount=0,opaqueDiff=0;
   for(int y=0;y<size;y++)for(int x=0;x<size;x++){
    Color a=original.GetPixel(x,y),b=candidate.GetPixel(x,y);
    alpha+=Math.Abs(a.A-b.A);
    if(a.A>=128&&b.A>=128)intersection++;
    if(a.A>=128||b.A>=128)union++;
    if(a.A==255){refCore++;if(b.A==255){opaqueCount++;if(a.ToArgb()!=b.ToArgb())opaqueDiff++;}}
    if(b.A==255)candidateCore++;
    if(x==size/2&&y==size*50/64){refBottom=a.A;candidateBottom=b.A;}
    double av=a.A/255.0,bv=b.A/255.0;
    int[] ac={a.R,a.G,a.B},bc={b.R,b.G,b.B};
    for(int k=0;k<3;k++){
     black+=Math.Abs(ac[k]*av-bc[k]*bv);
     white+=Math.Abs(ac[k]*av+255*(1-av)-bc[k]*bv-255*(1-bv));
    }
   }
   return new[]{alpha/(size*size),black/(size*size*3),white/(size*size*3),intersection/Math.Max(1,union),refCore,candidateCore,refBottom,candidateBottom,opaqueCount,opaqueDiff,original.GetPixel(size/2,size*14/64).ToArgb(),candidate.GetPixel(size/2,size*14/64).ToArgb(),original.GetPixel(size/2,size*50/64).ToArgb(),candidate.GetPixel(size/2,size*50/64).ToArgb()};
  }
 }
}
'@
Add-Type -TypeDefinition $helper -ReferencedAssemblies @('System.Drawing.dll','System.dll')
Check ((Get-FileHash -LiteralPath (Join-Path $kit 'manifest.json')).Hash -ceq '27DA99E8E1F8AFC9373AE28345EBB15CC12A90FB503EE7330F5CFF83BF2A733A') 'approved manifest hash'
$manifest=Get-Content -LiteralPath (Join-Path $kit 'manifest.json') -Raw -Encoding UTF8|ConvertFrom-Json
Check (@($manifest.assets).Count -eq 49) '49 approved frame references'
$results=New-Object 'System.Collections.Generic.List[object]'
foreach($a in $manifest.assets){
 $path=Join-Path $kit $a.ico
  Check ((Get-FileHash -LiteralPath $path).Hash -ieq $a.sha256) "approved ICO hash $($a.name)"
 $ico=[IO.File]::ReadAllBytes($path)
 for($i=0;$i -lt $sizes.Count;$i++){
  $s=$sizes[$i]
  $b=[RdcOwnerTrayProcedural]::Render($s,$a.name)
  try{$m=[R07RasterProbe]::Compare($b,$ico,$i,$s)}finally{$b.Dispose()}
  if($m[4] -le 0 -or $m[5] -le 0 -or $m[6] -le 0 -or $m[7] -le 0){throw "empty raster $($a.name) $s"}
  $results.Add([pscustomobject]@{Size=$s;Frame=$a.name;Alpha=$m[0];Black=$m[1];White=$m[2];IoU=$m[3];RefBottom=$m[6];CandidateBottom=$m[7];Opaque=$m[8];OpaqueDiff=$m[9];RefTopColor=$m[10];TopColor=$m[11];RefBottomColor=$m[12];BottomColor=$m[13]})
 }
}
Check ($results.Count -eq 343) 'all 343 exact size/frame PNG references rendered and measured'
Check (@($results|Where-Object {$_.Opaque -le 0 -or $_.OpaqueDiff -ne 0}).Count -eq 0) 'all shared fully opaque pixels match approved colors across 343 rasters'
foreach($s in $sizes){
 $rows=@($results|Where-Object Size -eq $s)
 $a=($rows|Measure-Object Alpha -Average -Maximum);$b=($rows|Measure-Object Black -Maximum);$w=($rows|Measure-Object White -Maximum);$i=($rows|Measure-Object IoU -Minimum)
 $d=($rows|Measure-Object OpaqueDiff -Sum).Sum;$o=($rows|Measure-Object Opaque -Sum).Sum
 'DIFF size={0} meanAlpha={1:F3} maxFrameAlpha={2:F3} maxBlack={3:F3} maxWhite={4:F3} minIoU={5:F4} opaqueRGBDiff={6}/{7}' -f $s,$a.Average,$a.Maximum,$b.Maximum,$w.Maximum,$i.Minimum,$d,$o
}
$working=@($results|Where-Object {$_.Size -eq 64 -and $_.Frame -like 'working-*'})
'ALPHA64 '+(($working|ForEach-Object{"$($_.Frame):$($_.RefBottom)/$($_.CandidateBottom)"}) -join ' ')
Check (@($working|Where-Object {$_.RefBottom -ne $_.CandidateBottom}).Count -eq 0) 'all 36 approved pulse alpha samples match at 64px'
$static64=@($results|Where-Object {$_.Size -eq 64 -and ($_.Frame -notlike 'working-*' -or $_.Frame -eq 'working-static')})
Check (@($static64|Where-Object {$_.RefTopColor -ne $_.TopColor -or $_.RefBottomColor -ne $_.BottomColor}).Count -eq 0) 'all solid core colors match at 64px'
# Raster metrics are characterization only, not an assertion of visual parity.
# Actual Win32 Icon loading, but no NotifyIcon or window is created.
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class R07GuiResources {
 [DllImport("user32.dll")] public static extern int GetGuiResources(IntPtr process,int flag);
}
'@
$proc=[Diagnostics.Process]::GetCurrentProcess()
function Resources {
 $proc.Refresh()
 [pscustomobject]@{Gdi=[R07GuiResources]::GetGuiResources($proc.Handle,0);User=[R07GuiResources]::GetGuiResources($proc.Handle,1);Private=$proc.PrivateMemorySize64}
}
$names=@($manifest.assets|ForEach-Object{$_.name})
$cache=New-Object RdcOwnerTrayProceduralCache(16)
try{
 Check ($cache.Count -eq 49 -and $cache.Size -eq 16) 'one finite 49-frame 16px cache'
 $known=@{}
 foreach($frame in $names){
  $icon=$cache.Get($frame)
  if($icon.Width -ne 16 -or $icon.Height -ne 16 -or $icon.Handle -eq [IntPtr]::Zero){throw "icon load failed $frame"}
  $known[$frame]=$icon
 }
 Check ($known.Count -eq 49) 'all cached frames are real Win32 Icon objects at requested size'
 $before=Resources
 $sw=[Diagnostics.Stopwatch]::StartNew()
 for($j=0;$j -lt 10000;$j++){
  $frame=$names[$j%49]
  if(-not [Object]::ReferenceEquals($known[$frame],$cache.Get($frame))){throw 'cache recreated an Icon'}
 }
 $sw.Stop()
 $after=Resources
 Check ($cache.Count -eq 49) '10000 lookups keep finite cache and reference identity'
 Check ($after.Gdi-$before.Gdi -le 5 -and $after.User-$before.User -le 5) '10000 lookups retain bounded GDI/USER resources'
 "CACHE_LOOKUPS ms=$($sw.ElapsedMilliseconds) GDI=$($before.Gdi)/$($after.Gdi) USER=$($before.User)/$($after.User) privateBytes=$($before.Private)/$($after.Private)"
 $rejected=$false
 try{[void]$cache.Get('invalid')}catch{if($_.Exception.InnerException -is [ArgumentException]){$rejected=$true}else{throw}}
 Check ($rejected -and $cache.Count -eq 49) 'unknown key cannot grow cache'
}finally{$known.Clear();$cache.Dispose();$cache.Dispose()}
Check ($cache.Count -eq 0) 'cache disposes idempotently'
$rejected=$false
try{[void]$cache.Get('ready')}catch{if($_.Exception.InnerException -is [ObjectDisposedException]){$rejected=$true}else{throw}}
Check $rejected 'disposed cache rejects borrowing'
$before=Resources
foreach($s in @(16,20,24,32,40,48,64,16,64,20,16)){
 $sw=[Diagnostics.Stopwatch]::StartNew()
 $cache=New-Object RdcOwnerTrayProceduralCache($s)
 try{
  if($cache.Count -ne 49 -or $cache.Get('working-18').Size.Width -ne $s){throw 'cache size mismatch'}
  foreach($frame in $names){[void]$cache.Get($frame).Handle}
  $sw.Stop()
  "CACHE_BUILD size=$s ms=$($sw.ElapsedMilliseconds)"
  if($s -eq 64){
   $b=$cache.Get('working-18').ToBitmap()
   try{Check ($b.GetPixel(32,50).A -eq 115) 'cached native Icon retains minimum pulse alpha at 64px'}finally{$b.Dispose()}
  }
 }finally{$cache.Dispose()}
}
$after=Resources
Check ($after.Gdi-$before.Gdi -le 5 -and $after.User-$before.User -le 5) '11 size-specific cache lifetimes retain bounded native resources'
"CACHE_LIFETIME GDI=$($before.Gdi)/$($after.Gdi) USER=$($before.User)/$($after.User) privateBytes=$($before.Private)/$($after.Private)"
$cache=New-Object RdcOwnerTrayProceduralCache(16)
try{
 foreach($state in @('connecting','auth','working','ready','fault','offline')){
  foreach($t in @(0,679,680,719,720,759,760,799,800,1479,1480,1519,1520,1559,1560,1599,1600,1749,1750,1799,1800,100000)){
   foreach($motion in @($true,$false)){
    $frame=[RdcOwnerTrayVisual]::Frame($state,$motion,$t)
    if($cache.Get($frame).Width -ne 16){throw 'existing phase mapping missing'}
   }
  }
  Check $true "existing phase mapping resolves to cached frames: $state"
 }
}finally{$cache.Dispose()}
# Production DPI selection and cache switch contract. No visible tray icon.
Check ([RdcOwnerTrayDpi]::SelectSize(24,16,20) -eq 24) 'confirmed notification metric wins over system metric'
Check ([RdcOwnerTrayDpi]::SelectSize(0,24,16) -eq 24) 'transient missing notification rectangle retains confirmed size'
Check ([RdcOwnerTrayDpi]::SelectSize(0,0,20) -eq 20) 'before shell confirmation use system metric'
Check ([RdcOwnerTrayDpi]::SelectSize(129,0,0) -eq 16) 'invalid metrics use bounded default'
Check ([RdcOwnerTrayDpi]::SelectSize(28,16,20) -eq 28) 'valid but unapproved geometry size is retained for legacy fallback'
# Real finite sets with injected factory/sink faults. Test ordering and
# no retry storm using object lifetime, not a private process or shell.
$script:created=New-Object 'System.Collections.Generic.List[RdcOwnerTrayProceduralCache]'
$script:procAttempts=0;$script:legacyAttempts=0;$script:assignAttempts=0
$script:failProc=$false;$script:failLegacy=$false;$script:failAssign=0
$script:shown=$null;$script:mustBeAlive=$null;$script:aliveAtAssign=$false
$procFactory=[Func[int,IRdcOwnerTrayIconSet]]{
 param($size)
 $script:procAttempts++
 if($script:failProc){throw 'injected procedural allocation'}
 $set=New-Object RdcOwnerTrayProceduralCache($size)
 $script:created.Add($set)
 return $set
}
$legacyFactory=[Func[int,IRdcOwnerTrayIconSet]]{
 param($size)
 $script:legacyAttempts++
 if($script:failLegacy){throw 'injected legacy allocation'}
 $set=New-Object RdcOwnerTrayProceduralCache($size)
 $script:created.Add($set)
 return $set
}
$sink=[Action[Drawing.Icon]]{
 param($icon)
 $script:assignAttempts++
 if($script:mustBeAlive){$script:aliveAtAssign=$script:mustBeAlive.Count -eq 49}
 $script:shown=$icon
 if($script:failAssign -gt 0){$script:failAssign--;throw 'injected assignment after target changed'}
}
$select=New-Object RdcOwnerTrayFrameSelection($procFactory,$legacyFactory,$sink,[Drawing.SystemIcons]::Information)
try{
 $select.Present(16,'working-18')
 $old=$script:created[0];$first=$script:shown
 Check ($select.ActiveSize -eq 16 -and $select.IsProcedural -and $old.Count -eq 49) 'first supported size selects procedural set'
 $calls=$script:assignAttempts
 $select.Present(16,'working-18')
 Check ($script:assignAttempts -eq $calls -and [Object]::ReferenceEquals($first,$script:shown)) 'same size and frame do not reassign icon'
 $script:mustBeAlive=$old
 $select.Present(20,'working-18')
 Check ($select.ActiveSize -eq 20 -and $script:aliveAtAssign -and $old.Count -eq 0) 'replacement assigned while old cache alive then old retired'
 Check ([Object]::ReferenceEquals($script:created[1].Get('working-18'),$script:shown)) 'DPI switch presents same exact phase key'
 $script:mustBeAlive=$null
 $script:failProc=$true
 $select.Present(24,'working-18')
 Check ($select.ActiveSize -eq 24 -and !$select.IsProcedural -and $script:legacyAttempts -eq 1) 'procedural allocation failure selects fallback factory'
 $script:failLegacy=$true
 $pc=$script:procAttempts;$lc=$script:legacyAttempts
 $select.Present(32,'working-17')
 Check ($select.ActiveSize -eq 24 -and [Object]::ReferenceEquals($script:created[2].Get('working-17'),$script:shown)) 'both allocations fail but prior valid cache continues animation'
 for($i=0;$i -lt 100;$i++){$select.Present(32,'working-17')}
 Check ($script:procAttempts -eq $pc+1 -and $script:legacyAttempts -eq $lc+1) 'same failed size does not allocate on every tick'
 $script:failProc=$false;$script:failLegacy=$false
 $script:failAssign=1
 $select.Present(40,'working-17')
 Check ($select.ActiveSize -eq 40 -and !$select.IsProcedural -and $script:created[3].Count -eq 0) 'assignment failure rolls back then selects fallback and disposes failed candidate'
 Check ([Object]::ReferenceEquals($script:created[4].Get('working-17'),$script:shown)) 'fallback assignment remains on original phase'
 $script:failAssign=2
 $failed=$false
 try{$select.Present(48,'ready')}catch{$failed=$true}
 Check ($failed -and $script:created[4].Count -eq 49 -and $script:created[5].Count -eq 49) 'failed assignment and rollback retain both borrowed sets until owner detaches'
 $pc=$script:procAttempts
 $failed=$false
 try{$select.Present(64,'ready')}catch{$failed=$true}
 Check ($failed -and $script:procAttempts -eq $pc) 'uncertain target blocks further allocation'
}finally{$script:shown=$null;$select.Dispose();$select.Dispose()}
Check (@($script:created|Where-Object Count -ne 0).Count -eq 0) 'owner detaches before disposing all retained sets'
# Startup assignment failure can also recover through the legacy path.
$script:failAssign=1;$script:failProc=$false;$script:failLegacy=$false
$select=New-Object RdcOwnerTrayFrameSelection($procFactory,$legacyFactory,$sink,[Drawing.SystemIcons]::Information)
try{
 $select.Present(16,'ready')
 Check ($select.ActiveSize -eq 16 -and !$select.IsProcedural) 'initial assignment failure restores initial icon and uses fallback'
}finally{$script:shown=$null;$select.Dispose()}
# Exercise actual RdcOwnerTrayVisual on a private invisible NotifyIcon.
# Inject only the size observation into the existing Advance route; never
# make it visible or touch a real notification-area icon.
$notify=New-Object Windows.Forms.NotifyIcon
$visual=$null
try{
 Check ([RdcOwnerTrayDpi]::TryNotificationSize($notify) -eq 0) 'hidden private NotifyIcon has no confirmed shell metric'
 $notify.Icon=[Drawing.SystemIcons]::Information
 $visual=[RdcOwnerTrayVisual]::Load($src,$notify)
 $snapshot=New-Object 'System.Collections.Generic.Dictionary[string,object]'
 $snapshot['state']='Ready';$snapshot['toolActivity']='working'
 $visual.Update($snapshot)
 $f=[Reflection.BindingFlags]'Instance,NonPublic'
 $type=$visual.GetType()
 $route=$type.GetField('frames',$f).GetValue($visual)
 $phase=$type.GetField('phase',$f).GetValue($visual)
 $gate=$type.GetField('phaseGate',$f).GetValue($visual)
 $metric=$type.GetField('desiredSize',$f)
 $next=$type.GetField('nextMetricQueryMs',$f)
 $next.SetValue($visual,[long]::MaxValue)
 $metric.SetValue($visual,[int]16);$visual.Advance()
 Check ($route.ActiveSize -eq 16 -and $route.IsProcedural -and $notify.Icon.Width -eq 16) 'production Advance uses procedural 16px native Icon'
 $visual.SetRemainingPercent(73)
 $tip=$notify.Text
 $beforePhase=$phase.ElapsedMilliseconds
 $metric.SetValue($visual,[int]20);$visual.Advance()
 Check ($route.ActiveSize -eq 20 -and $route.IsProcedural -and $notify.Icon.Width -eq 20) 'production Advance changes actual private icon to 20px'
 Check ($phase.ElapsedMilliseconds -ge $beforePhase -and $gate.Visible -eq 'working' -and $notify.Text -ceq $tip) 'DPI switch preserves clock, visible state and quota caption'
 $metric.SetValue($visual,[int]28);$visual.Advance()
 Check ($route.ActiveSize -eq 28 -and !$route.IsProcedural -and $notify.Icon.Handle -ne [IntPtr]::Zero) 'unapproved 28px uses actual attested legacy icon set'
 $metric.SetValue($visual,[int]24);$visual.Advance()
 Check ($route.ActiveSize -eq 24 -and $route.IsProcedural -and $notify.Icon.Width -eq 24) 'return from legacy selects procedural size without changing semantics'
 Check (!$notify.Visible -and $notify.Text -ceq $tip) 'private fixture remains invisible and caption unchanged'
}finally{
 $notify.Visible=$false;$notify.Dispose()
 if($visual){$visual.Dispose()}
}
# NEXT-R07 attention: R05 owns admission, this object only owns one
# bounded presentation lease. Fake sink never invokes Win32 or any GUI.
$script:attentionCalls=New-Object 'System.Collections.Generic.List[string]'
$script:attentionThrow=$false;$script:attentionRefuse=$false
$sink=[Func[IntPtr,bool,bool]]{
 param($handle,$start)
 $script:attentionCalls.Add(("{0}:{1}" -f $handle.ToInt64(),$start))
 if($start -and $script:attentionThrow){throw 'injected native signal failure'}
 return (-not $script:attentionRefuse)
}
$attention=New-Object RdcOwnerTaskbarAttention
$first=[IntPtr]101;$replacement=[IntPtr]202
$policy=New-Object RdcOwnerNoticePolicy
Check (!$attention.Request([IntPtr]::Zero,100,$sink) -and $script:attentionCalls.Count -eq 0) 'absent GUI never issues taskbar attention'
$kind=$policy.Observe($false,$true,$true,$true)
Check ($kind -eq [RdcOwnerNoticeKind]::RecoveryRequired -and $attention.Request($first,100,$sink)) 'R05 recovery decision admits one bounded attention request'
foreach($i in 1..1000){
 $kind=$policy.Observe($false,$true,$true,$true)
 if($kind -ne [RdcOwnerNoticeKind]::None){[void]$attention.Request($first,101,$sink)}
 $attention.Reconcile($first,101,$sink)
}
Check ($script:attentionCalls.Count -eq 1 -and $attention.Active -eq $first) 'repeated ticks do not flash again'
$kind=$policy.Observe($true,$true,$true,$true)
Check ($kind -eq [RdcOwnerNoticeKind]::AuthorizationRequired -and !$attention.Request($first,102,$sink) -and $script:attentionCalls.Count -eq 1) 'R05 escalation does not overlap an active flash lease'
$attention.Reconcile([IntPtr]::Zero,103,$sink)
Check ($attention.Active -eq [IntPtr]::Zero -and $script:attentionCalls[-1] -eq '101:False') 'focus resolution or unavailable context cancels attention once'
$count=$script:attentionCalls.Count
$attention.Cancel($sink)
Check ($script:attentionCalls.Count -eq $count) 'cancel idempotent and cannot cancel later explicit activation fallback'
Check ($policy.Observe($true,$true,$true,$true) -eq [RdcOwnerNoticeKind]::None) 'foreground loss or new HWND cannot replay consumed incident'
$policy.EndIncident()
Check ($policy.Observe($true,$false,$false,$true) -eq [RdcOwnerNoticeKind]::None -and $policy.Observe($true,$false,$true,$true) -eq [RdcOwnerNoticeKind]::None) 'notifications disabled and re-enabled do not replay attention'
$policy.EndIncident()
Check ($policy.Observe($true,$false,$true,$false) -eq [RdcOwnerNoticeKind]::None -and $policy.Observe($true,$false,$true,$true) -eq [RdcOwnerNoticeKind]::None) 'power or unavailable presentation suppression is not replayed'
[void]$attention.Request($first,200,$sink)
$attention.Reconcile($replacement,201,$sink)
Check ($attention.Active -eq [IntPtr]::Zero -and $script:attentionCalls[-1] -eq '101:False') 'replacement target cancels old lease, never automatically flashes replacement'
[void]$attention.Request($first,300,$sink)
$attention.Reconcile($first,359,$sink)
Check ($attention.Active -eq $first) 'finite lease not prematurely expired'
$attention.Reconcile($first,360,$sink)
Check ($attention.Active -eq [IntPtr]::Zero -and $script:attentionCalls[-1] -eq '101:False') 'lease expires after 60 monotonic seconds'
[void]$attention.Request($first,400,$sink)
$attention.Reconcile($first,399,$sink)
Check ($attention.Active -eq [IntPtr]::Zero) 'monotonic regression cancels lease'
$script:attentionRefuse=$true
Check (!$attention.Request($first,500,$sink) -and $attention.Active -eq [IntPtr]::Zero) 'native stale identity refusal does not retain lease'
$script:attentionRefuse=$false;$script:attentionThrow=$true
Check (!$attention.Request($first,501,$sink) -and $attention.Active -eq [IntPtr]::Zero -and $script:attentionCalls[-1] -eq '101:False') 'signal exception attempts bounded cleanup and clears lease'
$script:attentionThrow=$false
# Host route without constructor, visible window, actual preference or IPC.
$hostFixture=[Runtime.Serialization.FormatterServices]::GetUninitializedObject([RdcOwnerRuntime])
$flags=[Reflection.BindingFlags]'Instance,NonPublic'
$ht=$hostFixture.GetType()
function HostPut($name,$value){$ht.GetField($name,$flags).SetValue($hostFixture,$value)}
function HostCall($name,[object[]]$argsForCall){$ht.GetMethod($name,$flags).Invoke($hostFixture,$argsForCall)}
HostPut 'managedMode' $true
HostPut 'managedAuthFailure' 'Remote session expired'
$kind=HostCall 'ObserveManagedNotice' @($true)
Check ($kind -eq [RdcOwnerNoticeKind]::AuthorizationRequired) 'actual Host selects R05 decision for terminal auth'
[void](HostCall 'RequestTaskbarAttention' @($kind))
Check ($null -eq $ht.GetField('taskbarAttention',$flags).GetValue($hostFixture)) 'actual Host cannot create attention lease without authenticated existing GUI'
Check ((HostCall 'ObserveManagedNotice' @($true)) -eq [RdcOwnerNoticeKind]::None) 'actual Host does not replay decision when GUI absent'
# Native rejection fixture: private invisible Form only; never show/activate.
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class R07AttentionFixture {
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern bool SetProp(IntPtr h,string name,IntPtr data);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern IntPtr RemoveProp(IntPtr h,string name);
}
'@
$form=New-Object Windows.Forms.Form
$form.Text='RDC Relay'
$form.ShowInTaskbar=$false
$hwnd=$form.Handle
$pidNow=[Diagnostics.Process]::GetCurrentProcess().Id
$marker='RdcRelay.AuthenticatedMainWindow.v1'
try{
 Check (![RdcOwnerActivate]::CanSignalBackgroundAttention($hwnd,$pidNow)) 'unmarked same-caption HWND is refused'
 Check ([R07AttentionFixture]::SetProp($hwnd,$marker,[IntPtr]1)) 'private test HWND carries marker'
 Check (![RdcOwnerActivate]::CanSignalBackgroundAttention($hwnd,$pidNow)) 'marked hidden HWND is refused'
 Check (![RdcOwnerActivate]::SignalBackgroundAttention($hwnd,$pidNow,$true)) 'hidden HWND cannot issue start flash'
 Check (![RdcOwnerActivate]::SignalBackgroundAttention($hwnd,$pidNow+1,$true) -and ![RdcOwnerActivate]::SignalBackgroundAttention($hwnd,$pidNow+1,$false)) 'foreign PID cannot start or stop flash'
 Check (!$form.Visible) 'fixture remains invisible'
}finally{[void][R07AttentionFixture]::RemoveProp($hwnd,$marker);$form.Dispose()}
Check (![RdcOwnerActivate]::SignalBackgroundAttention($hwnd,$pidNow,$true) -and ![RdcOwnerActivate]::SignalBackgroundAttention($hwnd,$pidNow,$false)) 'destroyed HWND cannot start or stop flash'
# Structural guards cover actual connection points; positive native visible
# shell feedback remains a separate disposable Windows guest acceptance gate.
$raw=Get-Content (Join-Path $src 'RdcOwnerRuntime.cs') -Raw
$advance=$raw.Substring($raw.IndexOf(' void AdvanceManagedNotice(){'),$raw.IndexOf(' bool ConsumeNoticeClick(')-$raw.IndexOf(' void AdvanceManagedNotice(){'))
Check (([regex]::Matches($advance,'ObserveManagedNotice\(')).Count -eq 1 -and $advance.IndexOf('ObserveManagedNotice(allowed)') -lt $advance.IndexOf('RequestTaskbarAttention(kind)')) 'one actual R05 observation precedes attention route'
Check ($advance.IndexOf('RdcOwnerNoticePreference.Enabled') -lt $advance.IndexOf('RequestTaskbarAttention(kind)') -and $advance.Contains('tray.ShowBalloonTip(3000')) 'same R05 preference controls flash and original balloon remains'
$start=$raw.IndexOf(' public static bool SignalBackgroundAttention(');$end=$raw.IndexOf(' public static string OpenOwned(', $start)
$native=$raw.Substring($start,$end-$start)
Check ($native.Contains('dwFlags=start?2u:0u,dwCount=start?3u:0u,dwTimeout=0') -and !$native.Contains('ShowWindow(') -and !$native.Contains('SetForegroundWindow(')) 'native background route is FLASHW_TRAY x3 or FLASHW_STOP only'
$start=$raw.IndexOf(' IntPtr VerifiedAttentionWindow(){');$end=$raw.IndexOf(' void AdvanceManagedNotice(){',$start)
$route=$raw.Substring($start,$end-$start)
Check ($route.Contains('!guiAuthenticated||guiState!="CONNECTED"') -and $route.Contains('gui.SessionId!=childSession') -and $route.Contains('gui.StartTime.ToUniversalTime().Ticks!=childBorn') -and $route.Contains('VerifiedAttentionWindow()==target')) 'actual Host verifies authentication PID session birth and exact HWND for start and stop'
Check (!$route.Contains('OpenGui(') -and !$route.Contains('StartManagedRemote(') -and !$route.Contains('ObserveManagedNotice(')) 'attention path does not open GUI or touch Remote or repeat admission'
Check ($raw.Contains('CancelTaskbarAttention(); // explicit user activation') -and $raw.Contains('CancelTaskbarAttention();}'+[Environment]::NewLine+' void EndNoticeIncident')) 'existing disarm and explicit activation cancel attention separately'
"RDC_TRAY_PROCEDURAL_PASS=$n FAIL=0"
