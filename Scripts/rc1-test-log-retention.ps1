# Development-only retention of completed ordinary runner diagnostics.
# Trusted local Temp; no recursive deletion, no release/report deletion.
function Assert-RdcRetentionDirectory([string]$Path){
 $d=[IO.DirectoryInfo]::new([IO.Path]::GetFullPath($Path))
 while($null -ne $d){
  if(!$d.Exists -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'RETENTION_UNSAFE_DIRECTORY'}
  $d=$d.Parent
 }
}
function Invoke-RdcTestLogRetention {
 param([Parameter(Mandatory=$true)][string]$Root,[long]$Budget=100MB,[int]$Days=30,[int]$Keep=10,[datetime]$Now=[datetime]::UtcNow)
 $ErrorActionPreference='Stop'
 $out=[ordered]@{Status='PASS';RemovedFiles=0;RemovedBytes=0L;OrdinaryBytes=0L;ProtectedRuns=0;SkippedRuns=0;OverBudget=$false}
 $lock=$null
 try{
  Assert-RdcRetentionDirectory $Root
  $lockPath=Join-Path $Root '.retention.lock'
  if([IO.File]::Exists($lockPath) -and ((Get-Item -LiteralPath $lockPath -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'RETENTION_UNSAFE_LOCK'}
  try{$lock=[IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}catch{$out.Status='SKIPPED_LOCK';return [pscustomobject]$out}
  $dirs=@([IO.Directory]::EnumerateDirectories($Root)|Select-Object -First 4097)
  if($dirs.Count -gt 4096){throw 'RETENTION_SCAN_LIMIT'}
  $runs=@(foreach($path in $dirs){
   try{
    $dir=Get-Item -LiteralPath $path -Force
    if($dir.Name -cnotmatch '\A[a-f0-9]{32}\z' -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'UNKNOWN_DIR'}
    $entries=@([IO.Directory]::EnumerateFileSystemEntries($path)|Select-Object -First 257)
    if($entries.Count -gt 256){throw 'ENTRY_LIMIT'}
    $sp=Join-Path $path 'summary.json'
    $si=Get-Item -LiteralPath $sp -Force
    if($si.PSIsContainer -or ($si.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $si.Length -gt 1MB -or $si.LastWriteTimeUtc -gt $Now){throw 'UNKNOWN_REPORT'}
    $report=Get-Content -LiteralPath $sp -Raw -Encoding UTF8|ConvertFrom-Json
    if($report.RunId -cne $dir.Name -or $report.Schema -notin @(1,2,3) -or $report.Overall -cnotin @('PASS','FAIL','NOT CHECKED') -or $report.Dirty -isnot [bool]){throw 'UNKNOWN_REPORT'}
    # Unknown or absent profiles may be future qualification evidence.
    # Refuse them before counting or deleting any ordinary log.
    if($report.Profile -isnot [string] -or $report.Profile -cnotin @('Fast','Full','Release')){throw 'UNKNOWN_PROFILE'}
    # Every Release and legacy clean Full could be build evidence, including failed builds.
    # New Full reports explicitly identify build evidence. Unknown flag values fail closed.
    # Unresolved runs are never pruned, even if the original PID disappeared.
    $flag=$report.PSObject.Properties['RetentionProtected']
    if($flag -and $flag.Value -isnot [bool]){throw 'UNKNOWN_PROTECTION_FLAG'}
    $protect=($report.Profile -ceq 'Release' -or ($flag -and $flag.Value) -or (!$flag -and $report.Profile -ceq 'Full' -and !$report.Dirty) -or
     @($report.Suites|Where-Object {$_.Reason -match 'PID_|UNRESOLVED|RUNNER_EXCEPTION|DRAIN_TIMEOUT|TIMEOUT|OUTPUT_LIMIT'}).Count -gt 0)
    $names=New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    foreach($suite in @($report.Suites)){
     if($suite.Suite -cmatch '\ATest-[A-Za-z0-9_-]+\.ps1\z'){
      [void]$names.Add($suite.Suite+'.stdout.log');[void]$names.Add($suite.Suite+'.stderr.log')
     }
    }
    $logs=@(foreach($entry in $entries){
     $f=Get-Item -LiteralPath $entry -Force
     if($f.PSIsContainer -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'UNSAFE_ENTRY'}
     if($f.Name -ceq 'summary.json'){continue}
     if(!$names.Contains($f.Name) -or $f.LastWriteTimeUtc -gt $si.LastWriteTimeUtc){throw 'UNKNOWN_ENTRY'}
     $f
    })
    [pscustomobject]@{Path=$path;Summary=$sp;ReportTime=$si.LastWriteTimeUtc;ReportLength=$si.Length;Protected=$protect;Logs=$logs;Bytes=[long]($logs|Measure-Object Length -Sum).Sum}
   }catch{$out.SkippedRuns++}
  })
  $ordinary=@($runs|Where-Object {!$_.Protected}|Sort-Object ReportTime -Descending)
  $out.ProtectedRuns=@($runs|Where-Object Protected).Count
  $out.OrdinaryBytes=[long]($ordinary|Measure-Object Bytes -Sum).Sum
  # Preserve newest ten ordinary runs as well as all protected evidence.
  $candidates=@($ordinary|Select-Object -Skip $Keep|Sort-Object ReportTime)
  foreach($run in $candidates){
   if($run.ReportTime -ge $Now.AddDays(-$Days) -and $out.OrdinaryBytes -le $Budget){continue}
   try{
    Assert-RdcRetentionDirectory $run.Path
    $si=Get-Item -LiteralPath $run.Summary -Force
    if($si.PSIsContainer -or ($si.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $si.Length -ne $run.ReportLength -or $si.LastWriteTimeUtc -ne $run.ReportTime){throw 'REPORT_CHANGED'}
    foreach($old in $run.Logs){
     $f=Get-Item -LiteralPath $old.FullName -Force
     if($f.PSIsContainer -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $f.Length -ne $old.Length -or $f.LastWriteTimeUtc -ne $old.LastWriteTimeUtc){throw 'LOG_CHANGED'}
     # Exclusive open refuses a file still held by a writer. No global process actions.
     $probe=[IO.File]::Open($f.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::None)
     $probe.Dispose()
     [IO.File]::Delete($f.FullName)
     if([IO.File]::Exists($f.FullName)){throw 'DELETE_FAILED'}
     $out.RemovedFiles++;$out.RemovedBytes+=$f.Length;$out.OrdinaryBytes-=$f.Length
    }
   }catch{$out.SkippedRuns++}
  }
  $out.OverBudget=($out.OrdinaryBytes -gt $Budget)
  if($out.SkippedRuns -or $out.OverBudget){$out.Status='PARTIAL'}
 }catch{$out.Status='SKIPPED_UNSAFE'}
 finally{if($lock){$lock.Dispose()}}
 return [pscustomobject]$out
}
