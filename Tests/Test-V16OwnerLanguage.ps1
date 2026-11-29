# Isolated production locale reader/writer and GUI+tray resource binding.
# Uses only a disposable temp directory; no Host, Remote, installed client, or live preference writes.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$sourceRoot=Join-Path $root 'Source'
Add-Type -Path (Join-Path $sourceRoot 'RdcUiLanguage.cs') -ReferencedAssemblies @(
 'System.dll','System.Core.dll','System.Web.Extensions.dll')
$pass=0;$fail=0
function Check([bool]$ok,[string]$label){
 if($ok){$script:pass++;Write-Output ('PASS '+$label)}
 else{$script:fail++;Write-Output ('FAIL '+$label)}
}
$testRoot=Join-Path ([IO.Path]::GetTempPath()) ('RdcUiLang-'+[Guid]::NewGuid().ToString('N'))
$state=Join-Path $testRoot 'state'
$path=Join-Path $state 'ui-language.json'
try{
 Check ([RdcUiLanguage]::ReadPreference($path) -ceq 'ru-RU' -and -not [IO.File]::Exists($path)) 'missing preference preserves existing Russian without writing'
 Check ([RdcUiLanguage]::Supported('en-US') -and [RdcUiLanguage]::Supported('ru-RU') -and
  -not [RdcUiLanguage]::Supported('fr-FR')) 'locale allowlist accepts only Russian/English'
 [RdcUiLanguage]::SetPreference($path,'en-US')
 Check ([RdcUiLanguage]::ReadPreference($path) -ceq 'en-US') 'English selection persisted atomically and read back'
 Check ([IO.File]::ReadAllText($path,[Text.Encoding]::UTF8) -ceq '{"version":1,"locale":"en-US"}') 'preference is bounded versioned JSON'
 [RdcUiLanguage]::SetPreference($path,'ru-RU')
 Check ([RdcUiLanguage]::ReadPreference($path) -ceq 'ru-RU') 'switching back to Russian persists correctly'
 Check (@(Get-ChildItem -LiteralPath $state -Filter '*.tmp').Count -eq 0 -and
  @(Get-ChildItem -LiteralPath $state -Filter '*.bak').Count -eq 0) 'atomic replace leaves no temp files'
 $denied=$false
 try{[RdcUiLanguage]::SetPreference($path,'de-DE')}catch{$denied=$true}
 Check ($denied -and [RdcUiLanguage]::ReadPreference($path) -ceq 'ru-RU') 'unsupported language refused without changing saved choice'
 [IO.File]::WriteAllText($path,'{"version":1,"locale":"fr-FR"}',(New-Object Text.UTF8Encoding($false)))
 Check ([RdcUiLanguage]::ReadPreference($path) -ceq 'ru-RU') 'unsupported saved locale safely falls back to Russian'
 [IO.File]::WriteAllText($path,'broken',(New-Object Text.UTF8Encoding($false)))
 Check ([RdcUiLanguage]::ReadPreference($path) -ceq 'ru-RU') 'malformed preference safely falls back to Russian'
 [IO.File]::WriteAllBytes($path,[byte[]]@(255,254,253))
 Check ([RdcUiLanguage]::ReadPreference($path) -ceq 'ru-RU') 'invalid UTF-8 safely falls back to Russian'
 [RdcUiLanguage]::SetPreference($path,'en-US')
 Check ([RdcUiLanguage]::ReadPreference($path) -ceq 'en-US') 'valid choice recovers from malformed preference'
 $ru=[RdcUiLanguage]::LoadResources($sourceRoot,'ru-RU')
 $en=[RdcUiLanguage]::LoadResources($sourceRoot,'en-US')
 # One catalog gate: key sets, resource loader, placeholders and literal binding coverage.
 # Source scanning includes dynamic-key assignments when their values are quoted literals.
 # It does not claim full coverage of computed keys or actual UI rendering.
 Check ($ru.Count -gt 0 -and $en.Count -gt 0) 'both production resource catalogs load'
 $diagKeys=@('MANAGEDOWNERRC1','OBSERVEDREADONLYRC1','FAKEONLYRC1','observedalive','observedexited','MANAGEDREADY','OBSERVEDREADY','notconnected','MANAGEDAUTH','OBSERVEDAUTH','Ready','AuthPending','unknown')
 foreach($v in $diagKeys){$k='diagnostic.value.'+$v;Check ($ru.ContainsKey($k) -and $en.ContainsKey($k)) ('diagnostic enum localized '+$k)}
 $missingRu=@($en.Keys|Where-Object{-not $ru.ContainsKey($_)})
 $missingEn=@($ru.Keys|Where-Object{-not $en.ContainsKey($_)})
 Check ($missingRu.Count -eq 0 -and $missingEn.Count -eq 0) ('exact locale key parity; missing RU='+($missingRu -join ',')+' EN='+($missingEn -join ','))
 $formatIssues=New-Object 'System.Collections.Generic.List[string]'
 $pattern='\{[A-Za-z][A-Za-z0-9_]*\}|\{\d+(?::[^{}]+)?\}'
 foreach($key in $ru.Keys){
  if(-not $en.ContainsKey($key)){continue}
  $r=[string]$ru[$key];$e=[string]$en[$key]
  $rp=@([regex]::Matches($r,$pattern)|ForEach-Object{$_.Value}|Sort-Object -CaseSensitive)
  $ep=@([regex]::Matches($e,$pattern)|ForEach-Object{$_.Value}|Sort-Object -CaseSensitive)
  if([string]::IsNullOrWhiteSpace($r) -or [string]::IsNullOrWhiteSpace($e) -or
     ($rp -join '|') -cne ($ep -join '|') -or
     $r.StartsWith(' ') -ne $e.StartsWith(' ') -or $r.EndsWith(' ') -ne $e.EndsWith(' ') -or
     [regex]::Matches($r,'\n').Count -ne [regex]::Matches($e,'\n').Count){
    $formatIssues.Add($key)
  }
 }
 Check ($formatIssues.Count -eq 0) ('locale values, placeholder multiplicity, edge spaces and newlines; invalid='+($formatIssues -join ','))
 $bindingFiles=@('rc1-owner-gui.ps1','remote-window.ps1','RdcOwnerRuntime.cs','RdcUiLanguage.cs','update-notice.ps1')
 $literalPattern='[''"]((?:update|journal|tray|gui|installer|owner|legacy|settings|dialog|help)\.[a-zA-Z][a-zA-Z0-9]*(?:\.[a-zA-Z][a-zA-Z0-9]*)*)[''"]'
 $used=New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
 foreach($file in $bindingFiles){
  $sourceText=[IO.File]::ReadAllText((Join-Path $sourceRoot $file),[Text.Encoding]::UTF8)
  foreach($match in [regex]::Matches($sourceText,$literalPattern)){
   $key=$match.Groups[1].Value
   if($key -ceq 'update.ps1'){continue} # module filename, not a translation key
   [void]$used.Add($key)
  }
  # Direct literal calls also catch a newly introduced namespace.
  foreach($callPattern in @(
    "(?:Get-RdcOwnerUiText|Get-RdcOwnerDialogText|Get-Rc1JournalUiText|Get-RdcOwnerNoticeText)\s+'([^']+)'",
    'RdcUiLanguage\.Text\(\s*catalog\s*,\s*"([^"]+)"'
  )){
   foreach($match in [regex]::Matches($sourceText,$callPattern)){[void]$used.Add($match.Groups[1].Value)}
  }
 }
 $missing=@($used|Where-Object{-not $ru.ContainsKey($_) -or -not $en.ContainsKey($_)}|Sort-Object -CaseSensitive)
 Check ($used.Count -gt 0 -and $missing.Count -eq 0) ('all '+$used.Count+' current literal UI binding keys exist in both catalogs; missing='+($missing -join ','))
 $machine=@('Remote Connection','START','STOP','GET_SNAPSHOT','GET_EVENTS','REMOTE_ACTION','OPEN_EXTERNAL','AuthPending','Ready')
 Check (@($machine|Where-Object{$ru.ContainsKey($_) -or $en.ContainsKey($_)}).Count -eq 0) 'invariant machine values are not translation keys'
 $ownerText=[IO.File]::ReadAllText((Join-Path $sourceRoot 'rc1-owner-gui.ps1'))
 Check (@(@('Remote Connection','GET_SNAPSHOT','REMOTE_ACTION','AuthPending')|Where-Object{-not $ownerText.Contains($_)}).Count -eq 0) 'protected protocol and vendor markers remain in Owner source'
 Check ([RdcUiLanguage]::Text($en,'tray.menu.start','Запустить') -ceq 'Start' -and
  [RdcUiLanguage]::Text($ru,'tray.menu.start','X') -ceq 'Запустить') 'fixed UI keys produce correct English and Russian labels'
 Check ([RdcUiLanguage]::Text($en,'missing.translation.key','Русский резерв') -ceq 'Русский резерв') 'missing key falls back to Russian without an exception'
 Check (([RdcUiLanguage]::LoadResources($sourceRoot,'fr-FR')).Count -eq 0) 'unsupported resource locale has no catalog'
 $fakeSource=Join-Path $testRoot 'source'
 $fakeLang=Join-Path $fakeSource 'lang'
 [IO.Directory]::CreateDirectory($fakeLang) | Out-Null
 Copy-Item -LiteralPath (Join-Path $sourceRoot 'lang\en-US.json') -Destination (Join-Path $fakeLang 'en-US.json')
 $malformed=Join-Path $fakeLang 'en-US.json'
 [IO.File]::WriteAllText($malformed,'{"schema":"other"}',(New-Object Text.UTF8Encoding($false)))
 Check (([RdcUiLanguage]::LoadResources($fakeSource,'en-US')).Count -eq 0) 'wrong schema is rejected without display crash'
 $hostSource=[IO.File]::ReadAllText((Join-Path $sourceRoot 'RdcOwnerRuntime.cs'),[Text.Encoding]::UTF8)
 $gui=[IO.File]::ReadAllText((Join-Path $sourceRoot 'rc1-owner-gui.ps1'),[Text.Encoding]::UTF8)
 $legacy=[IO.File]::ReadAllText((Join-Path $sourceRoot 'remote-window.ps1'),[Text.Encoding]::UTF8)
 Check ($hostSource.Contains('command=="LANGUAGE_RU"||command=="LANGUAGE_EN"') -and
  $hostSource.IndexOf('command=="LANGUAGE_RU"||command=="LANGUAGE_EN"') -lt $hostSource.IndexOf('if(command!="START"&&command!="STOP"')) 'tray language route is isolated before Remote action dispatcher'
 Check ($hostSource.Contains('RdcUiLanguage.SetPreference(RdcUiLanguage.PreferencePath,') -and
  $gui.Contains('Apply-RdcOwnerLocale') -and $gui.Contains('Set-RdcOwnerLocalizedFinishLabel') -and
  -not $legacy.Contains('$accountMenu.Items.Add($languageMenuItem)') -and
  -not $gui.Contains('$languageRuItem.Add_Click')) 'Tray exclusively owns locale choice; GUI retains locale repaint and state-derived action label'
 $packageAllowlist=@(
  (Join-Path $root 'Scripts\build-rc1-full.ps1'),
  (Join-Path $root 'Installer\Rc1CandidateSetup.cs'),
  (Join-Path $root 'Installer\Rc1CandidateLauncher.cs'),
  (Join-Path $root 'Scripts\rc1-private-upgrade-transaction.ps1')
 )
 foreach($listPath in $packageAllowlist){
  $data=[IO.File]::ReadAllText($listPath,[Text.Encoding]::UTF8)
  Check ($data.Contains('RdcUiLanguage.cs') -and
   $data.Contains('lang/ru-RU.json') -and $data.Contains('lang/en-US.json')) (
   'candidate staging/launcher includes code and both language files: '+[IO.Path]::GetFileName($listPath))
 }
 foreach($file in @('rc1-tray-host.ps1','rc1-owner-gui.ps1','remote-window.ps1')){
  $errors=$null;$tokens=$null
  [void][Management.Automation.Language.Parser]::ParseFile((Join-Path $sourceRoot $file),[ref]$tokens,[ref]$errors)
  Check ($errors.Count -eq 0) ('parses '+$file)
 }
}finally{
 if([IO.Directory]::Exists($testRoot)){[IO.Directory]::Delete($testRoot,$true)}
}

