# Current IPC serialization and constructor boundaries; no server start,
# named-pipe connection, process, registry, live Host or Remote.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
Add-Type -Path (Join-Path $root 'Source\RdcOwnerWire.cs') -ReferencedAssemblies @('System.dll','System.Core.dll','System.Web.Extensions.dll','System.Security.dll')
$pass=0
function Check([bool]$ok,[string]$name){if(!$ok){throw ('FAIL '+$name)};$script:pass++;'PASS '+$name}
$generation=[guid]::NewGuid().ToString('N')
$nonce='synthetic-test-nonce'
$ids=New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
foreach($seq in @(0L,1L,127L,128L,4294967296L)){
 $json=[RdcOwnerWire]::Request('GET_SNAPSHOT',$nonce,$generation,7,$null,$seq)
 $map=[RdcOwnerWire]::Decode($json)
 $id=[RdcOwnerWire]::String($map,'requestId')
 Check ($id -match '^[a-f0-9]{32}$' -and $id.StartsWith($seq.ToString('x16')) -and $ids.Add($id)) ('generated request identity '+$seq)
 Check ([RdcOwnerWire]::String($map,'type') -ceq 'GET_SNAPSHOT' -and [RdcOwnerWire]::String($map,'nonce') -ceq $nonce -and [RdcOwnerWire]::String($map,'hostGeneration') -ceq $generation -and [RdcOwnerWire]::Number($map,'protocol') -eq 1 -and [RdcOwnerWire]::Number($map,'requestSequence') -eq $seq -and [RdcOwnerWire]::Number($map,'afterSequence') -eq 7) ('request fields round trip '+$seq)
}
$fixed=[RdcOwnerWire]::Decode([RdcOwnerWire]::Request('GET_EVENTS',$nonce,$generation,42,'fixture-id',8))
Check ([RdcOwnerWire]::String($fixed,'requestId') -ceq 'fixture-id' -and [RdcOwnerWire]::Number($fixed,'afterSequence') -eq 42) 'explicit request identity and cursor preserved'
$unicode=[char]::ConvertFromUtf32(0x1F680)+[char]0x0410
$m=[RdcOwnerWire]::Decode([RdcOwnerWire]::Json.Serialize(@{text=$unicode}))
Check ([RdcOwnerWire]::String($m,'text') -ceq $unicode) 'Unicode JSON round trip'
$m=[RdcOwnerWire]::Decode('{"numeric":12,"bad":"not-a-number","null":null,"text":"ok"}')
Check ([RdcOwnerWire]::String($m,'numeric') -ceq '' -and [RdcOwnerWire]::String($m,'missing') -ceq '' -and [RdcOwnerWire]::String($m,'text') -ceq 'ok') 'string accessor does not coerce numbers'
Check ([RdcOwnerWire]::Number($m,'bad',-9) -eq -9 -and [RdcOwnerWire]::Number($m,'missing',-9) -eq -9 -and [RdcOwnerWire]::Number($m,'null',-9) -eq -9) 'invalid numeric access uses explicit fallback'
foreach($bad in @('[]','null','"text"','42','{')){
 $rejected=$false
 try{[void][RdcOwnerWire]::Decode($bad)}catch{$rejected=$true}
 Check $rejected ('reject nonobject or malformed JSON '+$bad)
}
foreach($bad in @('rdc-rc1-gui-short',('rdc-rc1-other-'+$generation),'unrelated-pipe',('rdc-rc1-gui-'+$generation.ToUpperInvariant()))){
 $server=$null;$rejected=$false
 try{$server=[RdcOwnerServer]::new($bad,$null)}catch{$rejected=$true}finally{if($server){$server.Dispose()}}
 Check $rejected ('reject non-instance pipe name '+$bad)
}
foreach($kind in @('gui','ctl')){
 $server=[RdcOwnerServer]::new(('rdc-rc1-'+$kind+'-'+$generation),$null)
 try{Check ($server.Active -eq 0 -and $server.PeakActive -eq 0) ('valid instance name accepted without starting '+$kind)}finally{$server.Dispose()}
}
'RDC_OWNER_WIRE_CONTRACT_PASS='+$pass
