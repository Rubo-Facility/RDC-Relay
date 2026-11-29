# Test-only trusted artifact admission, before reflection loads compiled Setup.
# The caller MUST supply the expected digest from the trusted build result.
# Hash equality does not establish trust if the caller got the digest from an untrusted package.
function Read-RdcTestSetupIdentity {
 param(
  [Parameter(Mandatory=$true)][string]$Package,
  [Parameter(Mandatory=$true)][string]$ExpectedVersion,
  [Parameter(Mandatory=$true)][string]$ExpectedSetupSha256
 )
 if($ExpectedVersion -cnotmatch '\A(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\z'){throw 'TEST_SETUP_VERSION_ARGUMENT'}
 try{$v=[Version]$ExpectedVersion}catch{throw 'TEST_SETUP_VERSION_ARGUMENT'}
 if($v -lt [Version]'1.6.0'){throw 'TEST_SETUP_VERSION_ARGUMENT'}
 if($ExpectedSetupSha256 -cnotmatch '\A[0-9a-fA-F]{64}\z'){throw 'TEST_SETUP_HASH_ARGUMENT'}
 $packageRoot=[IO.Path]::GetFullPath($Package)
 $setup=Join-Path $packageRoot ('RDC.Relay.Setup.v'+$ExpectedVersion+'.exe')
 for($p=$setup;$p;){
  if(([IO.File]::Exists($p) -or [IO.Directory]::Exists($p)) -and ([IO.File]::GetAttributes($p) -band [IO.FileAttributes]::ReparsePoint)){throw 'TEST_SETUP_REPARSE'}
  $parent=[IO.Path]::GetDirectoryName($p)
  if(!$parent -or $parent -ceq $p){break}
  $p=$parent
 }
 if(![IO.File]::Exists($setup)){throw 'TEST_SETUP_MISSING'}
 $file=New-Object IO.FileInfo($setup)
 if($file.Length -le 0 -or $file.Length -gt 100MB){throw 'TEST_SETUP_SIZE'}
 # Hold the file open without write/delete sharing through validation.
 $stream=[IO.File]::Open($setup,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
 try{
  if($stream.Length -le 0 -or $stream.Length -gt 100MB){throw 'TEST_SETUP_SIZE'}
  $data=New-Object byte[] ([int]$stream.Length)
  $at=0
  while($at -lt $data.Length){$read=$stream.Read($data,$at,$data.Length-$at);if($read -le 0){throw 'TEST_SETUP_SHORT_READ'};$at+=$read}
  $sha=[Security.Cryptography.SHA256]::Create()
  try{$digest=[BitConverter]::ToString($sha.ComputeHash($data)).Replace('-','')}finally{$sha.Dispose()}
  if($digest -cne $ExpectedSetupSha256.ToUpperInvariant()){throw 'TEST_SETUP_HASH_MISMATCH'}
  $info=[Diagnostics.FileVersionInfo]::GetVersionInfo($setup)
  if($info.FileVersion -cne ($ExpectedVersion+'.0') -or $info.CompanyName -cne 'RUBASS'){throw 'TEST_SETUP_PE_IDENTITY'}
  return [pscustomobject]@{Path=$setup;Bytes=$data;Sha256=$digest;Version=$ExpectedVersion}
 }finally{$stream.Dispose()}
}
