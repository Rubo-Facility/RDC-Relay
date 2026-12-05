# Isolated state-store boundary tests, no live process, window or power operations.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
Add-Type -Path @((Join-Path $root 'Source\RdcOwnerProcess.cs'),(Join-Path $root 'Source\RdcOwnerRemoteState.cs'))
$pass=0
function Check([bool]$ok,[string]$name){if(!$ok){throw ('FAIL '+$name)};$script:pass++;'PASS '+$name}
function Managed($state,$detail){$x=New-Object RdcOwnerRemoteState;$x.EnableManaged();$x.ManagedStatus(12345,$true,$state,$detail);return $x}
function IdentitySame($a,$b){return ($a.sessionId -ceq $b.sessionId -and $a.ownership -ceq $b.ownership -and $a.processPid -eq $b.processPid -and $a.processAlive -ceq $b.processAlive -and $a.canStop -eq $b.canStop -and $a.canReconnect -eq $b.canReconnect -and $a.canStart -eq $b.canStart)}
function LogSame($a,$b){return ($a.logCursor -eq $b.logCursor -and $a.logStreamEpoch -eq $b.logStreamEpoch -and ($a.tail -join '|') -ceq ($b.tail -join '|'))}
$detail=[RdcOwnerRemoteState]::PowerUnconfirmedDetail
$m=Managed 'Ready' 'fixture'
$m.AddSyntheticLogLine('Remote tool started')
$a=$m.Snapshot();$m.InvalidatePowerEvidence();$b=$m.Snapshot()
Check ($b.state -ceq 'Reconnecting' -and $b.status -ceq $detail -and $b.transportReady -ceq 'not_connected') 'managed Ready revoked, not quiet lease'
Check ($b.toolActivity -ceq 'idle' -and !$b.toolFault) 'active call display invalidated without completion'
Check (IdentitySame $a $b) 'managed authority and PID preserved'
Check (LogSame $a $b) 'history and log generation preserved'
Check ($b.revision -eq $a.revision+1) 'one atomic state revision'
$m.InvalidatePowerEvidence();Check (($m.Snapshot()).revision -eq $b.revision) 'repeated invalidation idempotent'
$m.ManagedStatus(12345,$true,'Ready','fixture fresh proof')
Check (($m.Snapshot()).transportReady -ceq 'MANAGED_READY') 'caller can publish independently validated fresh Ready'
$m.AddSyntheticLogLine('Remote tool started');$m.AddSyntheticLogLine('Remote tool completed')
Check (($m.Snapshot()).toolActivity -ceq 'hold') 'ordinary hold still works'
$m.InvalidatePowerEvidence();Check (($m.Snapshot()).toolActivity -ceq 'idle') 'stale hold cleared'
$m=Managed 'Ready' 'fixture';$m.AddSyntheticLogLine('Remote tool started')
$m.ManagedStatus(12345,$true,'Reconnecting','Remote channel unconfirmed; awaiting new connectivity evidence')
Check (($m.Snapshot()).toolActivity -ceq 'working') 'ordinary quiet lease preserves activity before boundary'
$m.InvalidatePowerEvidence();$b=$m.Snapshot()
Check ($b.status -ceq $detail -and $b.toolActivity -ceq 'idle') 'power boundary revokes quiet lease'
foreach($status in @('Remote session expired','Remote authorization timed out')){
 $m=Managed 'Fault' $status;$a=$m.Snapshot();$m.InvalidatePowerEvidence();$b=$m.Snapshot()
 Check ($b.state -ceq 'Fault' -and $b.status -ceq $status -and (IdentitySame $a $b)) ('terminal auth preserved: '+$status)
}
$m=Managed 'AuthPending' 'fixture auth';$a=$m.Snapshot();$m.InvalidatePowerEvidence();$b=$m.Snapshot()
Check ($b.state -ceq 'AuthPending' -and $b.authState -ceq 'MANAGED_AUTH' -and (IdentitySame $a $b)) 'pending auth preserved'
$m=New-Object RdcOwnerRemoteState;$m.EnableManaged();$a=$m.Snapshot();$m.InvalidatePowerEvidence();$b=$m.Snapshot()
Check ($b.state -ceq 'Disconnected' -and $b.revision -eq $a.revision -and (IdentitySame $a $b)) 'explicit disconnected state untouched'
$o=New-Object RdcOwnerRemoteState;$o.AttachObservedReadOnly(54321);$o.UpdateObservedReadOnly($true,'Ready','fixture')
$o.AddObservedMarker('Remote tool started');$a=$o.Snapshot();$o.InvalidatePowerEvidence();$b=$o.Snapshot()
Check ($b.state -ceq 'Reconnecting' -and $b.transportReady -ceq 'not_connected' -and $b.toolActivity -ceq 'idle') 'observed Ready and activity revoked'
Check ((IdentitySame $a $b) -and !$b.canStop -and !$b.canReconnect) 'observed read-only authority unchanged'
Check (LogSame $a $b) 'observed log cursor and tail preserved'
$f=New-Object RdcOwnerRemoteState;$f.AcceptFakeObservation('Ready','fake');$a=$f.Snapshot();$f.InvalidatePowerEvidence()
Check (($f.Snapshot()).revision -eq $a.revision -and ($f.Snapshot()).state -ceq 'Ready') 'fake mode untouched'
$m=Managed 'Ready' 'fixture';$m.AddSyntheticLogLine('Remote tool started');$m.AddSyntheticLogLine('Remote tool failed');$a=$m.Snapshot();$m.InvalidatePowerEvidence();$b=$m.Snapshot()
Check (!$b.toolFault -and (LogSame $a $b)) 'stale tool-fault presentation reset without erasing journal'
"RDC_POWER_EVIDENCE_PASS=$pass"