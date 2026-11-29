# Current startup header privacy, formatting and semantic rendering contract.
# No real Remote, Host, or GUI is started. Private test data are synthetic.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$src=Join-Path $root 'Source'
$files=@('RdcOwnerWire.cs','RdcOwnerProcess.cs','RdcOwnerTicketStore.cs','RdcOwnerRemoteState.cs','RdcOwnerManagedProcess.cs','RdcOwnerLogParts.cs','RdcOwnerStartup.cs','RdcUiLanguage.cs','RdcOwnerRuntime.cs')|ForEach-Object{Join-Path $src $_}
Add-Type -Path $files -ReferencedAssemblies @('System.Core.dll','System.Web.Extensions.dll','System.Security.dll','System.Windows.Forms.dll','System.Drawing.dll','System.Management.dll','System.dll')
$parser=([RdcOwnerRuntime]).GetMethod('TrySafeStartupLine',[Reflection.BindingFlags]'Static,NonPublic')
$gui=Get-Content (Join-Path $src 'rc1-owner-gui.ps1') -Raw -Encoding UTF8
$new=Get-Content (Join-Path $src 'remote-window.ps1') -Raw -Encoding UTF8
$runtime=Get-Content (Join-Path $src 'RdcOwnerRuntime.cs') -Raw -Encoding UTF8
$pass=0;$fail=0
function Check([bool]$ok,[string]$title){
 if($ok){$script:pass++;Write-Output ('PASS '+$title)}else{$script:fail++;Write-Output ('FAIL '+$title)}
}
function SafeLine([string]$line,[bool]$allowed,[string]$suffix){
 $args=[object[]]@($line,'')
 $ok=[bool]$parser.Invoke($null,$args)
 Check ($ok -eq $allowed -and $(if($allowed){[string]$args[1] -match [regex]::Escape($suffix) -and [string]$args[1] -notmatch 'Private\\|private\.invalid|api-token=|hidden'}else{[string]::IsNullOrEmpty([string]$args[1])})) ('header '+$(if($allowed){'kept '}else{'excluded '})+$suffix)
}
Check ($null -ne $parser) 'static source header allowlist exists'
if($parser){
 SafeLine '██████████╗' $true '████'
 SafeLine '🔌 Remote Connection' $true 'Remote Connection'
 SafeLine '🔧 Starting MCP Device...' $true 'Starting MCP Device'
 SafeLine '  - 🔌 Connected to Remote MCP' $true 'Connected to Remote MCP'
 SafeLine '✅ Device ready:' $true 'Device ready:'
 SafeLine '    - User: tester@example.org' $true 'User: tester@example.org'
 SafeLine '    - Device ID: 12345678-1234-1234-1234-123456789abc' $true 'Device ID:'
 SafeLine '    - Device Name: STARMER (Work)' $true 'Device Name:'
 SafeLine '    Device: STARMER' $true 'Device:'
 SafeLine '    Status: Online' $true 'Status: Online'
 SafeLine '🚀 Next' $true 'Next'
 SafeLine '➡ Return to ChatGPT or Claude and continue your conversation.' $true 'Return to ChatGPT'
 SafeLine '💻 Keep this Terminal running. You can minimize it.' $true 'Keep this Terminal'
 SafeLine '⌨ Press Ctrl+C to disconnect.' $true 'Press Ctrl+C'
 SafeLine '🔧 Commands' $true 'Commands'
 SafeLine '  Help:    npx @wonderwhy-er/desktop-commander@latest remote --help' $true 'remote --help'
 SafeLine '  Log out: npx @wonderwhy-er/desktop-commander@latest remote --logout' $true 'remote --logout'
 SafeLine '🔧 Run these in a new Terminal, or after disconnecting.' $true 'Run these'
 SafeLine ' - Connecting to Local Desktop Commander MCP using: C:\Private\tool.exe --api-token=hidden' $true 'Connecting to Local Desktop Commander MCP using'
 SafeLine '🔌 Connecting to Remote MCP https://private.invalid/token' $true 'Connecting to Remote MCP'
 SafeLine '⚠ Channel error: credential=example' $false 'Channel error'
 SafeLine 'Received tool call 12345678-1234-1234-1234-123456789abc: start_process {"command":"secret"}' $false 'Received tool call'
 SafeLine '   Help: npx evil-package remote --help' $false 'evil-package'
 SafeLine '  - User: leaked-token' $false 'leaked-token'
 SafeLine '  - Device Name: [bad-control]' $false 'bad-control'
 SafeLine 'secret: nobody-should-see-this' $false 'secret'
}
# RC1 must show instructions appropriate to the GUI while retaining the
# authentic Host startup header and the legacy renderer unchanged.
. (Join-Path $src 'rc1-owner-gui.ps1')
$originalNext=[string]::Join("`n",@(
 '🚀 Next',
 '➡ Return to ChatGPT or Claude and continue your conversation.',
 '💻 Keep this Terminal running. You can minimize it.',
 '⌨ Press Ctrl+C to disconnect.',
 '🔧 Commands',
 '  Help: npx @wonderwhy-er/desktop-commander@latest remote --help'
))
$renderedNext=Convert-Rc1OwnerStartupInstructions $originalNext
Check ($renderedNext.Contains('🚀 Next') -and
 $renderedNext.Contains('➡ Return to ChatGPT or Claude and continue your conversation.') -and
 $renderedNext.Contains('💻 You can close this window; RDC Relay continues running in the system tray.')) 'Owner Next replaces terminal-only instructions with tray guidance'
