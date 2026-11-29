# Self-test independent gate with inert synthetic resources; never run executable.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Read-RdcPublicArtifactIntegrity.ps1')
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
$pass=0
function Check([bool]$ok,[string]$label){if(!$ok){throw ('FAIL '+$label)};$script:pass++;'PASS '+$label}
$root=Join-Path ([IO.Path]::GetTempPath()) ('RdcArtifactIntegrity-'+[guid]::NewGuid().ToString('N'))
$package=Join-Path $root 'package'
[void][IO.Directory]::CreateDirectory($package)
$v='2.3.4'
$setup=Join-Path $package ('RDC.Relay.Setup.v'+$v+'.exe')
$portable=Join-Path $root ('RDC.Relay.v'+$v+'.Portable.zip')
$names=@(Get-RdcPublicPayloadNames)
$manifestName='owner-source-manifest.json'
$all=$names+@($manifestName)
$mp=Join-Path $package $manifestName
$utf=New-Object Text.UTF8Encoding($false)
try{
 foreach($name in $names){
  $p=Join-Path $package $name
  [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($p))
  [IO.File]::WriteAllText($p,('inert resource: '+$name),$utf)
 }
 $rows=@($names|ForEach-Object{[ordered]@{name=$_;sha256=(Get-FileHash -LiteralPath (Join-Path $package $_) -Algorithm SHA256).Hash}})
 $manifest=[ordered]@{candidate=$v;kind='FULL_HOST_GUI_V16_PUBLIC';installable=$true;publishable=$true;ownerMode='FULL_HOST_GUI_RC1';files=$rows}
 [IO.File]::WriteAllText($mp,($manifest|ConvertTo-Json -Depth 6),$utf)
 $originalManifest=[IO.File]::ReadAllBytes($mp)
 $cs=Join-Path $root 'Fixture.cs'
 [IO.File]::WriteAllText($cs,'[assembly:System.Reflection.AssemblyCompany("RUBASS")][assembly:System.Reflection.AssemblyVersion("2.3.4.0")][assembly:System.Reflection.AssemblyFileVersion("2.3.4.0")] public static class InertArtifactFixture { public static void Main() { throw new System.Exception("NEVER_EXECUTE"); } }',$utf)
 $compiler=@((Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'),(Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe'))|Where-Object{[IO.File]::Exists($_)}|Select-Object -First 1
 if(!$compiler){throw 'FIXTURE_COMPILER_MISSING'}
 $resources=@($all|ForEach-Object{'/resource:'+(Join-Path $package $_)+',RdcPayload.'+$_.Replace('/','.')})
 & $compiler /nologo /target:exe ('/out:'+$setup) $cs @resources
 if($LASTEXITCODE -ne 0){throw 'FIXTURE_COMPILE'}
 $setupDigest=(Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash
 function MakeZip([string]$mode){
  if([IO.File]::Exists($portable)){[IO.File]::Delete($portable)}
  $fs=[IO.File]::Open($portable,[IO.FileMode]::CreateNew)
  try{
   $z=[IO.Compression.ZipArchive]::new($fs,[IO.Compression.ZipArchiveMode]::Create,$true)
   try{
    foreach($name in $all){
     $entryName=$name
     if($name -ceq $names[0]){
      switch($mode){
       'missing'{continue}
       'traversal'{$entryName='../outside.ps1'}
       'absolute'{$entryName='C:/outside.ps1'}
       'backslash'{$entryName=$name.Replace('/','\')}
       'ads'{$entryName=$name+':hidden'}
       'case'{$entryName=$name.ToUpperInvariant()}
       'duplicate'{$entryName=$names[1]}
       'extra'{$entryName='Tests/Test.ps1'}
      }
      if($mode -eq 'missing'){continue}
     }
     $entry=$z.CreateEntry($entryName)
     if($mode -eq 'symlink' -and $name -ceq $names[0]){$entry.ExternalAttributes=-1610612736}
     $data=[IO.File]::ReadAllBytes((Join-Path $package $name))
     if($name -ceq $names[0]){
      if($mode -eq 'length'){$data=[byte[]]($data+@(1))}
      if($mode -eq 'tamper'){$data[0]=$data[0] -bxor 1}
     }
     $stream=$entry.Open()
     try{$stream.Write($data,0,$data.Length)}finally{$stream.Dispose()}
    }
   }finally{$z.Dispose()}
  }finally{$fs.Dispose()}
  return (Get-FileHash -LiteralPath $portable -Algorithm SHA256).Hash
 }
 function Validate([string]$zipHash){
  Read-RdcPublicArtifactIntegrity -Package $package -Portable $portable -ExpectedVersion $v -ExpectedSetupSha256 $setupDigest -ExpectedPortableSha256 $zipHash
 }
 function Refused([string]$zipHash,[string]$reason){
  try{[void](Validate $zipHash);return $false}catch{if($_.Exception.Message -cne $reason){Write-Host ('EXPECTED='+$reason+' ACTUAL='+$_.Exception.Message)};return $_.Exception.Message -ceq $reason}
 }
 $zipDigest=MakeZip 'valid'
 $result=Validate $zipDigest
 Check ($result.PayloadMembers -eq 28 -and $result.EmbeddedResources -eq 29 -and $result.PortableMembers -eq 29 -and $result.StageMembers -eq 30 -and $result.SetupSha256 -ceq $setupDigest -and $result.PortableSha256 -ceq $zipDigest) 'exact synthetic stage, embedded resources and ZIP agree'
 Check (Refused ('A'*64) 'ARTIFACT_PORTABLE_HASH') 'wrong separately supplied Portable digest denied'
 foreach($case in @(
  @('missing','ARTIFACT_ZIP_COUNT'),@('traversal','ARTIFACT_ZIP_MEMBER'),@('absolute','ARTIFACT_ZIP_MEMBER'),
  @('backslash','ARTIFACT_ZIP_MEMBER'),@('ads','ARTIFACT_ZIP_MEMBER'),@('case','ARTIFACT_ZIP_MEMBER'),
  @('duplicate','ARTIFACT_ZIP_DUPLICATE'),@('extra','ARTIFACT_ZIP_MEMBER'),@('symlink','ARTIFACT_ZIP_FILE_TYPE'),
  @('length','ARTIFACT_ZIP_LENGTH'),@('tamper','ARTIFACT_ZIP_HASH')
 )){
  $mutatedHash=MakeZip $case[0]
  Check (Refused $mutatedHash $case[1]) ('reject ZIP '+$case[0]+' even with matching expected archive digest')
 }
 $zipDigest=MakeZip 'valid'
 $extra=Join-Path $package 'Source\update.ps1'
 [IO.File]::WriteAllText($extra,'retired fixture')
 try{Check (Refused $zipDigest 'ARTIFACT_STAGE_MEMBER') 'retired updater in stage denied'}finally{[IO.File]::Delete($extra)}
 $extraDir=Join-Path $package 'Tests'
 [void][IO.Directory]::CreateDirectory($extraDir)
 try{Check (Refused $zipDigest 'ARTIFACT_STAGE_EXTRA_DIRECTORY') 'extra test directory denied'}finally{[IO.Directory]::Delete($extraDir)}
 $target=Join-Path $package $names[0]
 $original=[IO.File]::ReadAllBytes($target)
 [IO.File]::Delete($target)
 try{Check (Refused $zipDigest 'ARTIFACT_STAGE_MISSING') 'missing stage file denied'}finally{[IO.File]::WriteAllBytes($target,$original)}
 try{
  $manifest.files=@($rows)+@($rows[0])
  [IO.File]::WriteAllText($mp,($manifest|ConvertTo-Json -Depth 6),$utf)
  Check (Refused $zipDigest 'ARTIFACT_MANIFEST_DUPLICATE') 'duplicate manifest member denied'
  $manifest.files=@($rows|Select-Object -Skip 1)
  [IO.File]::WriteAllText($mp,($manifest|ConvertTo-Json -Depth 6),$utf)
  Check (Refused $zipDigest 'ARTIFACT_MANIFEST_MISSING') 'missing manifest member denied'
  $manifest.files=@($rows)
  $savedName=$rows[0].name;$rows[0].name='../outside.ps1'
  [IO.File]::WriteAllText($mp,($manifest|ConvertTo-Json -Depth 6),$utf)
  Check (Refused $zipDigest 'ARTIFACT_MANIFEST_MEMBER') 'manifest traversal denied before path use'
  $rows[0].name=$savedName
 }finally{[IO.File]::WriteAllBytes($mp,$originalManifest)}
 try{
  $changed=[byte[]]$original.Clone();$changed[0]=$changed[0] -bxor 1
  [IO.File]::WriteAllBytes($target,$changed)
  Check (Refused $zipDigest 'ARTIFACT_STAGE_HASH') 'modified stage bytes denied'
  $rows[0].sha256=(Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
  [IO.File]::WriteAllText($mp,($manifest|ConvertTo-Json -Depth 6),$utf)
  Check (Refused $zipDigest 'ARTIFACT_SETUP_RESOURCE_HASH') 'self-consistent changed stage cannot match trusted Setup resources'
 }finally{[IO.File]::WriteAllBytes($target,$original);[IO.File]::WriteAllBytes($mp,$originalManifest)}
 Check ((Validate $zipDigest).PortableMembers -eq $all.Count) 'restored baseline still passes'
 $manifest.publishable='true'
 try{
  [IO.File]::WriteAllText($mp,($manifest|ConvertTo-Json -Depth 6),$utf)
  Check (Refused $zipDigest 'ARTIFACT_MANIFEST_IDENTITY') 'nonboolean publication flag denied'
 }finally{[IO.File]::WriteAllBytes($mp,$originalManifest)}
 $stream=[IO.MemoryStream]::new([byte[]]@(1,2,3))
 try{
  $denied=$false;try{[void](Get-RdcBoundedStreamDigest $stream 2)}catch{$denied=$_.Exception.Message -ceq 'ARTIFACT_LONG_STREAM'}
  Check $denied 'bounded stream rejects additional bytes'
  $stream.Position=0;$denied=$false
  try{[void](Get-RdcBoundedStreamDigest $stream 4)}catch{$denied=$_.Exception.Message -ceq 'ARTIFACT_SHORT_STREAM'}
  Check $denied 'bounded stream rejects truncated bytes'
 }finally{$stream.Dispose()}
 # Exercise the exact public CLI entrypoint with inert artifacts.
 $cli=Join-Path $PSScriptRoot 'Test-V16PublicArtifactIntegrity.ps1'
 $output=@(& powershell.exe -NoProfile -NonInteractive -File $cli -Package $package -Portable $portable -ExpectedVersion $v -ExpectedSetupSha256 $setupDigest -ExpectedPortableSha256 $zipDigest)
 $code=$LASTEXITCODE
 Check ($code -eq 0 -and @($output|Where-Object{$_ -ceq 'RDC_PUBLIC_ARTIFACT_INTEGRITY_PASS=1 FAIL=0'}).Count -eq 1) 'public gate CLI completion contract'

}finally{[IO.Directory]::Delete($root,$true)}
'RDC_PUBLIC_ARTIFACT_SELFTEST_PASS='+$pass+' FAIL=0'
