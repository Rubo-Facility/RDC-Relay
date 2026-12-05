# Pure provenance policy with actual captured UTF-8 framing and classifier.
# No process, power, credential, network, or installed app operations.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$src=Join-Path $root 'Source'
$files=@('RdcOwnerWire.cs','RdcOwnerProcess.cs','RdcOwnerTicketStore.cs','RdcOwnerRemoteState.cs','RdcOwnerManagedProcess.cs','RdcOwnerLogParts.cs','RdcOwnerStartup.cs','RdcUiLanguage.cs','RdcOwnerRuntime.cs')|ForEach-Object{Join-Path $src $_}
Add-Type -Path $files -ReferencedAssemblies @('System.Core.dll','System.Web.Extensions.dll','System.Security.dll','System.Windows.Forms.dll','System.Drawing.dll','System.Management.dll','System.dll')
$pass=0
function Check([bool]$ok,[string]$name){if(!$ok){throw ('FAIL '+$name)};$script:pass++;'PASS '+$name}
function Decision($f,$token,$marker,$next){return $f.Classify($token,$marker,$next).ToString()}
$flags=[Reflection.BindingFlags]'Static,NonPublic'
$strip=([RdcOwnerRuntime]).GetMethod('ManagedConsoleLine',$flags)
$classify=([RdcOwnerRuntime]).GetMethod('SafeRemoteMarker',$flags)
function Parse($line){
 $clean=[string]$strip.Invoke($null,[object[]]@($line))
 $argsForMarker=[object[]]@($clean,'')
 $marker=[string]$classify.Invoke($null,$argsForMarker)
 return @{Marker=$marker;Next=[string]$argsForMarker[1]}
}
$f=New-Object RdcOwnerPowerEvidenceFence
$old=$f.AttachUnverifiedStream()
Check ((Decision $f $old 'Remote connected' 'Ready') -ceq 'Apply') 'initial behavior unchanged'
$permit=$f.PrepareNewStream()
$f.PowerBoundary($true)
Check ($f.IsSuspended -and $f.IsQuarantined) 'suspend fences current generation'
Check ($null -eq $f.PrepareNewStream()) 'no acquisition permit while suspended'
Check ($null -eq $f.AttachVerifiedNewStream($permit)) 'in-flight pre-sleep launch permit revoked'
Check ((Decision $f $old 'Remote connected' 'Ready') -ceq 'HistoricalOnly') 'queued Ready denied during sleep'
$f.PowerBoundary($false)
Check (!$f.IsSuspended -and $f.IsQuarantined) 'wake does not unfence'
foreach($raw in @('[23:59:59] Desktop Commander Remote is connected','[00:00:01] Device ready:','[12:34:56] Desktop Commander Remote is connected','Desktop Commander Remote is connected')){
 $m=Parse $raw
 Check ($m.Next -ceq 'Ready' -and (Decision $f $old $m.Marker $m.Next) -ceq 'HistoricalOnly') ('ambiguous timestamp or unstamped record: '+$raw)
}
foreach($m in @('Remote token refresh succeeded','Remote session restored','Remote tool started','Remote tool completed','Remote tool failed','Authentication pending','Local MCP recovering','')){
 Check ((Decision $f $old $m '') -ceq 'HistoricalOnly') ('no fresh positive or activity: '+$m)
}
foreach($raw in @('Remote session expired and could not be renewed','Device startup failed: Authorization timeout - user did not authorize within the time limit','Channel closed','Device startup failed: fixture','Failed to update device status: fixture')){
 $m=Parse $raw
 Check ($m.Next -ceq 'Fault' -and (Decision $f $old $m.Marker $m.Next) -ceq 'Apply') ('retain negative: '+$m.Marker)
}
Check ((Decision $f $old 'unknown fault' 'Fault') -ceq 'HistoricalOnly') 'unknown negative not allowlisted'
# Exercise the exact persistent decoder across boundary, including UTF-8 split.
$f2=New-Object RdcOwnerPowerEvidenceFence;$s=$f2.AttachUnverifiedStream()
$decoder=New-Object RdcOwnerUtf8LogBuffer
$readyBytes=[Text.Encoding]::UTF8.GetBytes("[12:34:56] Desktop Commander Remote is connected"+[char]10)
$head=19
$pre=@($decoder.Feed($readyBytes,0,$head))
Check ($pre.Count -eq 0) 'partial Ready no line before suspend'
$f2.PowerBoundary($true);$f2.PowerBoundary($false)
$rows=@($decoder.Feed($readyBytes,$head,$readyBytes.Length-$head))
$m=Parse $rows[0]
Check ($rows.Count -eq 1 -and $m.Next -ceq 'Ready' -and (Decision $f2 $s $m.Marker $m.Next) -ceq 'HistoricalOnly') 'split Ready remains historical'
$utf=[Text.Encoding]::UTF8.GetBytes(([string][char]0x2713)+' Remote session expired and could not be renewed'+[char]10)
Check (@($decoder.Feed($utf,0,1)).Count -eq 0) 'split UTF8 prefix buffered'
$f2.PowerBoundary($false)
$rows=@($decoder.Feed($utf,1,$utf.Length-1))
Check ($rows.Count -eq 1 -and $rows[0].StartsWith([string][char]0x2713)) 'UTF8 boundary preserved, no discarded raw bytes'
# File rotation/reopen must not grant freshness.
$rot=$f.AttachUnverifiedStream()
Check ($f.IsQuarantined -and (Decision $f $rot 'Remote connected' 'Ready') -ceq 'HistoricalOnly') 'unverified rotation remains fenced'
Check ((Decision $f $old 'Remote session expired' 'Fault') -ceq 'IgnoreRetired') 'retired generation cannot poison current'
$p1=$f.PrepareNewStream();$p2=$f.PrepareNewStream()
Check ($null -eq $f.AttachVerifiedNewStream($p1)) 'superseded permit refused'
$f.PowerBoundary($false)
Check ($null -eq $f.AttachVerifiedNewStream($p2)) 'resume-only invalidates permit'
$p3=$f.PrepareNewStream();$fresh=$f.AttachVerifiedNewStream($p3)
Check ($null -ne $fresh -and !$f.IsQuarantined) 'new verified producer and capture admits evidence'
Check ($null -eq $f.AttachVerifiedNewStream($p3)) 'permit cannot replay'
Check ((Decision $f $fresh 'Remote connected' 'Ready') -ceq 'Apply') 'fresh generation allows existing classifier'
Check ((Decision $f $rot 'Remote connected' 'Ready') -ceq 'IgnoreRetired') 'late old queue refused after replacement'
Check ((Decision $f $rot 'Remote session expired' 'Fault') -ceq 'IgnoreRetired') 'late old auth fault refused after replacement'
Check ((Decision $f $null 'Remote connected' 'Ready') -ceq 'IgnoreRetired') 'missing token denied'
$f.PowerBoundary($true);$f.PowerBoundary($false)
Check ((Decision $f $fresh 'Remote connected' 'Ready') -ceq 'HistoricalOnly') 'second cycle refences verified generation'
$f.Detach()
Check ((Decision $f $fresh 'Remote connected' 'Ready') -ceq 'IgnoreRetired') 'detach invalidates token'
$unverified=$f.AttachUnverifiedStream()
Check ((Decision $f $unverified 'Remote connected' 'Ready') -ceq 'HistoricalOnly') 'detach and re-adopt cannot evade boundary'
$f3=New-Object RdcOwnerPowerEvidenceFence
Check ($null -eq $f3.AttachVerifiedNewStream($f.PrepareNewStream())) 'foreign gate permit refused'
# Real production queue retains bytes captured before and consumed after wake.
Add-Type -TypeDefinition @"
using System;
public sealed class PowerQueueProbe {
 readonly byte[] data;
 int offset;
 public PowerQueueProbe(byte[] bytes){data=bytes;}
 public int Read(byte[] buffer,out bool eof){
  int n=Math.Min(7,data.Length-offset);
  eof=n==0;
  Buffer.BlockCopy(data,offset,buffer,0,n);offset+=n;return n;
 }
}
"@
$dir=Join-Path ([IO.Path]::GetTempPath()) ('RDC-POWER-QUEUE-'+[Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($dir)
$pump=$null
try{
 $raw="Desktop Commander Remote is connected"+[char]10+"Remote session expired and could not be renewed"+[char]10
 $bytes=[Text.Encoding]::UTF8.GetBytes($raw)
 $reader=New-Object PowerQueueProbe -ArgumentList (,$bytes)
 $callback=[Delegate]::CreateDelegate([RdcOwnerLogReader],$reader,'Read')
 $sink=New-Object RdcOwnerLogParts -ArgumentList $dir
 $f4=New-Object RdcOwnerPowerEvidenceFence;$token=$f4.AttachUnverifiedStream()
 $pump=New-Object RdcOwnerLogPump -ArgumentList @($callback,$sink,1024)
 Check ($pump.WaitForCompletion(3000) -and $pump.CleanEof -and $pump.PendingBytes -eq $bytes.Length) 'production parser queue contains pre-boundary raw bytes'
 $f4.PowerBoundary($true);$f4.PowerBoundary($false)
 $buffer=New-Object byte[] 11;$decoder=New-Object RdcOwnerUtf8LogBuffer
 $lines=@()
 while(($n=$pump.ReadPending($buffer)) -gt 0){$lines+=@($decoder.Feed($buffer,0,$n))}
 Check ($lines.Count -eq 2) 'complete queue decoded after resume without loss'
 $m=Parse $lines[0]
 Check ((Decision $f4 $token $m.Marker $m.Next) -ceq 'HistoricalOnly') 'actual queued Ready denied'
 $m=Parse $lines[1]
 Check ($m.Marker -ceq 'Remote session expired' -and (Decision $f4 $token $m.Marker $m.Next) -ceq 'Apply') 'actual queued terminal auth retained'
 $files=@($pump.RetainedPaths)
 Check ($files.Count -eq 1 -and [Convert]::ToBase64String([IO.File]::ReadAllBytes($files[0])) -ceq [Convert]::ToBase64String($bytes)) 'raw evidence remains byte exact'
 Check ($pump.PendingBytes -eq 0 -and $f4.IsQuarantined) 'empty queue cannot certify fresh producer'
}finally{
 if($pump -and -not $pump.WaitForCompletion(3000)){throw 'PUMP_STILL_RUNNING_RETAIN_FIXTURE'}
 if([IO.Path]::GetFileName($dir) -cnotmatch '^RDC-POWER-QUEUE-[a-f0-9]{32}$' -or [IO.Path]::GetDirectoryName($dir) -cne [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd([char]92)){throw 'CLEANUP_SCOPE'}
 foreach($file in Get-ChildItem -LiteralPath $dir -Force){
  if($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.Name -cnotmatch '^\d{4}-\d{2}-\d{2}_part-\d+\.log$'){throw 'CLEANUP_UNKNOWN'}
 }
 [IO.Directory]::Delete($dir,$true)
}
"RDC_POWER_PROVENANCE_PASS=$pass"