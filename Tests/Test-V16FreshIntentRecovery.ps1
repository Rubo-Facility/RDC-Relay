# Current production startup intent methods; all paths are synthetic Temp.
# Do not call FinishFreshIntent, registration, dispatcher or activation methods.
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
Add-Type -Path (Join-Path $repo 'Source\RdcOwnerStartup.cs') -ReferencedAssemblies @('System.dll','System.Core.dll','System.Web.Extensions.dll','System.Security.dll')
$pass=0
function Check([bool]$ok,[string]$label){if(!$ok){throw ('FAIL '+$label)};$script:pass++;'PASS '+$label}
function Refuse([scriptblock]$call,[string]$reason){
 try{[void](& $call);return $false}catch{$e=$_.Exception;while($e.InnerException){$e=$e.InnerException};if($e.Message -cne $reason){Write-Host ('EXPECTED='+$reason+' ACTUAL='+$e.Message)};return $e.Message -ceq $reason}
}
$root=Join-Path ([IO.Path]::GetTempPath()) ('RdcFreshIntent-'+[guid]::NewGuid().ToString('N'))
$local=Join-Path $root 'local';$release=Join-Path $root 'release';$other=Join-Path $root 'other'
foreach($p in @($local,$release,$other)){[void][IO.Directory]::CreateDirectory($p)}
$marker=Join-Path $local 'RDCRelayFirstInstall.pending'
$archive=Join-Path $local 'fresh-intent.removed'
$manifest=Join-Path $release 'owner-source-manifest.json'
try{
 [IO.File]::WriteAllText($manifest,'fixture release A')
 [IO.File]::WriteAllText((Join-Path $other 'owner-source-manifest.json'),'fixture release B')
 $digest=(Get-FileHash -LiteralPath $manifest -Algorithm SHA256).Hash.ToLowerInvariant()
 Check (![RdcOwnerStartup]::BeginFreshIntent($release,$local,$false) -and ![IO.File]::Exists($marker)) 'repair does not invent first-install intent'
 [RdcOwnerStartup]::RetireFreshIntent($release,$local,$archive)
 Check (![IO.File]::Exists($archive)) 'removal without intent does not create archive'
 Check ([RdcOwnerStartup]::BeginFreshIntent($release,$local,$true)) 'first install writes intent'
 Check ([IO.File]::ReadAllText($marker) -ceq $digest -and [RdcOwnerStartup]::FreshIntentExists($local)) 'durable marker binds exact manifest digest'
 Check ([RdcOwnerStartup]::BeginFreshIntent($release,$local,$false) -and @([IO.Directory]::GetFiles($local)).Count -eq 1) 'interrupted same-package retry idempotent'
 Check (Refuse {[RdcOwnerStartup]::BeginFreshIntent($other,$local,$false)} 'V16_FRESH_INTENT_COLLISION') 'foreign retry refused'
 Check (Refuse {[RdcOwnerStartup]::RetireFreshIntent($other,$local,$archive)} 'V16_FRESH_INTENT_COLLISION') 'foreign removal refused'
 Check ([IO.File]::ReadAllText($marker) -ceq $digest -and ![IO.File]::Exists($archive)) 'foreign operations preserve original marker'
 [IO.File]::WriteAllText($archive,'foreign archive')
 Check (Refuse {[RdcOwnerStartup]::RetireFreshIntent($release,$local,$archive)} 'V16_FRESH_INTENT_ARCHIVE_COLLISION') 'existing archive cannot be overwritten'
 Check ([IO.File]::ReadAllText($archive) -ceq 'foreign archive' -and [IO.File]::ReadAllText($marker) -ceq $digest) 'archive collision nonmutating'
 [IO.File]::Delete($archive)
 [RdcOwnerStartup]::RetireFreshIntent($release,$local,$archive)
 Check (![IO.File]::Exists($marker) -and [IO.File]::ReadAllText($archive) -ceq $digest) 'removal archives exact pending intent'
 Check (Refuse {[RdcOwnerStartup]::RestoreRetiredFreshIntent($other,$local,$archive)} 'V16_FRESH_INTENT_ARCHIVE_IDENTITY') 'foreign archive identity denied'
 Check ([RdcOwnerStartup]::BeginFreshIntent($other,$local,$true)) 'new install creates distinct intent'
 $new=[IO.File]::ReadAllText($marker)
 Check (Refuse {[RdcOwnerStartup]::RestoreRetiredFreshIntent($release,$local,$archive)} 'V16_FRESH_INTENT_COLLISION') 'rollback cannot overwrite new intent'
 Check ([IO.File]::ReadAllText($marker) -ceq $new -and [IO.File]::ReadAllText($archive) -ceq $digest) 'both markers preserved on rollback collision'
 [IO.File]::Delete($marker)
 [RdcOwnerStartup]::RestoreRetiredFreshIntent($release,$local,$archive)
 Check ([IO.File]::ReadAllText($marker) -ceq $digest -and ![IO.File]::Exists($archive)) 'rollback restores exact original intent'
 [RdcOwnerStartup]::RestoreRetiredFreshIntent($release,$local,$archive)
 Check ([IO.File]::ReadAllText($marker) -ceq $digest) 'rollback retry without archive is harmless'
 [IO.File]::WriteAllText($marker,'corrupt')
 Check (Refuse {[RdcOwnerStartup]::BeginFreshIntent($release,$local,$true)} 'V16_FRESH_INTENT_COLLISION') 'corrupt marker fails closed'
 Check ([IO.File]::ReadAllText($marker) -ceq 'corrupt') 'corrupt evidence not overwritten'
 [IO.File]::Delete($marker)
 [void][IO.Directory]::CreateDirectory($marker)
 try{Check (Refuse {[RdcOwnerStartup]::BeginFreshIntent($release,$local,$true)} 'V16_FRESH_INTENT_COLLISION') 'directory collision denied'}finally{[IO.Directory]::Delete($marker)}
 [IO.File]::Delete($manifest)
 Check (Refuse {[RdcOwnerStartup]::BeginFreshIntent($release,$local,$true)} 'V16_FRESH_INTENT_MANIFEST') 'missing manifest denied'
 Check (@([IO.Directory]::GetFileSystemEntries($local)).Count -eq 0) 'failed intent leaves no temporary files'
}finally{[IO.Directory]::Delete($root,$true)}
'RDC_FRESH_INTENT_RECOVERY_PASS='+$pass+' FAIL=0'