Check (-not $renderedNext.Contains('Keep this Terminal running.') -and
 -not $renderedNext.Contains('Press Ctrl+C to disconnect.') -and
 $renderedNext.Contains('⏹ Click Stop to disconnect Remote.') -and
 $renderedNext.Contains('🔧 Commands') -and
 $renderedNext.Contains('  Help: npx @wonderwhy-er/desktop-commander@latest remote --help')) 'Owner closes Next with Stop action and retains original Commands section'
Check ($renderedNext.Contains("⏹ Click Stop to disconnect Remote.`n🔧 Commands") -and
 ([regex]::Matches($renderedNext,[regex]::Escape('Click Stop to disconnect Remote.'))).Count -eq 1 -and
 $new.Contains("if("+ '$OwnerGui' +"){Color-LogToken "+ '$headerLog' +" '⏹' "+ '$accentStop' +"}")) 'Next final line sits immediately before Commands and uses matching accent icon'
Check ($originalNext.Contains('Keep this Terminal running.') -and
 $originalNext.Contains('Press Ctrl+C to disconnect.') -and
 $runtime.Contains('Press Ctrl\+C to disconnect\.') -and
 $new.Contains('if($OwnerGui -and $headerDisplay)') -and
 $new.Contains('$headerDisplay=Convert-Rc1OwnerStartupInstructions $headerDisplay') -and
 $new.Contains('$script:startupBlock.TrimEnd()')) 'Host provenance stays original; only RC1 rendered copy is transformed'
Check ((Convert-Rc1OwnerStartupInstructions '🚀 Next').Equals('🚀 Next') -and
 (Convert-Rc1OwnerStartupInstructions '💻 Keep this Terminal running. You can minimize it. extra') -ceq
 '💻 Keep this Terminal running. You can minimize it. extra' -and
 (Convert-Rc1OwnerStartupInstructions '⌨ Press Ctrl+C to disconnect. extra') -ceq
 '⌨ Press Ctrl+C to disconnect. extra') 'Unrecognized or incomplete header lines are never rewritten'
Check ((Convert-Rc1OwnerStartupInstructions "⌨ Press Ctrl+C to disconnect.`r`n🔧 Commands") -ceq
 "⏹ Click Stop to disconnect Remote.`n🔧 Commands") 'CRLF original keeps Next closing line instead of deleting it'
