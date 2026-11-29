# Isolated adaptive Owner event journal regression (no Host/Remote/GUI launch).
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing,System.Windows.Forms
$root=Split-Path -Parent $PSScriptRoot
$path=Join-Path $root 'Source\remote-window.ps1'
$code=[IO.File]::ReadAllText($path,[Text.Encoding]::UTF8)
$pass=0;$fail=0
function Check([bool]$ok,[string]$name){
 if($ok){$script:pass++;Write-Output ('PASS '+$name)}
 else{$script:fail++;Write-Output ('FAIL '+$name)}
}
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseInput($code,[ref]$tokens,[ref]$errors)
Check ($errors.Count -eq 0) 'original Owner/legacy GUI parses'
foreach($name in @('Get-Rc1ActivityRowReserve','Get-Rc1JournalVisibleRowCapacity','Refresh-Rc1JournalOnResize','Add-CompletedEvent')){
 $def=$ast.Find({param($node)
  $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -ceq $name
 },$true)
 if(-not $def){throw ('MISSING_PRODUCTION_FUNCTION: '+$name)}
 . ([scriptblock]::Create($def.Extent.Text))
}
function Limit-UiEvent([string]$text){return $text}
$OwnerGui=$true
$script:ownerTextFontFamily='Consolas'
$script:ownerEmojiFontFamily='Segoe UI Emoji'
$script:ownerEmojiEnabled=$true
$script:ownerCompactJournal=$true
$script:eventBlocks=New-Object System.Collections.ArrayList
$script:ownerLastJournalCapacity=-1
$reserve=Get-Rc1ActivityRowReserve 125
$linePitch=[int]$script:ownerJournalLinePitch
$minOwner=125+$reserve
$log=[pscustomobject]@{IsDisposed=$false;ClientSize=(New-Object Drawing.Size(800,(8*$linePitch)))}
Check ($linePitch -ge 8 -and $linePitch -le 50 -and $minOwner -eq [Math]::Max(125,8*$linePitch+17)) 'minimum reserves measured font pitch, six events and two blank rows'
Check ((Get-Rc1JournalVisibleRowCapacity) -eq 6) 'eight measured row slots fit six events and two blank rows'
$log.ClientSize=New-Object Drawing.Size(800,(8*$linePitch+3*$linePitch))
Check ((Get-Rc1JournalVisibleRowCapacity) -eq 9) 'three row-pitches of growth show three more entries'
$log.ClientSize=New-Object Drawing.Size(800,(8*$linePitch+6*$linePitch))
Check ((Get-Rc1JournalVisibleRowCapacity) -eq 12) 'six row-pitches of growth show six more entries'
$log.ClientSize=New-Object Drawing.Size(800,5)
Check ((Get-Rc1JournalVisibleRowCapacity) -eq 1) 'transient tiny viewport has a bounded one-row fallback'
$log.ClientSize=New-Object Drawing.Size(800,(100*$linePitch))
Check ((Get-Rc1JournalVisibleRowCapacity) -eq 64) 'giant viewport is capped at retained 64 events'
foreach($n in 1..80){Add-CompletedEvent ('safe-entry-'+$n)}
Check ($script:eventBlocks.Count -eq 64 -and
 $script:eventBlocks[0] -ceq 'safe-entry-17' -and
 $script:eventBlocks[63] -ceq 'safe-entry-80') 'Owner retains 64 bounded sanitized events rather than discarding down to six'
$log.ClientSize=New-Object Drawing.Size(800,(8*$linePitch))
$firstSix=@($script:eventBlocks | Select-Object -Last (Get-Rc1JournalVisibleRowCapacity))
$log.ClientSize=New-Object Drawing.Size(800,(8*$linePitch+4*$linePitch))
$expanded=@($script:eventBlocks | Select-Object -Last (Get-Rc1JournalVisibleRowCapacity))
Check ($firstSix.Count -eq 6 -and $expanded.Count -eq 10 -and
 $expanded[0] -ceq 'safe-entry-71' -and $firstSix[0] -ceq 'safe-entry-75') 'expansion reveals older retained entries in chronological order'
