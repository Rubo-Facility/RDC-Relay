# Self-test artifact admission with an inert locally compiled PE, never launched.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Read-RdcTestSetupIdentity.ps1')
$pass=0
function Check([bool]$ok,[string]$label){if(!$ok){throw ('FAIL '+$label)};$script:pass++;'PASS '+$label}
$trial=Join-Path ([IO.Path]::GetTempPath()) ('RdcSetupIdentity-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($trial)
try{
 $v='2.3.4';$exe=Join-Path $trial ('RDC.Relay.Setup.v'+$v+'.exe')
 $cs=Join-Path $trial 'Fixture.cs'
 [IO.File]::WriteAllText($cs,'[assembly:System.Reflection.AssemblyCompany("RUBASS")][assembly:System.Reflection.AssemblyVersion("2.3.4.0")][assembly:System.Reflection.AssemblyFileVersion("2.3.4.0")] public static class InertFixture { public static void Main() {} }')
 $compiler=@((Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'),(Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe'))|Where-Object{[IO.File]::Exists($_)}|Select-Object -First 1
 if(!$compiler){throw 'TEST_FIXTURE_COMPILER_MISSING'}
 & $compiler /nologo /target:exe ('/out:'+$exe) $cs
 if($LASTEXITCODE -ne 0){throw 'TEST_FIXTURE_COMPILE'}
 $digest=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
 $identity=Read-RdcTestSetupIdentity -Package $trial -ExpectedVersion $v -ExpectedSetupSha256 $digest.ToLowerInvariant()
 Check ($identity.Version -ceq $v -and $identity.Sha256 -ceq $digest -and $identity.Path -ceq $exe -and [Convert]::ToBase64String($identity.Bytes) -ceq [Convert]::ToBase64String([IO.File]::ReadAllBytes($exe))) 'future version exact bytes admitted'
 function Refused([string]$version,[string]$hash,[string]$reason){
  try{[void](Read-RdcTestSetupIdentity -Package $trial -ExpectedVersion $version -ExpectedSetupSha256 $hash);return $false}catch{return $_.Exception.Message -ceq $reason}
 }
 Check (Refused '2.3.4' ('A'*64) 'TEST_SETUP_HASH_MISMATCH') 'wrong expected digest denied'
 Check (Refused '2.3.5' $digest 'TEST_SETUP_MISSING') 'wrong expected version cannot select another artifact'
 Check (Refused '../2.3.4' $digest 'TEST_SETUP_VERSION_ARGUMENT') 'path-like version denied'
 Check (Refused '1.5.18' $digest 'TEST_SETUP_VERSION_ARGUMENT') 'retired version denied'
 Check (Refused $v 'invalid' 'TEST_SETUP_HASH_ARGUMENT') 'malformed digest denied'
 $renamed=Join-Path $trial 'RDC.Relay.Setup.v2.3.5.exe'
 [IO.File]::Copy($exe,$renamed,$false)
 Check (Refused '2.3.5' $digest 'TEST_SETUP_PE_IDENTITY') 'renaming cannot change embedded PE version'
 [IO.File]::AppendAllText($exe,'tamper')
 Check (Refused $v $digest 'TEST_SETUP_HASH_MISMATCH') 'modified artifact denied'
}finally{[IO.Directory]::Delete($trial,$true)}
'RDC_SETUP_IDENTITY_PASS='+$pass+' FAIL=0'
