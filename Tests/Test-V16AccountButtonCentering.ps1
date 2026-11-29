# G120: Account chevron + label centered together, exactly like Stop glyph.
# Compiles the production button and paints isolated WinForms bitmaps.
# Never starts Owner GUI, Host, Remote or installed application.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
$src=Join-Path (Split-Path -Parent $PSScriptRoot) 'Source\remote-window.ps1'
$raw=[IO.File]::ReadAllText($src,[Text.Encoding]::UTF8)
$tok=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile($src,[ref]$tok,[ref]$errors)
$pass=0;$fail=0
function Check([bool]$ok,[string]$label) {
 if($ok){$script:pass++;Write-Output ('PASS '+$label)}
 else{$script:fail++;Write-Output ('FAIL '+$label)}
}
Check ($errors.Count -eq 0) 'production GUI script parses'
$node=$ast.Find({param($n)
 $n -is [Management.Automation.Language.StringConstantExpressionAst] -and
 $n.Value.Contains('public class RdcRoundedButton') -and
 $n.Value.Contains('public class RdcCircleButton')
},$true)
if(-not $node){throw 'G120_PRODUCTION_ROUNDED_BUTTON_CODE_NOT_FOUND'}
Add-Type -TypeDefinition $node.Value -ReferencedAssemblies System.Windows.Forms,System.Drawing
Check ($raw.Contains('$accountButton.Text = ''Аккаунт''') -and
 $raw.Contains('$accountButton.ShowMenuChevron = $true') -and
 $raw.Contains('$accountButton.AccessibleName = ''Аккаунт, открыть меню''') -and
 -not $raw.Contains('$accountButton.Text = ''Аккаунт ▾''')) 'Account text and native left dropdown glyph configured separately'
Check ($raw.Contains('$accountMenu.Show($accountButton,(New-Object Drawing.Point(0,$accountButton.Height)))')) 'Account menu opening behavior unchanged'
Check ($raw.Contains('$finish.Glyph = [RdcButtonGlyph]::Stop') -and
 $raw.Contains('$finish.Text = ''Остановить''')) 'Stop content and glyph preserved'