$log.ClientSize=New-Object Drawing.Size(800,(8*$linePitch))
Check ($script:eventBlocks.Count -eq 64 -and
 (Get-Rc1JournalVisibleRowCapacity) -eq 6) 'shrinking does not destroy retained history'
$script:renderTriggered=0
function Render-CompactLog {$script:renderTriggered++}
$script:ownerLastJournalCapacity=6
$script:uiInteracting=$false
$script:logRedrawFrozen=$false
$log.ClientSize=New-Object Drawing.Size(800,(8*$linePitch+2*$linePitch))
Refresh-Rc1JournalOnResize
Check ($script:renderTriggered -eq 1) 'resize with changed row capacity triggers reconstruction'
$script:ownerLastJournalCapacity=8
Refresh-Rc1JournalOnResize
Check ($script:renderTriggered -eq 1) 'same capacity does not repeatedly rebuild RichEdit'
$log.ClientSize=New-Object Drawing.Size(800,(8*$linePitch+3*$linePitch))
$script:uiInteracting=$true
Refresh-Rc1JournalOnResize
Check ($script:renderTriggered -eq 1) 'active drag postpones RichEdit rewrite until release'
$script:uiInteracting=$false
$script:logRedrawFrozen=$true
Refresh-Rc1JournalOnResize
Check ($script:renderTriggered -eq 1) 'redraw freeze also postpones rewrite'
$script:logRedrawFrozen=$false
Refresh-Rc1JournalOnResize
Check ($script:renderTriggered -eq 2) 'drag release updates capacity and journal'
Check ($code.Contains('if($script:ownerCompactJournal){Refresh-Rc1JournalOnResize}') -and
 $code.Contains('$visibleLimit=Get-Rc1JournalVisibleRowCapacity') -and
 $code.Contains('$visible = $visible[($visible.Count-$visibleLimit)..($visible.Count-1)]')) 'production footer resize hooks and render use dynamic row limit'
$OwnerGui=$false
$log.ClientSize=New-Object Drawing.Size(800,600)
$script:eventBlocks.Clear()
foreach($n in 1..20){Add-CompletedEvent ('legacy-'+$n)}
Check ((Get-Rc1JournalVisibleRowCapacity) -eq 6 -and
 $script:eventBlocks.Count -eq 6 -and $script:eventBlocks[0] -ceq 'legacy-15') 'legacy stable behavior remains exactly six rows/history'

# Native hidden RichEdit verification; reuse measured pitch and capacity function.
$src=$code
$from=$src.IndexOf('public class RdcLogBox : RichTextBox {',[StringComparison]::Ordinal)
$end=$src.IndexOf('public class RdcScrollCorner : Control {',[StringComparison]::Ordinal)
if($from -lt 0 -or $end -lt $from){throw 'MISSING_PRODUCTION_RICHEDIT_CLASS'}
$richCode='using System; using System.Drawing; using System.Windows.Forms; using System.Runtime.InteropServices; using System.IO; using System.Text;' + [Environment]::NewLine+$src.Substring($from,$end-$from)
Add-Type -TypeDefinition $richCode -ReferencedAssemblies @('System.dll','System.Drawing.dll','System.Windows.Forms.dll')