# Consolidated startup fallback and transient action presentation contracts.
$src=$sourceRoot
$gui=[IO.File]::ReadAllText((Join-Path $src 'rc1-owner-gui.ps1'),[Text.Encoding]::UTF8)
$renderer=[IO.File]::ReadAllText((Join-Path $src 'remote-window.ps1'),[Text.Encoding]::UTF8)
$keys=@(
 'owner.fallback.status.connecting','owner.fallback.status.authenticating',
 'owner.fallback.status.reconnecting','owner.fallback.status.connectionFault',
 'owner.fallback.status.disconnected','owner.fallback.status.unknown',
 'owner.fallback.status.online','owner.fallback.value.notReported',
 'owner.fallback.value.notStarted','owner.fallback.ownership.managed',
 'owner.fallback.ownership.adopted','owner.fallback.proof.receivedMarker',
 'owner.fallback.proof.unconfirmed','owner.fallback.label.status',
 'owner.fallback.label.user','owner.fallback.label.deviceName',
 'owner.fallback.label.deviceId','owner.fallback.label.process',
 'owner.fallback.label.ownership'
)
foreach($key in $keys){
 Check ($gui.Contains(("Get-RdcOwnerUiText '"+$key+"'")) -and
  $ru.ContainsKey($key) -and $en.ContainsKey($key) -and
  -not [String]::IsNullOrWhiteSpace($ru[$key]) -and
  -not [String]::IsNullOrWhiteSpace($en[$key])) ('source uses both locale values for '+$key)
}
Check (-not $gui.Contains("Get-RdcOwnerUiText 'owner.fallback.status.connected'") -and
 $gui.Contains("Get-RdcOwnerUiText 'owner.fallback.status.online'")) 'Connected is intentionally represented by the Online display key'
