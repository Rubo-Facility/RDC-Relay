# Real compiled Setup/Launcher validation, no product execution.
param([Parameter(Mandatory=$true)][string]$Package,[Parameter(Mandatory=$true)][string]$Portable,[Parameter(Mandatory=$true)][string]$ExpectedVersion,[Parameter(Mandatory=$true)][string]$ExpectedSetupSha256,[Parameter(Mandatory=$true)][string]$ExpectedPortableSha256,[switch]$PublicPreflight)
$ErrorActionPreference='Stop'
if(!$PublicPreflight){throw 'NONPUBLIC_QUALIFICATION_NOT_CHECKED_USE_EXPLICIT_PUBLIC_PREFLIGHT'}
. (Join-Path $PSScriptRoot 'Read-RdcPublicArtifactIntegrity.ps1')
$artifact=Read-RdcPublicArtifactIntegrity -Package $Package -Portable $Portable -ExpectedVersion $ExpectedVersion -ExpectedSetupSha256 $ExpectedSetupSha256 -ExpectedPortableSha256 $ExpectedPortableSha256
$Package=[IO.Path]::GetFullPath($Package)
$root=Split-Path -Parent $PSScriptRoot
$Package=[IO.Path]::GetFullPath($Package)
$manifest=Get-Content -LiteralPath (Join-Path $Package 'owner-source-manifest.json') -Raw -Encoding UTF8|ConvertFrom-Json
$expectedKind=if($PublicPreflight){'FULL_HOST_GUI_V16_PUBLIC'}else{'FULL_HOST_GUI_V16_QUALIFICATION'}
$expectedStatus=if($PublicPreflight){'PUBLIC_RELEASE'}else{'RELEASE_QUALIFICATION'}
$pass=0
function Check([bool]$ok,[string]$label){if(!$ok){throw ('FAIL '+$label)};$script:pass++;Write-Output ('PASS '+$label)}
Check ($manifest.candidate -ceq $ExpectedVersion -and $manifest.kind -ceq $expectedKind -and $manifest.installable -eq $true -and $manifest.publishable -eq [bool]$PublicPreflight) 'numeric package identity and matching publication class'
Check ($manifest.files.Count -eq 28 -and @($manifest.files.name|Select-Object -Unique).Count -eq 28) 'exact unique payload member count'
Check (-not (Test-Path -LiteralPath (Join-Path $Package 'Source/update.ps1'))) 'retired updater absent from new payload'
foreach($row in $manifest.files){
 $file=Join-Path $Package $row.name
 Check ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ceq $row.sha256) ('manifest SHA '+$row.name)
}
$source=Join-Path $Package 'Source'
$marker=Get-Content -LiteralPath (Join-Path $source 'rc1-candidate.json') -Raw -Encoding UTF8|ConvertFrom-Json
Check ($marker.candidate -ceq $ExpectedVersion -and $marker.status -ceq $expectedStatus -and $marker.publishable -eq [bool]$PublicPreflight -and !$marker.autoUpdateEnabled -and !$marker.stableManifestEnabled) 'qualification marker cannot activate public legacy updater'
Check (([IO.File]::ReadAllText((Join-Path $source 'version.txt'))).Trim() -ceq $ExpectedVersion) 'numeric disk version'
Check ((Get-FileHash -LiteralPath (Join-Path $source 'THIRD_PARTY_NOTICES.txt')).Hash -ceq (Get-FileHash -LiteralPath (Join-Path $root 'Source\THIRD_PARTY_NOTICES.txt')).Hash) 'upstream license included byte-exact'
foreach($file in @('remote-window.ps1','rc1-owner-gui.ps1','update-notice.ps1','rc1-tray-host.ps1')){
 $err=$null;$tokens=$null
 [void][Management.Automation.Language.Parser]::ParseFile((Join-Path $source $file),[ref]$tokens,[ref]$err)
 Check ($err.Count -eq 0) ('actual staged script parses '+$file)
}
if($PublicPreflight){
 $t=$null;$e=$null
 $publicGui=[Management.Automation.Language.Parser]::ParseFile((Join-Path $source 'remote-window.ps1'),[ref]$t,[ref]$e)
 Check ($e.Count -eq 0 -and $publicGui.EndBlock.Statements[3].Extent.Text -ceq 'if(-not $OwnerGui){throw ''RDC_PUBLIC_HOST_GUI_REQUIRED''}') 'public GUI requires OwnerGui before legacy code or side effects'
 $buildSource=Join-Path (Split-Path -Parent $Package) 'build-source/Rc1CandidateSetup.cs'
 if(![IO.File]::Exists($buildSource)){throw 'PUBLIC_BUILD_SOURCE_MISSING'}
  $publicSetup=[IO.File]::ReadAllText($buildSource)
  Check ($publicSetup.Contains('bool privateSideBySide=false;') -and !$publicSetup.Contains('args[0]=="--owner-approved-side-by-side"')) 'public setup private staging selector disabled'
}
$diagAsm=[Reflection.Assembly]::Load([IO.File]::ReadAllBytes((Join-Path $Package 'RdcOwnerRuntime.dll')))
$diagType=$diagAsm.GetType('RdcOwnerEnvironmentDiagnostics',$true)
Check ($diagType.GetField('RelayBuild').GetRawConstantValue() -ceq $ExpectedVersion) 'compiled diagnostic identity agrees with numeric release'
foreach($row in @(@('portable',$false,'portable'),@('portable',$true,'installed'),@('invalid',$false,'unknown'))){
 $line=$diagType.GetMethod('RelayObservation').Invoke($null,@([string]$row[0],[bool]$row[1]))
 Check ($line -ceq ('relay_version='+$ExpectedVersion+' relay_mode='+$row[2])) ('compiled diagnostic mode '+$row[2])
}
$gui=[IO.File]::ReadAllText((Join-Path $source 'remote-window.ps1'))
$owner=[IO.File]::ReadAllText((Join-Path $source 'rc1-owner-gui.ps1'))
$runtime=[IO.File]::ReadAllText((Join-Path $source 'RdcOwnerRuntime.cs'))
Check ($gui.Contains("'$ExpectedVersion'") -and $owner.Contains("'guiBuild']='$ExpectedVersion'") -and $runtime.Contains(('RdcOwnerWire.String(request,"guiBuild")!="'+$ExpectedVersion+'"'))) 'GUI and authenticated Host version agree'
foreach($locale in @('ru-RU','en-US')){
 $lang=Get-Content -LiteralPath (Join-Path $source ('lang/'+$locale+'.json')) -Raw -Encoding UTF8|ConvertFrom-Json
 Check (-not (($lang|ConvertTo-Json -Depth 10).Contains('1.6.0 RC1'))) ('localized version '+$locale)
}
$binding=[Reflection.BindingFlags]'Static,NonPublic,Public'
$setupName=if($PublicPreflight){'RDC.Relay.Setup.v'+$ExpectedVersion+'.exe'}else{'RC1 Pilot Setup.exe'}
$setup=Join-Path $Package $setupName
$launcherName=if($PublicPreflight){'RDC Relay.exe'}else{'RC1 Pilot Launcher.exe'}
$launcher=Join-Path $Package $launcherName
foreach($exe in @($setup,$launcher)){
 $info=[Diagnostics.FileVersionInfo]::GetVersionInfo($exe)
 Check ($info.FileVersion -ceq ($ExpectedVersion+'.0') -and $info.CompanyName -ceq 'RUBASS') ('PE version '+[IO.Path]::GetFileName($exe))
}
$identity=Read-RdcTestSetupIdentity -Package $Package -ExpectedVersion $ExpectedVersion -ExpectedSetupSha256 $ExpectedSetupSha256
$setupAsm=[Reflection.Assembly]::Load([byte[]]$identity.Bytes)
$launchAsm=[Reflection.Assembly]::Load([IO.File]::ReadAllBytes($launcher))
$setupType=$setupAsm.GetType('RdcRc1CandidateSetup',$true)
$launchType=$launchAsm.GetType('RdcRc1CandidateLauncher',$true)
[Reflection.MethodInfo]$validateMethod=$setupType.GetMethod('ValidateSource',$binding)
[Reflection.MethodInfo]$portableMethod=$launchType.GetMethod('ValidatePortablePackage',$binding)
if(!$validateMethod -or !$portableMethod){throw 'COMPILED_VALIDATOR_METHOD_MISSING'}
[void]$validateMethod.Invoke($null,@($Package))
[void]$portableMethod.Invoke($null,@($Package))
Check $true 'actual compiled Setup and Launcher accept same exact manifest'
Check ($setupType.GetMethod('ValidatedCandidateDisplayVersion',$binding).Invoke($null,@($Package)) -ceq $ExpectedVersion) 'actual compiled Setup confirmation numeric version'
$resourceNames=@($setupAsm.GetManifestResourceNames())
Check ($resourceNames.Count -eq 29) 'exact embedded manifest plus 28 payload resources'
foreach($row in @($manifest.files)+@([pscustomobject]@{name='owner-source-manifest.json';sha256=(Get-FileHash -LiteralPath (Join-Path $Package 'owner-source-manifest.json')).Hash})){
 $stream=$setupAsm.GetManifestResourceStream('RdcPayload.'+$row.name.Replace('/','.'))
 if(!$stream){throw ('MISSING_RESOURCE '+$row.name)}
 $sha=[Security.Cryptography.SHA256]::Create()
 try{$actual=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}finally{$sha.Dispose();$stream.Dispose()}
 Check ($actual -ceq $row.sha256) ('embedded SHA '+$row.name)
}
$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $source 'update-notice.ps1'),[ref]$tokens,[ref]$err)
$fn=$ast.Find({param($a)$a -is [Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -ceq 'Get-RdcAvailableVersionFromManifest'},$true)
. ([scriptblock]::Create($fn.Extent.Text))
$OwnerGui=$true;$appVersion=$ExpectedVersion
function FullFeed($v){[ordered]@{schema=1;architecture='full-host-gui';ready=$true;version=$v;tag=('v'+$v);asset=('RDC.Relay.Setup.v'+$v+'.exe');sha256=('a'*64);bytes=1500000}}
function Available($v){Get-RdcAvailableVersionFromManifest ((FullFeed $v)|ConvertTo-Json)}
$v=[version]$ExpectedVersion
$next=$v.Major.ToString()+'.'+$v.Minor+'.'+($v.Build+1)
Check ($null -eq (Available '1.5.18') -and $null -eq (Available $ExpectedVersion) -and (Available $next) -ceq $next) 'numeric passive notice never advertises same or older version'
Check ($script:rdcFullHostOffer.Uri.AbsoluteUri -ceq ('https://github.com/Rubo-Facility/RDC-Relay/releases/download/v'+$next+'/RDC.Relay.Setup.v'+$next+'.exe')) 'exact newer architecture installer asset'
Check ($null -eq (Get-RdcAvailableVersionFromManifest '{"version":"99.0.0","files":[{"name":"update.ps1"}]}')) 'legacy flat manifest never accepted by full Host'
foreach($field in @('architecture','tag','asset','sha256')){
 $m=FullFeed $next;$m[$field]='invalid'
 Check ($null -eq (Get-RdcAvailableVersionFromManifest ($m|ConvertTo-Json)) -and !$script:rdcFullHostOffer) ('refuse malformed '+$field)
}
$m=FullFeed $next;$m.ready=$false
Check ($null -eq (Get-RdcAvailableVersionFromManifest ($m|ConvertTo-Json))) 'not-ready release refused'
$m.ready='true'
Check ($null -eq (Get-RdcAvailableVersionFromManifest ($m|ConvertTo-Json))) 'string readiness rejected'
$m=FullFeed $next;$m.bytes=101MB
Check ($null -eq (Get-RdcAvailableVersionFromManifest ($m|ConvertTo-Json))) 'oversized installer rejected'
$appVersion='1.5.18'
Check ($null -eq (Available $next)) 'old clients cannot use full Host feed'
$appVersion=$ExpectedVersion
$notice=[IO.File]::ReadAllText((Join-Path $source 'update-notice.ps1'))
Check ($notice.Contains('/Source/full-host-update-manifest.json') -and !$notice.Contains('/Source/update-manifest.json')) 'separate feed path'

$trial=Join-Path ([IO.Path]::GetTempPath()) ('RDC-V16-Qualification-Test-'+[Guid]::NewGuid().ToString('N'))
try{
 [void][IO.Directory]::CreateDirectory($trial)
 foreach($row in @($manifest.files)+@([pscustomobject]@{name='owner-source-manifest.json'})){
  $dest=Join-Path $trial $row.name
  [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
  [IO.File]::Copy((Join-Path $Package $row.name),$dest,$false)
 }
 $mp=Join-Path $trial 'owner-source-manifest.json'
 $old=[IO.File]::ReadAllText($mp)
 function Refuse([Reflection.MethodInfo]$method,[string]$reason,[string]$label){
  $denied=$false
  try{[void]$method.Invoke($null,[object[]]@($trial.PSObject.BaseObject))}
  catch{
   $exception=$_.Exception
   while($exception.InnerException -and ($exception -is [Management.Automation.MethodInvocationException] -or $exception -is [Reflection.TargetInvocationException])){$exception=$exception.InnerException}
   if(($exception -is [InvalidOperationException] -or $exception -is [IO.IOException]) -and $exception.Message -ceq $reason){$denied=$true}else{throw}
  }
  Check $denied $label
 }
 [IO.File]::WriteAllText($mp,$old.Replace($expectedKind,'PRIVATE_FULL_RC1'))
 Refuse $validateMethod 'RC1_BAD_CANDIDATE' 'Setup refuses RC1-kind substitution'
 Refuse $portableMethod 'RC1_PORTABLE_MANIFEST_MODE_REFUSED' 'Launcher refuses RC1-kind substitution'
 [IO.File]::WriteAllText($mp,$old)
 [IO.File]::AppendAllText((Join-Path $trial 'Source/version.txt'),'tamper')
 Refuse $validateMethod 'V16_METADATA_VERSION_FILE' 'Setup rejects altered version file'
 Refuse $portableMethod 'RC1_PORTABLE_FILE_HASH_REFUSED' 'Launcher rejects altered version file'
}finally{if([IO.Directory]::Exists($trial)){[IO.Directory]::Delete($trial,$true)}}
Write-Output ('RDC_V16_QUALIFICATION_PASS='+$pass+' FAIL=0')