$def=$ast.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -ceq 'Apply-OwnerEmojiFont'},$true)
if(-not $def){throw 'MISSING_EMOJI_FUNCTION'}
. ([scriptblock]::Create($def.Extent.Text))
$OwnerGui=$true
$script:ownerCompactJournal=$true
$script:ownerEmojiEnabled=$true
$script:ownerEmojiFontFamily='Segoe UI Emoji'
$script:ownerJournalLinePitch=$linePitch
$emoji=[char]::ConvertFromUtf32(0x1F527)
$font=New-Object Drawing.Font('Consolas',10)
try{
 foreach($variant in @('plain','allEmoji','alternating')){
  $box=New-Object RdcLogBox
  try{
   $box.Font=$font;$box.WordWrap=$false
   $box.ScrollBars=[Windows.Forms.RichTextBoxScrollBars]::None
   $box.BorderStyle=[Windows.Forms.BorderStyle]::None
   $box.Size=New-Object Drawing.Size(900,700)
   $rows=New-Object System.Collections.Generic.List[string]
   for($i=0;$i -lt 40;$i++){
    $symbol=if($variant -eq 'allEmoji' -or ($variant -eq 'alternating' -and $i%2 -eq 0)){$emoji}else{''}
    [void]$rows.Add(('0000{0:D2} ' -f $i)+([char]0x2502)+' '+$symbol+' Example line')
   }
   # Check the real fixed paragraph line spacing after applying inline emoji.
   $box.Text=[string]::Join([char]10,$rows)
   [void]$box.Handle
   $box.ApplyCompactLineSpacing()
   Apply-OwnerEmojiFont $box
   $box.SetViewPosition(0,0)
   $positions=New-Object System.Collections.Generic.List[int]
   $offset=0
   foreach($line in $rows){
    [void]$positions.Add($box.GetPositionFromCharIndex($offset).Y)
    $offset+=$line.Length+1
   }
   $deltas=New-Object System.Collections.Generic.List[int]
   for($i=1;$i -lt $positions.Count;$i++){[void]$deltas.Add($positions[$i]-$positions[$i-1])}
   $min=($deltas|Measure-Object -Minimum).Minimum
   $max=($deltas|Measure-Object -Maximum).Maximum
   Check ($min -eq $linePitch -and $max -eq $linePitch -and $deltas.Count -eq ($rows.Count-1)) ($variant+' RichEdit row advance agrees with measured body pitch')
   # RichEdit geometry is authoritative; a 17px-per-row estimate leaves
   # growing unused space. The actual display reserves exactly a top line,
   # then as many full event rows as fit, and a bottom line+subrow remainder.
   $heights=@(120,121,129,134,135,136,149,150,164,165,180,225,300,360)+@(8*$linePitch-1;8*$linePitch;8*$linePitch+1;12*$linePitch-1;12*$linePitch;12*$linePitch+1)
   $heights=@($heights|Where-Object{$_ -ge 3*$linePitch -and $_ -lt $rows.Count*$linePitch}|Sort-Object -Unique)
   $allGood=$true
   $minBottom=999;$maxBottom=-1
   foreach($h in $heights){
    $box.Height=$h
    $log=$box
    $capacity=Get-Rc1JournalVisibleRowCapacity
    $expected=[Math]::Max(1,[Math]::Min(64,[Math]::Floor($box.ClientSize.Height/$linePitch)-2))
    if($capacity -ne $expected -or $capacity -gt $rows.Count){$allGood=$false;continue}
    $visible=@($rows|Select-Object -Last $capacity)
    $box.Text=[char]10+[string]::Join([char]10,$visible)
    $box.ApplyCompactLineSpacing()
    Apply-OwnerEmojiFont $box
    $box.SetViewPosition(0,0)
    $lastIndex=$box.Text.LastIndexOf($visible[-1],[StringComparison]::Ordinal)
    $lastY=$box.GetPositionFromCharIndex($lastIndex).Y
    $bottom=$box.ClientSize.Height-($lastY+$linePitch)
    $minBottom=[Math]::Min($minBottom,$bottom)
    $maxBottom=[Math]::Max($maxBottom,$bottom)
    if($bottom -lt ($linePitch-1) -or $bottom -gt (2*$linePitch+1)){$allGood=$false}
   }
   Check $allGood ($variant+' pane resize and pitch boundaries maintain about one blank bottom row; min='+$minBottom+' max='+$maxBottom)
  }finally{$box.Dispose()}
 }
}finally{$font.Dispose()}

Write-Output ('RC1_ADAPTIVE_JOURNAL_PASS='+$pass+' FAIL='+$fail)
if($fail){exit 1}