Check ($gui.Contains("'Ready' {'Connected'}") -and
 $gui.Contains("'Fault' {'Connection fault'}") -and
 $gui.Contains('switch -CaseSensitive ($safeState)')) 'original validated Host codes select the display-only state label'
Check ($gui.Contains("'Remote Connection'") -and
 $renderer.Contains('const string marker = "Remote Connection";') -and
 $renderer.Contains('StyleStartupBanner(Color leftColor, Color rightColor)')) 'protected banner styling marker is byte-identical'
Check ($gui.Contains('$safeOriginalHeader=$candidateHeader.TrimEnd()') -and
 $gui.Contains('$candidateHeader -cnotmatch') -and
 $gui.Contains('if($safeOriginalHeader){')) 'actual safe vendor header remains unmodified'
foreach($lang in @($ru,$en)){
 Check ($lang['owner.fallback.label.status'].EndsWith(' ') -and
  $lang['owner.fallback.label.user'].EndsWith(' ') -and
  $lang['owner.fallback.label.ownership'].EndsWith(' ')) 'language-specific labels preserve separators'
}
Check ($gui.Contains('$script:ownerLastShownRevision=-1') -and
 $gui.Contains('$script:ownerLastShownRemoteRevision=-1') -and
 $gui.Contains('if($script:ownerRealMode){')) 'locale change prompts fallback refresh using next normal Host snapshot'