# Regression: verification can emit dozens of empty/whitespace progress rows.
# Preserve exactly one separator while retaining all subsequent useful text.
$keepBlank=([RdcOwnerRuntime]).GetMethod('ShouldKeepStartupLine',[Reflection.BindingFlags]'Static,NonPublic')
Check ($null -ne $keepBlank) 'Startup whitespace compaction guard exists'
if($keepBlank){
 $rows=New-Object 'System.Collections.Generic.List[string]'
 foreach($v in @('██████████╗','Remote Connection','','Found persisted session for device 12345678-1234-1234-1234-123456789abc')){
  [void]$rows.Add($v)
 }
 $skipped=0
 for($i=0;$i -lt 120;$i++){
  $v=if(($i%2) -eq 0){''}else{'          '}
  $invokeArgs=New-Object object[] 2
  $invokeArgs[0]=$rows.psobject.BaseObject
  $invokeArgs[1]=$v
  if([bool]$keepBlank.Invoke($null,$invokeArgs)){
   [void]$rows.Add($(if([string]::IsNullOrWhiteSpace($v)){''}else{$v}))
  }else{$skipped++}
 }
 foreach($v in @('Channel subscribed','Device ready:','Next','Commands')){
  $invokeArgs=New-Object object[] 2
  $invokeArgs[0]=$rows.psobject.BaseObject
  $invokeArgs[1]=$v
  if([bool]$keepBlank.Invoke($null,$invokeArgs)){[void]$rows.Add($v)}
 }
 $combined=[string]::Join("`n",$rows.ToArray())
 Check ($skipped -eq 119 -and $rows.Count -eq 9) '120 empty verification progress rows become one visible separator'
 Check ($combined.Contains('Channel subscribed') -and $combined.Contains('Device ready:') -and
  $combined.EndsWith("Next`nCommands")) 'Verification compaction preserves later startup instructions'
 Check ($combined.StartsWith('██████████╗') -and $combined.Contains('Remote Connection')) 'Header artwork and content remain intact'
}
Check ($runtime.Contains('if(!ShouldKeepStartupLine(managedStartupHeader,line))return;') -and
 $runtime.Contains('managedStartupScanned++;')) 'Skipped duplicate empty rows do not consume the capture budget'
Check ($runtime.Contains('AcceptManagedStartupLine(cleanLine)')) 'Host captures complete intro only from owned managed log'
Check ($runtime.Contains('managedStartupComplete=true;return;')) 'Host ends capture at tool call boundary'
Check ($runtime.Contains('"remoteStartupHeader",managedMode?')) 'Only managed Host publishes header via authenticated IPC'
Check ($gui.Contains('$safeOriginalHeader=$candidateHeader.TrimEnd()')) 'GUI consumes original filtered intro'
Check ($gui.Contains('$script:startupBlock=$safeOriginalHeader')) 'GUI puts original header in existing renderer'
Check ($new.Contains('StyleStartupBanner(') -and $new.Contains('Color-HeaderSemantics $headerLog')) 'Original rich-color renderer remains enabled'
Check ($new.Contains('public void ApplyCompactHeaderLineArtSpacing()') -and
 $new.Contains('if($OwnerGui){$headerLog.ApplyCompactHeaderLineArtSpacing()}') -and
 $new.Contains('else{$headerLog.ApplyCompactLineSpacing()}')) 'RC1 uses selective ASCII/Unicode art spacing while legacy retains original full-header spacing'
Check ($new.Contains('StyleStartupBanner(') -and
 $new.Contains('ApplyExactLineSpacing(bannerStart,bannerEnd-bannerStart,1.0f)')) 'Seamless six-row Desktop Commander artwork still uses its dedicated compact spacing'
