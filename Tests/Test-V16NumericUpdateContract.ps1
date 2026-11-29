# Actual numeric release source transformation, mocked passive feed only.
# No build, public publication, executable launch, network or installed product access.
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
. (Join-Path $repo 'Scripts\v16-release-identity.ps1')
$pass=0
function Check([bool]$ok,[string]$name){if(!$ok){throw ('FAIL '+$name)};$script:pass++;'PASS '+$name}
$trial=Join-Path ([IO.Path]::GetTempPath()) ('RdcNumericUpdate-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($trial)
try{
 foreach($version in @('1.6.0','2.3.4')){
  $payload=Join-Path $trial ($version+'\Source')
  $installer=Join-Path $trial ($version+'\Installer')
  [void][IO.Directory]::CreateDirectory((Join-Path $payload 'lang'))
  [void][IO.Directory]::CreateDirectory($installer)
  foreach($name in @('remote-window.ps1','rc1-owner-gui.ps1','RdcOwnerRuntime.cs','RdcOwnerStartup.cs','lang/ru-RU.json','lang/en-US.json','update-notice.ps1')){
   [IO.File]::Copy((Join-Path $repo ('Source/'+$name)),(Join-Path $payload $name),$false)
  }
  foreach($name in @('Rc1CandidateSetup.cs','Rc1CandidateLauncher.cs','Rc1ManualUpgrade.cs')){
   [IO.File]::Copy((Join-Path $repo ('Installer/'+$name)),(Join-Path $installer $name),$false)
  }
  Set-RdcV16QualificationIdentity -Payload $payload -InstallerStage $installer -version $version
  Check ([IO.File]::ReadAllText((Join-Path $payload 'version.txt')).Trim() -ceq $version) ('staged version '+$version)
  $file=Join-Path $payload 'update-notice.ps1'
  $tokens=$null;$errors=$null
  $ast=[Management.Automation.Language.Parser]::ParseFile($file,[ref]$tokens,[ref]$errors)
  Check ($errors.Count -eq 0) ('staged update source parses '+$version)
  foreach($name in @('Get-RdcAvailableVersionFromManifest','Update-RdcUpdateNoticePolling','Test-RdcFullHostAssetUri','Test-RdcFullHostBytes')){
   $defs=@($ast.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -ceq $name},$true))
   if($defs.Count -ne 1){throw ('FUNCTION_BOUNDARY '+$name)}
   . ([scriptblock]::Create($defs[0].Extent.Text))
  }
  $appVersion=$version;$OwnerGui=$true;$Preview=$true;$SelfTest=$false
  $v=[version]$version
  $nextVersion=$v.Major.ToString()+'.'+$v.Minor+'.'+($v.Build+1)
  $previousVersion=if($v.Build -gt 0){$v.Major.ToString()+'.'+$v.Minor+'.'+($v.Build-1)}else{'1.5.18'}
  function Feed([string]$offerVersion){
   [ordered]@{schema=1;architecture='full-host-gui';ready=$true;version=$offerVersion;tag=('v'+$offerVersion);asset=('RDC.Relay.Setup.v'+$offerVersion+'.exe');sha256=('a'*64);bytes=1000}
  }
  function Offer($manifest){Get-RdcAvailableVersionFromManifest ($manifest|ConvertTo-Json -Compress)}
  Check ($null -eq (Offer (Feed $version)) -and $null -eq (Offer (Feed $previousVersion))) ('same/older refused '+$version)
  Check ((Offer (Feed $nextVersion)) -ceq $nextVersion -and $script:rdcFullHostOffer.Digest -ceq ('A'*64) -and $script:rdcFullHostOffer.Bytes -eq 1000) ('newer offer and normalized digest '+$version)
  $expectedUri='https://github.com/Rubo-Facility/RDC-Relay/releases/download/v'+$nextVersion+'/RDC.Relay.Setup.v'+$nextVersion+'.exe'
  Check ($script:rdcFullHostOffer.Uri.AbsoluteUri -ceq $expectedUri) ('canonical release URL '+$version)
  foreach($case in @(
   @{Key='schema';Value='1'},@{Key='architecture';Value='legacy'},@{Key='ready';Value='true'},@{Key='ready';Value=$false},
   @{Key='version';Value='not-a-version'},@{Key='tag';Value='wrong'},@{Key='asset';Value='../setup.exe'},
   @{Key='sha256';Value='invalid'},@{Key='bytes';Value='1000'},@{Key='bytes';Value=0},@{Key='bytes';Value=101MB}
  )){
   [void](Offer (Feed $nextVersion))
   $manifest=Feed $nextVersion;$manifest[$case.Key]=$case.Value
   Check ($null -eq (Offer $manifest) -and !$script:rdcFullHostOffer) ('bad '+$case.Key+' clears stale offer '+$version)
  }
  [void](Offer (Feed $nextVersion))
  Check ($null -eq (Get-RdcAvailableVersionFromManifest '{') -and !$script:rdcFullHostOffer) ('malformed JSON clears offer '+$version)
  Check ($null -eq (Get-RdcAvailableVersionFromManifest '{"version":"99.0.0","files":[{"name":"update.ps1"}]}')) ('flat legacy feed refused '+$version)
  foreach($url in @('https://github.com/a','https://objects.githubusercontent.com/a','https://release-assets.githubusercontent.com/a')){
   Check (Test-RdcFullHostAssetUri ([Uri]$url)) ('allowed asset host '+$url+' '+$version)
  }
  foreach($url in @('http://github.com/a','https://github.com.evil.invalid/a','https://evil.invalid/a','https://github.com:444/a','https://u@github.com/a')){
   Check (!(Test-RdcFullHostAssetUri ([Uri]$url))) ('refused asset URI '+$url+' '+$version)
  }
  [byte[]]$sampleBytes=77,90,1,2,3,4
  $hashAlgorithm=[Security.Cryptography.SHA256]::Create()
  try{$digest=[BitConverter]::ToString($hashAlgorithm.ComputeHash($sampleBytes)).Replace('-','')}finally{$hashAlgorithm.Dispose()}
  $candidate=[pscustomobject]@{Version=$nextVersion;Digest=$digest;Bytes=$sampleBytes.Length}
  Check (Test-RdcFullHostBytes $sampleBytes $candidate) ('correct fixture bytes '+$version)
  $candidate.Digest='A'*64
  Check (!(Test-RdcFullHostBytes $sampleBytes $candidate)) ('wrong digest refused '+$version)
  $candidate.Digest=$digest;$candidate.Bytes=5
  Check (!(Test-RdcFullHostBytes $sampleBytes $candidate)) ('wrong length refused '+$version)
  $candidate.Bytes=$sampleBytes.Length
  $sampleBytes[0]=0
  Check (!(Test-RdcFullHostBytes $sampleBytes $candidate)) ('non-MZ/tampered bytes refused '+$version)
  $script:sha='a'*40
  $script:refUrl='https://api.github.com/repos/Rubo-Facility/RDC-Relay/git/ref/heads/stable'
  $script:manifestUrl='https://raw.githubusercontent.com/Rubo-Facility/RDC-Relay/'+$script:sha+'/Source/full-host-update-manifest.json'
  $script:refBody='{"ref":"refs/heads/stable","object":{"type":"commit","sha":"'+$script:sha+'"}}'
  $script:manifestBody=(Feed $nextVersion)|ConvertTo-Json -Compress
  $script:rdcNoticeHttp=[pscustomobject]@{}
  $script:rdcNoticeHttp|Add-Member ScriptMethod GetStringAsync {
   param([string]$url)
   [void]$script:calls.Add($url)
   if($url -ceq $script:refUrl){$raw=$script:refBody}
   elseif($url -ceq $script:manifestUrl){$raw=$script:manifestBody}
   else{throw 'UNEXPECTED_FIXTURE_URL'}
   [Threading.Tasks.Task]::FromResult([string]$raw)
  }
  function Show-RdcUpdateNotice($offered){$script:shown=$offered}
  function Hide-RdcUpdateNotice{$script:shown=$null}
  function Add-Log($message){$script:logs++}
  $nl=[Environment]::NewLine
  $script:enableUpdateNotice=$true;$script:rdcFullHostDownload=$null;$script:rdcNoticeActive=$false
  function Poll{
   $script:calls=New-Object 'Collections.Generic.List[string]'
   $script:shown=$null;$script:logs=0
   $script:rdcNoticeCheckTask=$null;$script:rdcNoticeCheckPhase='';$script:rdcNoticeNextCheck=(Get-Date).AddSeconds(-1)
   1..3|ForEach-Object{Update-RdcUpdateNoticePolling}
  }
  Poll
  Check ($script:calls.Count -eq 2 -and $script:calls[0] -ceq $script:refUrl -and $script:calls[1] -ceq $script:manifestUrl -and $script:shown -ceq $nextVersion -and $script:logs -eq 0) ('passive polling pins canonical commit '+$version)
  foreach($bad in @( ('{"ref":"refs/heads/main","object":{"type":"commit","sha":"'+$script:sha+'"}}'), ('{"ref":"refs/heads/stable","object":{"type":"tag","sha":"'+$script:sha+'"}}'), '{"ref":"refs/heads/stable","object":{"type":"commit","sha":"bad"}}')){
   $script:refBody=$bad;Poll
   Check ($script:calls.Count -eq 1 -and !$script:shown -and $script:logs -eq 1) ('invalid ref blocks fetch '+$version)
  }
  $script:rdcFullHostDownload=[pscustomobject]@{Fixture=$true};Poll
  Check ($script:calls.Count -eq 0) ('active download suppresses polling '+$version)
  $script:rdcFullHostDownload=$null;$script:enableUpdateNotice=$false;Poll
  Check ($script:calls.Count -eq 0) ('disabled notice suppresses polling '+$version)
 }
}finally{[IO.Directory]::Delete($trial,$true)}
'RDC_NUMERIC_UPDATE_CONTRACT_PASS='+$pass+' FAIL=0'