Check ($en['owner.fallback.status.online'] -ceq 'Online' -and
 $ru['owner.fallback.status.online'] -cne 'Online') 'English/Russian Online display differs while status code remains invariant'

Check ($en['owner.initial.fakeName'] -ceq 'Test mode' -and
 $en['owner.runtime.notConnected'] -ceq 'Remote NOT connected | RC1') 'English fake-only GUI clearly identifies disconnected test mode'
Check ($en['owner.error.hostDetail'].Contains('stopping is prohibited') -and
 $en['owner.error.navigationDetail'].Contains('Remote was not changed')) 'English IPC/nav failures preserve safety guidance'
Check ($ru['owner.error.actionDetail'].Contains('{action}') -and
 $en['owner.error.actionDetail'].Contains('{action}')) 'denied-action label accepts only one named placeholder'
$code=[IO.File]::ReadAllText((Join-Path $src 'rc1-owner-gui.ps1'),[Text.Encoding]::UTF8)
Check ($code.Contains("switch -CaseSensitive ([string]$"+'script:ownerRequestedAction)') -and
 $code.Contains("'START' {(Get-RdcOwnerUiText") -and $code.Contains("'STOP' {(Get-RdcOwnerUiText") -and
 $code.Contains("'RECONNECT' {(Get-RdcOwnerUiText") -and
 $code.Contains("'SWITCH_ACCOUNT' {(Get-RdcOwnerUiText")) 'action denial displays only allowlisted action names'
