# Test-only independent public artifact gate. Never extracts ZIP entries or runs an EXE.
# Requires an isolated, immutable trusted build stage and separately trusted digests.
. (Join-Path $PSScriptRoot 'Read-RdcTestSetupIdentity.ps1')
function Get-RdcPublicPayloadNames {
 @(
 'Source/remote-window.ps1','Source/rc1-tray-host.ps1','Source/rc1-owner-gui.ps1',
 'Source/rc1-remote-observer.ps1','Source/rc1-quota-client.ps1','Source/RdcOwnerWire.cs',
 'Source/RdcOwnerRuntime.cs','Source/RdcOwnerProcess.cs','Source/RdcOwnerTicketStore.cs',
 'Source/RdcOwnerRemoteState.cs','Source/RdcOwnerManagedProcess.cs','Source/RdcOwnerLogParts.cs',
 'Source/RdcOwnerStartup.cs','Source/RdcUiLanguage.cs','Source/lang/ru-RU.json','Source/lang/en-US.json',
 'Source/rc1-candidate.json','Source/RDCRelay.ico','Source/RdcTrayV04.bin',
 'Source/divider-caustic.ps','Source/divider-caustic-detail.ps','Source/divider-particles.ps',
 'Source/divider-particles-core.ps','Source/update-notice.ps1','Source/version.txt',
 'Source/THIRD_PARTY_NOTICES.txt','RdcOwnerRuntime.dll','RDC Relay.exe'
 )
}
function Get-RdcBoundedStreamDigest([IO.Stream]$Stream,[long]$ExpectedLength){
 if($ExpectedLength -lt 0 -or $ExpectedLength -gt 100MB){throw 'ARTIFACT_LENGTH_LIMIT'}
 $hash=[Security.Cryptography.SHA256]::Create()
 try{
  $buf=New-Object byte[] 65536
  $remaining=$ExpectedLength
  while($remaining -gt 0){
   $n=$Stream.Read($buf,0,[int][Math]::Min($remaining,$buf.Length))
   if($n -le 0){throw 'ARTIFACT_SHORT_STREAM'}
   [void]$hash.TransformBlock($buf,0,$n,$buf,0)
   $remaining-=$n
  }
  if($Stream.ReadByte() -ne -1){throw 'ARTIFACT_LONG_STREAM'}
  [void]$hash.TransformFinalBlock([byte[]]@(),0,0)
  return [BitConverter]::ToString($hash.Hash).Replace('-','')
 }finally{$hash.Dispose()}
}
function Assert-RdcArtifactAncestors([string]$Path){
 for($p=[IO.Path]::GetFullPath($Path);$p;){
  if(([IO.File]::Exists($p) -or [IO.Directory]::Exists($p)) -and ([IO.File]::GetAttributes($p) -band [IO.FileAttributes]::ReparsePoint)){throw 'ARTIFACT_REPARSE'}
  $parent=[IO.Path]::GetDirectoryName($p)
  if(!$parent -or $parent -ceq $p){break};$p=$parent
 }
}
function Read-RdcPublicArtifactIntegrity {
 param(
  [Parameter(Mandatory=$true)][string]$Package,
  [Parameter(Mandatory=$true)][string]$Portable,
  [Parameter(Mandatory=$true)][string]$ExpectedVersion,
  [Parameter(Mandatory=$true)][string]$ExpectedSetupSha256,
  [Parameter(Mandatory=$true)][string]$ExpectedPortableSha256
 )
 $ErrorActionPreference='Stop'
 if($ExpectedPortableSha256 -cnotmatch '\A[0-9a-fA-F]{64}\z'){throw 'ARTIFACT_PORTABLE_HASH_ARGUMENT'}
 $Package=[IO.Path]::GetFullPath($Package)
 $Portable=[IO.Path]::GetFullPath($Portable)
 if([IO.Path]::GetFileName($Portable) -cne ('RDC.Relay.v'+$ExpectedVersion+'.Portable.zip')){throw 'ARTIFACT_PORTABLE_NAME'}
 Assert-RdcArtifactAncestors $Package
 Assert-RdcArtifactAncestors $Portable
 $identity=Read-RdcTestSetupIdentity -Package $Package -ExpectedVersion $ExpectedVersion -ExpectedSetupSha256 $ExpectedSetupSha256
 $payload=@(Get-RdcPublicPayloadNames)
 $manifestName='owner-source-manifest.json'
 $zipNames=$payload+@($manifestName)
 $stageNames=$zipNames+@([IO.Path]::GetFileName($identity.Path))
 # Walk only known directories, refuse extras/reparse before descending.
 $seen=New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
 foreach($dir in @('','Source','Source/lang')){
  $current=if($dir){Join-Path $Package $dir}else{$Package}
  if(![IO.Directory]::Exists($current)){throw 'ARTIFACT_STAGE_DIRECTORY_MISSING'}
  Assert-RdcArtifactAncestors $current
  foreach($item in Get-ChildItem -LiteralPath $current -Force){
   if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'ARTIFACT_REPARSE'}
   $name=if($dir){$dir+'/'+$item.Name}else{$item.Name}
   if($item.PSIsContainer){
    if(@('Source','Source/lang') -cnotcontains $name){throw 'ARTIFACT_STAGE_EXTRA_DIRECTORY'}
   }else{
    if($stageNames -cnotcontains $name -or !$seen.Add($name)){throw 'ARTIFACT_STAGE_MEMBER'}
   }
  }
 }
 if($seen.Count -ne $stageNames.Count){throw 'ARTIFACT_STAGE_MISSING'}
 $mp=Join-Path $Package $manifestName
 if((Get-Item -LiteralPath $mp).Length -gt 256KB){throw 'ARTIFACT_MANIFEST_LIMIT'}
 $manifest=Get-Content -LiteralPath $mp -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 if($manifest.candidate -cne $ExpectedVersion -or $manifest.kind -cne 'FULL_HOST_GUI_V16_PUBLIC' -or $manifest.installable -isnot [bool] -or !$manifest.installable -or $manifest.publishable -isnot [bool] -or !$manifest.publishable -or $manifest.ownerMode -cne 'FULL_HOST_GUI_RC1'){throw 'ARTIFACT_MANIFEST_IDENTITY'}
 $rows=New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::OrdinalIgnoreCase)
 foreach($row in @($manifest.files)){
  if($row.name -isnot [string] -or $payload -cnotcontains $row.name){throw 'ARTIFACT_MANIFEST_MEMBER'}
  if($row.sha256 -isnot [string] -or $row.sha256 -cnotmatch '\A[A-F0-9]{64}\z'){throw 'ARTIFACT_MANIFEST_DIGEST'}
  if($rows.ContainsKey($row.name)){throw 'ARTIFACT_MANIFEST_DUPLICATE'}
  $rows.Add($row.name,$row.sha256)
 }
 if($rows.Count -ne $payload.Count){throw 'ARTIFACT_MANIFEST_MISSING'}
 $lengths=@{};$digests=@{};$total=0L
 foreach($name in $zipNames){
  $path=Join-Path $Package $name
  $f=[IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
  try{
   $lengths[$name]=$f.Length;$total+=$f.Length
   if($total -gt 100MB){throw 'ARTIFACT_TOTAL_LIMIT'}
   $digests[$name]=Get-RdcBoundedStreamDigest $f $f.Length
  }finally{$f.Dispose()}
  if($name -cne $manifestName -and $digests[$name] -cne $rows[$name]){throw 'ARTIFACT_STAGE_HASH'}
 }
 # Load only bytes already checked against the independently supplied trusted digest.
 $asm=[Reflection.Assembly]::Load([byte[]]$identity.Bytes)
 $expectedResources=@($zipNames|ForEach-Object{'RdcPayload.'+$_.Replace('/','.')})
 $resources=@($asm.GetManifestResourceNames())
 if($resources.Count -ne $expectedResources.Count -or @($resources|Where-Object{$expectedResources -cnotcontains $_}).Count){throw 'ARTIFACT_SETUP_RESOURCES'}
 foreach($name in $zipNames){
  $stream=$asm.GetManifestResourceStream('RdcPayload.'+$name.Replace('/','.'))
  if(!$stream){throw 'ARTIFACT_SETUP_RESOURCE_MISSING'}
  try{if((Get-RdcBoundedStreamDigest $stream $lengths[$name]) -cne $digests[$name]){throw 'ARTIFACT_SETUP_RESOURCE_HASH'}}finally{$stream.Dispose()}
 }
 Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
 $file=[IO.File]::Open($Portable,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
 try{
  if($file.Length -le 0 -or $file.Length -gt 100MB){throw 'ARTIFACT_PORTABLE_SIZE'}
  $zipDigest=Get-RdcBoundedStreamDigest $file $file.Length
  if($zipDigest -cne $ExpectedPortableSha256.ToUpperInvariant()){throw 'ARTIFACT_PORTABLE_HASH'}
  $file.Position=0
  $zip=[IO.Compression.ZipArchive]::new($file,[IO.Compression.ZipArchiveMode]::Read,$true)
  try{
   $zipSeen=New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
   if($zip.Entries.Count -ne $zipNames.Count){throw 'ARTIFACT_ZIP_COUNT'}
   foreach($entry in $zip.Entries){
    $name=$entry.FullName
    # Exact ordinal allowlist BEFORE any use of entry names. No extraction.
    if($zipNames -cnotcontains $name){throw 'ARTIFACT_ZIP_MEMBER'}
    if(!$zipSeen.Add($name)){throw 'ARTIFACT_ZIP_DUPLICATE'}
    # Reject Windows reparse and Unix nonregular file types when encoded.
    $attr=[int]$entry.ExternalAttributes
    $type=($attr -shr 16) -band 0xF000
    if(($attr -band 0x410) -ne 0 -or ($type -ne 0 -and $type -ne 0x8000)){throw 'ARTIFACT_ZIP_FILE_TYPE'}
   }
   if($zipSeen.Count -ne $zipNames.Count){throw 'ARTIFACT_ZIP_MISSING'}
   # Validate the entire name/type inventory before opening any entry stream.
   foreach($entry in $zip.Entries){
    $name=$entry.FullName
    if($entry.Length -ne $lengths[$name]){throw 'ARTIFACT_ZIP_LENGTH'}
    $stream=$entry.Open()
    try{if((Get-RdcBoundedStreamDigest $stream $lengths[$name]) -cne $digests[$name]){throw 'ARTIFACT_ZIP_HASH'}}finally{$stream.Dispose()}
   }
  }finally{$zip.Dispose()}
 }finally{$file.Dispose()}
 [pscustomobject]@{Version=$ExpectedVersion;SetupSha256=$identity.Sha256;PortableSha256=$zipDigest;PayloadMembers=$payload.Count;EmbeddedResources=$resources.Count;PortableMembers=$zipSeen.Count;StageMembers=$seen.Count}
}