Check ($new.Contains("if (c >= '\u2500' && c <= '\u259F')") -and
 $new.Contains('ApplyExactLineSpacing(start,eol-start,1.0f);')) 'Only box-drawing paragraphs receive additional RC1 compaction'
Check ($new.Contains("Color-LogToken "+'$headerLog '+"'🔌' "+'$statusGreen') -and
 $new.Contains('Color-HeaderSemantics $headerLog $headerLog.TextLength')) 'Connection green semantic color unchanged; only spacing changed'
# Exercise current production colorizer, not an installed historical client.
Add-Type -AssemblyName System.Drawing,System.Windows.Forms
$from=$new.IndexOf('public class RdcLogBox : RichTextBox {',[StringComparison]::Ordinal)
$to=$new.IndexOf('public class RdcScrollCorner : Control {',[StringComparison]::Ordinal)
if($from -lt 0 -or $to -le $from){throw 'CURRENT_RICHEDIT_BOUNDARY'}
$cs='using System; using System.Drawing; using System.Windows.Forms; using System.Runtime.InteropServices; using System.IO; using System.Text;'+[Environment]::NewLine+$new.Substring($from,$to-$from)
Add-Type -TypeDefinition $cs -ReferencedAssemblies @('System.dll','System.Drawing.dll','System.Windows.Forms.dll')
$t=$null;$e=$null;$ast=[Management.Automation.Language.Parser]::ParseInput($new,[ref]$t,[ref]$e)
Check ($e.Count -eq 0) 'current renderer parses'
foreach($name in @('Color-LogRegex','Color-HeaderSemantics')){
 $def=$ast.Find({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -ceq $name},$true)
 if(!$def){throw ('MISSING_CURRENT_FUNCTION '+$name)}
 . ([scriptblock]::Create($def.Extent.Text))
}
# Distinct synthetic colors are injection values; not the product palette.
$stateOnline=[Drawing.Color]::Green;$stateOffline=[Drawing.Color]::Red
$commandAccent=[Drawing.Color]::Blue;$headerValue=[Drawing.Color]::Purple
$neutral=[Drawing.Color]::Gainsboro
$box=New-Object RdcLogBox
try{
 $box.Size=[Drawing.Size]::new(800,300);[void]$box.Handle
 $sample=@('Status: Online','Status: Offline','Help: sample command','Log out: sample logout','- User: test@example.invalid','- Device ID: 12345678-1234-1234-1234-123456789abc','- Device Name: Fixture','Device: Fixture2','ordinary text')
 $prefix=$sample -join [char]10
 $box.Text=$prefix+[char]10+'Online'
 $original=$box.Text
 $box.SelectAll();$box.SelectionColor=$neutral
 Color-HeaderSemantics $box $prefix.Length
 $cases=@(
  @('Online',$stateOnline),@('Offline',$stateOffline),
  @('sample command',$commandAccent),@('sample logout',$commandAccent),
  @('test@example.invalid',$headerValue),@('12345678-1234-1234-1234-123456789abc',$headerValue),
  @('Fixture',$headerValue),@('Fixture2',$headerValue),@('ordinary text',$neutral)
 )
 foreach($case in $cases){
  $text=[string]$case[0];$idx=$original.IndexOf($text,[StringComparison]::Ordinal)
  if($idx -lt 0){throw 'COLOR_FIXTURE_MISSING'}
  $box.Select($idx,$text.Length)
  Check ($box.SelectionColor.ToArgb() -eq ([Drawing.Color]$case[1]).ToArgb()) ('semantic selection '+$text)
 }
 $box.Select($original.LastIndexOf('Online',[StringComparison]::Ordinal),6)
 Check ($box.SelectionColor.ToArgb() -eq $neutral.ToArgb() -and $box.Text -ceq $original) 'colorization preserves text and cannot extend beyond header limit'
}finally{$box.Dispose()}
Write-Output ('FULL_ORIGINAL_HEADER_PASS='+$pass+' FAIL='+$fail)
if($fail){exit 1}
exit 0