Check (-not $code.Contains("'Host не подтвердил '+$"+'script:ownerRequestedAction') -and
 $code.Contains("Get-RdcOwnerUiText 'owner.action.unknown'")) 'unrecognized IPC action never echoed in translated GUI'
Check ($code.Contains("Get-RdcOwnerUiText 'owner.error.hostDetail'") -and
 $code.Contains('$script:ownerCanStop=$false') -and
 $code.Contains('$script:ownerLastSafePresentation=$null')) 'IPC failure keeps stop disabled and invalidates safe display cache'
Check ($code.Contains("Get-RdcOwnerUiText 'owner.initial.fakeEvent'") -and
 $code.Contains("Get-RdcOwnerUiText 'owner.initial.managedEvent'") -and
 $code.Contains("Get-RdcOwnerUiText 'owner.initial.observedEvent'")) 'all three initial GUI activity messages are locale-backed'
$original=[IO.File]::ReadAllText((Join-Path $src 'remote-window.ps1'),[Text.Encoding]::UTF8)
Check ($original.Contains("Get-RdcOwnerDialogText 'owner.progress.switchName'") -and
 $original.Contains('$script:ownerQueuedAction='+ "'SWITCH_ACCOUNT'") -and
 $original.Contains('if ($answer -ne [Windows.Forms.DialogResult]::Yes) { return }')) 'translated account transition retains explicit Yes requirement'