$flags=[Reflection.BindingFlags]'Instance,NonPublic'
$paint=[RdcRoundedButton].GetMethod('OnPaint',$flags)
if(!$paint){throw 'PRODUCTION_PAINT_MISSING'}
function Make-Button([string]$text,[bool]$chevron,[int]$width,[int]$height){
 $b=New-Object RdcRoundedButton
 $b.Text=$text
 $b.ShowMenuChevron=$chevron
 $b.Tone=[RdcButtonTone]::Neutral
 $b.Size=[Drawing.Size]::new($width,$height)
 $b.BackColor=[Drawing.Color]::FromArgb(29,32,36)
 return $b
}
function Paint-Button($button) {
 $bmp=New-Object Drawing.Bitmap($button.Width,$button.Height)
 $graphics=[Drawing.Graphics]::FromImage($bmp)
 try {
  $graphics.Clear([Drawing.Color]::Magenta)
  $paintArgs=New-Object Windows.Forms.PaintEventArgs($graphics,$button.ClientRectangle)
  [void]$paint.Invoke($button,[object[]]@($paintArgs.PSObject.BaseObject))
 }finally{if($paintArgs){$paintArgs.Dispose()};$graphics.Dispose()}
 return ,$bmp
}
# Use the visible ink of the actual paint path, not fixed glyph dimensions
# or equality with another button's pixels. White is injected test foreground.
function ContentRuns([Drawing.Bitmap]$image){
 $runs=New-Object 'System.Collections.Generic.List[object]'
 $start=-1;$minY=$image.Height;$maxY=-1
 for($x=0;$x -le $image.Width;$x++){
  $has=$false;$top=$image.Height;$bottom=-1
  if($x -lt $image.Width){
   for($y=0;$y -lt $image.Height;$y++){
    $c=$image.GetPixel($x,$y)
    if($c.R -gt 175 -and $c.G -gt 175 -and $c.B -gt 175){$has=$true;$top=[Math]::Min($top,$y);$bottom=[Math]::Max($bottom,$y)}
   }
  }
  if($has){if($start -lt 0){$start=$x};$minY=[Math]::Min($minY,$top);$maxY=[Math]::Max($maxY,$bottom)}
  elseif($start -ge 0){$runs.Add([Drawing.Rectangle]::FromLTRB($start,$minY,$x,$maxY+1));$start=-1;$minY=$image.Height;$maxY=-1}
 }
 return $runs.ToArray()
}
foreach($dim in @(@(120,36),@(144,43),@(160,48))){
 $width=$dim[0];$height=$dim[1]
 foreach($caption in @('Аккаунт','Account')){
  $plain=Make-Button $caption $false $width $height
  $plain.ForeColor=[Drawing.Color]::White
  $plainImage=Paint-Button $plain
  try{
   $plainRuns=@(ContentRuns $plainImage)
   if(!$plainRuns.Count){throw 'REFERENCE_TEXT_MISSING'}
   $plainWidth=$plainRuns[-1].Right-$plainRuns[0].Left
   foreach($kind in @('menu','stop','play')){
    $btn=Make-Button $caption ($kind -eq 'menu') $width $height
    $btn.ForeColor=[Drawing.Color]::White
    if($kind -eq 'stop'){$btn.Glyph=[RdcButtonGlyph]::Stop}
    if($kind -eq 'play'){$btn.Glyph=[RdcButtonGlyph]::Play}
    $image=Paint-Button $btn
    try{
     $runs=@(ContentRuns $image)
     $label=$kind+' '+$caption+' '+$width+'x'+$height
     Check ($runs.Count -ge 2 -and $runs[0].Left -gt 1 -and $runs[-1].Right -lt $width-1 -and @($runs|Where-Object{$_.Top -le 1 -or $_.Bottom -ge $height-1}).Count -eq 0) ('content fits '+$label)
     if($runs.Count -lt 2){continue}
     $textWidth=$runs[-1].Right-$runs[1].Left
     Check ([Math]::Abs($textWidth-$plainWidth) -le 2 -and $runs[0].Right -lt $runs[1].Left) ('left glyph and full label visible '+$label)
     Check ([Math]::Abs((($runs[0].Left+$runs[-1].Right)/2.0)-($width/2.0)) -le 5) ('painted group centered '+$label)
    }finally{$image.Dispose();$btn.Dispose()}
   }
  }finally{$plainImage.Dispose();$plain.Dispose()}
 }
}
$button=Make-Button 'Аккаунт' $true 120 36
try{
 $button.Tag=0
 $listener=[EventHandler]{param($sender,$arguments)$sender.Tag=[int]$sender.Tag+1}
 $button.add_Click($listener)
 try{
  $down=$button.GetType().GetMethod('OnKeyDown',$flags)
  $up=$button.GetType().GetMethod('OnKeyUp',$flags)
  foreach($key in @([Windows.Forms.Keys]::Space,[Windows.Forms.Keys]::Enter)){
   [void]$down.Invoke($button,[object[]]@([Windows.Forms.KeyEventArgs]::new($key)))
   [void]$up.Invoke($button,[object[]]@([Windows.Forms.KeyEventArgs]::new($key)))
  }
  Check ($button.Tag -eq 2) 'Account menu button retains Space/Enter keyboard activation'
  $button.Enabled=$false
  foreach($key in @([Windows.Forms.Keys]::Space,[Windows.Forms.Keys]::Enter)){
   [void]$down.Invoke($button,[object[]]@([Windows.Forms.KeyEventArgs]::new($key)))
   [void]$up.Invoke($button,[object[]]@([Windows.Forms.KeyEventArgs]::new($key)))
  }
  Check ($button.Tag -eq 2) 'disabled button rejects keyboard activation'
 }finally{$button.remove_Click($listener)}
}finally{$button.Dispose()}
Write-Output ('RC1_ACCOUNT_BUTTON_GROUP_CENTER_PASS='+$pass+' FAIL='+$fail)
if($fail){exit 1}
exit 0