# Production formatter only; no process, clipboard, network or private input.
$t=$null;$e=$null
$diagAst=[Management.Automation.Language.Parser]::ParseFile((Join-Path $sourceRoot 'remote-window.ps1'),[ref]$t,[ref]$e)
foreach($name in @('Get-RdcOwnerWindowsVersion','New-RdcOwnerDiagnosticSnapshot','Get-RdcOwnerDiagnosticReport')){
 $fn=$diagAst.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -ceq $name},$true)
 if(!$fn -or $e.Count){throw 'DIAGNOSTIC_FUNCTION_MISSING'}
 . ([scriptblock]::Create($fn.Extent.Text))
}
function Get-RdcOwnerDialogText([string]$key,[string]$fallback){[RdcUiLanguage]::Text($script:diagCatalog,$key,$fallback)}
$now=[DateTime]::new(2026,11,29,12,34,56,[DateTimeKind]::Utc)
$remote=@{state='Ready';processAlive='observed_alive';transportReady='MANAGED_READY';toolActivity='idle';processPid=987654;status='PRIVATE_STATUS';tail=@('PRIVATE_LOG');user='PRIVATE_EMAIL';deviceId='PRIVATE_ID'}
$header='   - Version:      0.3.4'
$snap=New-RdcOwnerDiagnosticSnapshot $remote 'MANAGED_OWNER_RC1' $now $header
Check ($snap.Count -eq 12 -and $snap.RemoteVersion -ceq '0.3.4' -and $snap.Pid -eq 987654) 'only twelve bounded snapshot fields; actual startup version'
$script:diagCatalog=$en
$report=Get-RdcOwnerDiagnosticReport $snap '1.6.0' 'Windows 11 25H2 (26200.9974)' $false $now
$expected=[string]::Join([Environment]::NewLine,[string[]]@(
 'RDC Relay version: 1.6.0','Windows: Windows 11 25H2 (26200.9974)','Remote version: 0.3.4',
 'Host: Running','Mode: Host-managed','Remote status: Running','Connection: Connected','Authorization: Confirmed','Activity: Waiting','Snapshot time: 2026-11-29 12:34:56 UTC'))
Check ($report.Export -ceq $expected -and $report.Display -ceq ($expected.Replace('Remote status: Running','Remote status: Running'+[Environment]::NewLine+'PID Remote: 987654')) -and $report.Rows.Count -eq 11) 'exact compact report; PID local'
Check ($report.Export -cnotmatch '987654|PRIVATE_|PID Remote:|Requested|Ownership|Transport evidence|Divider|Last observed') 'export excludes private and redundant telemetry'
Check (@($report.Rows|Where-Object {$_.Label -ceq 'Authorization' -and $_.Tone -ceq 'good'}).Count -eq 1) 'confirmed auth positive semantic color'
$script:diagCatalog=$ru
$rr=Get-RdcOwnerDiagnosticReport $snap '1.6.0' 'Windows 11 25H2 (26200.9974)' $false $now
Check ($rr.Export.Contains('Авторизация: Подтверждена') -and $rr.Export.Contains('Версия Remote: 0.3.4') -and !$rr.Export.Contains('987654')) 'Russian localized compact report'
$script:diagCatalog=$en
foreach($when in @($now.AddSeconds(5.001),$now.AddSeconds(-1))){
 $stale=Get-RdcOwnerDiagnosticReport $snap '1.6.0' '' $false $when
 Check ($stale.Export.Contains('Host: Unknown') -and $stale.Export.Contains('Connection: Unknown') -and $stale.Display.Contains('PID Remote: Unknown')) 'expired or future evidence unknown'
}
$remote.state='AuthPending';$remote.transportReady='not_connected'
$pending=Get-RdcOwnerDiagnosticReport (New-RdcOwnerDiagnosticSnapshot $remote 'MANAGED_OWNER_RC1' $now $header) '1.6.0' '' $false $now
Check ($pending.Export.Contains('Authorization: Sign-in required')) 'explicit auth pending distinct'
$remote.state='Ready'
$unproved=Get-RdcOwnerDiagnosticReport (New-RdcOwnerDiagnosticSnapshot $remote 'MANAGED_OWNER_RC1' $now $header) '1.6.0' '' $false $now
Check ($unproved.Export.Contains('Authorization: Unknown')) 'unproved Ready does not establish auth'
foreach($badHeader in @('   - Version: 0.3.4 PRIVATE',('   - Version: 0.3.4'+[Environment]::NewLine+'   - Version: 0.3.5'),'')){
 $bad=New-RdcOwnerDiagnosticSnapshot $remote 'MANAGED_OWNER_RC1' $now $badHeader
 Check (!$bad.RemoteVersion) 'missing malformed or conflicting version unknown'
}
$fake=New-RdcOwnerDiagnosticSnapshot $remote 'FAKE_ONLY_RC1' $now $header
Check (!$fake.RemoteVersion -and !$fake.Pid -and $fake.State -ceq 'Unknown') 'fake session not actual version or PID'
$remote.state='Reconnecting';$remote.ownership='Owned';$remote.status='Remote channel unconfirmed; awaiting new connectivity evidence';$remote.transportReady='not_connected';$remote.toolActivity='hold'
$q=Get-RdcOwnerDiagnosticReport (New-RdcOwnerDiagnosticSnapshot $remote 'MANAGED_OWNER_RC1' $now $header $true) '1.6.0' '' $false $now
Check ($q.Export.Contains('Connection: Connected') -and $q.Export.Contains('Authorization: Confirmed') -and $q.Export.Contains('Activity: Waiting')) 'quiet lease preserves connected presentation and prior account evidence'
$q=Get-RdcOwnerDiagnosticReport (New-RdcOwnerDiagnosticSnapshot $remote 'MANAGED_OWNER_RC1' $now $header $false) '1.6.0' '' $false $now
Check ($q.Export.Contains('Connection: Connected') -and $q.Export.Contains('Authorization: Unknown')) 'quiet transport alone does not grant auth'
$remote.status='Remote status update failed'
$q=Get-RdcOwnerDiagnosticReport (New-RdcOwnerDiagnosticSnapshot $remote 'MANAGED_OWNER_RC1' $now $header $true) '1.6.0' '' $false $now
Check ($q.Export.Contains('Connection: Reconnecting') -and $q.Export.Contains('Authorization: Unknown')) 'real recovery remains distinct from quiet timeout'
$remote.state='Fault'
$q=Get-RdcOwnerDiagnosticReport (New-RdcOwnerDiagnosticSnapshot $remote 'MANAGED_OWNER_RC1' $now $header $true) '1.6.0' '' $false $now
Check ($q.Export.Contains('Connection: Fault') -and $q.Export.Contains('Authorization: Unknown')) 'real fault overrides account and quiet display'
$remote.authState='MANAGED_RENEWED';$remote.ownership='Owned';$remote.status='Remote channel unavailable'
$q=Get-RdcOwnerDiagnosticReport (New-RdcOwnerDiagnosticSnapshot $remote 'MANAGED_OWNER_RC1' $now $header $false) '1.6.0' '' $false $now
Check ($q.Export.Contains('Authorization: Session renewed') -and $q.Export.Contains('Connection: Fault')) 'renewed session is separate from transport failure'
$remote.status='Remote session expired';$remote.processAlive='observed_exited'
$q=Get-RdcOwnerDiagnosticReport (New-RdcOwnerDiagnosticSnapshot $remote 'MANAGED_OWNER_RC1' $now $header $true) '1.6.0' '' $false $now
Check ($q.Export.Contains('Authorization: Session expired') -and $q.Export.Contains('Connection: Fault') -and $q.Export.Contains('Remote status: Not running') -and $q.Display.Contains('PID Remote: Unknown')) 'terminal auth reason remains visible without running process'
$remote.status='Remote authorization timed out';$remote.processAlive='observed_alive'
$script:diagCatalog=$ru
$q=Get-RdcOwnerDiagnosticReport (New-RdcOwnerDiagnosticSnapshot $remote 'MANAGED_OWNER_RC1' $now $header) '1.6.0' '' $false $now
Check ($q.Export.Contains('Авторизация: Время истекло') -and !$q.Export.Contains('987654')) 'localized auth timeout remains privacy safe'
$script:diagCatalog=$en
$os=Get-RdcOwnerWindowsVersion
Check ($os -cmatch '\AWindows (10|11|[0-9]{1,3}\.[0-9]{1,3})( [0-9]{2}H[12])? \([0-9]{4,9}(\.[0-9]{1,9})?\)\z') 'real local Windows metadata available without Host assembly'

Write-Output ('RC1_OWNER_LANGUAGE_PASS='+$pass+' FAIL='+$fail)
if($fail){exit 1}
exit 0
