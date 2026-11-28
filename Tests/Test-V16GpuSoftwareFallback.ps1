# Offline bitmap and fallback presentation contract; no Remote or live GUI.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
$repo=Split-Path -Parent $PSScriptRoot
$source=[IO.File]::ReadAllText((Join-Path $repo 'Source\remote-window.ps1'))
$start=$source.IndexOf('public static class RdcSoftwareDivider {')
$end=$source.IndexOf('public class RdcLogBox : RichTextBox {',$start)
if($start -lt 0 -or $end -le $start){throw 'RENDERER_MISSING'}
Add-Type -TypeDefinition ('using System;using System.Drawing;using System.Drawing.Drawing2D;'+$source.Substring($start,$end-$start)) -ReferencedAssemblies @('System','System.Drawing')
$pass=0
function Check([bool]$ok,[string]$name){if(!$ok){throw ('FAIL '+$name)};$script:pass++;'PASS '+$name}
$bg=[Drawing.Color]::FromArgb(18,20,23)
foreach($color in @([Drawing.Color]::FromArgb(217,199,122),[Drawing.Color]::FromArgb(217,130,130),[Drawing.Color]::FromArgb(46,235,89),[Drawing.Color]::FromArgb(123,95,162))){
 $b=New-Object Drawing.Bitmap(420,7)
 $g=[Drawing.Graphics]::FromImage($b)
 try{
  $g.Clear($bg)
  [RdcSoftwareDivider]::Paint($g,[Drawing.Rectangle]::new(0,0,420,7),$color,$false)
  $top=$b.GetPixel(210,2);$body=$b.GetPixel(210,4);$rim=$b.GetPixel(210,0)
  Check ($body.ToArgb() -eq $color.ToArgb()) 'inner tube exact state color'
  Check ($top.R -ge $body.R -and $top.G -ge $body.G -and $top.B -gt $body.B -and $top.ToArgb() -ne [Drawing.Color]::White.ToArgb()) 'soft white highlight instead of opaque white line'
  Check ($rim.R -lt $body.R -and $rim.G -lt $body.G -and $rim.B -lt $body.B) 'dark contour'
  Check ($b.GetPixel(0,4).ToArgb() -eq $color.ToArgb() -and $b.GetPixel(419,4).ToArgb() -eq $color.ToArgb() -and $b.GetPixel(0,2).ToArgb() -eq $top.ToArgb() -and $b.GetPixel(419,2).ToArgb() -eq $top.ToArgb() -and $b.GetPixel(0,0).ToArgb() -eq $rim.ToArgb() -and $b.GetPixel(419,6).ToArgb() -eq $rim.ToArgb()) 'flush square ends and continuous gloss'
  $g.Clear($bg)
  [RdcSoftwareDivider]::Paint($g,[Drawing.Rectangle]::new(0,0,420,7),$color,$true)
  Check ($b.GetPixel(210,2).ToArgb() -eq $color.ToArgb()) 'high contrast flat fill without gloss'
 }finally{$g.Dispose();$b.Dispose()}
}
$tokens=$null;$errors=$null;$ast=[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tokens,[ref]$errors)
Check ($errors.Count -eq 0) 'GUI parses'
$def=$ast.Find({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Set-RdcSoftwareDividerVisual'},$true)
. ([scriptblock]::Create($def.Extent.Text))
$OwnerGui=$true;$gpuDivider=$null;$headerDivider=New-Object Windows.Forms.Panel;$dividerDragPreview=New-Object Windows.Forms.Panel
$dividerDragPreview.Visible=$false
$script:softwareDividerRecovery=New-Object Windows.Forms.Timer
$script:softwareDividerRecovery.Interval=2760
$script:softwareDividerColor=[Drawing.Color]::Gray
try{
 Set-RdcSoftwareDividerVisual 'warning'
 Check ($script:softwareDividerColor.ToArgb() -eq [Drawing.Color]::FromArgb(217,199,122).ToArgb()) 'warning uses muted yellow'
 Set-RdcSoftwareDividerVisual 'fault'
 Check ($script:softwareDividerColor.ToArgb() -eq [Drawing.Color]::FromArgb(217,130,130).ToArgb()) 'fault uses muted red'
 Set-RdcSoftwareDividerVisual 'idle' $true
 Check ($script:softwareDividerRecovery.Enabled -and $script:softwareDividerColor.ToArgb() -eq [Drawing.Color]::FromArgb(46,235,89).ToArgb()) 'recovery flash is green'
 Set-RdcSoftwareDividerVisual 'working'
 Check ($script:softwareDividerRecovery.Enabled) 'ordinary snapshot does not cancel recovery'
 Set-RdcSoftwareDividerVisual 'fault'
 Check (!$script:softwareDividerRecovery.Enabled -and $script:softwareDividerColor.ToArgb() -eq [Drawing.Color]::FromArgb(217,130,130).ToArgb()) 'fault cancels recovery'
 Set-RdcSoftwareDividerVisual 'working'
 Check ($script:softwareDividerColor.ToArgb() -eq [Drawing.Color]::FromArgb(123,95,162).ToArgb()) 'working purple unchanged'
 Set-RdcSoftwareDividerVisual 'offline'
 Check ($script:softwareDividerColor.ToArgb() -eq [Drawing.Color]::FromArgb(112,115,120).ToArgb()) 'offline gray'
}finally{$script:softwareDividerRecovery.Dispose();$headerDivider.Dispose();$dividerDragPreview.Dispose()}
Check ($source.Contains('$dividerDragPreview.SoftwareDivider=[bool]($OwnerGui -and !$gpuDivider)') -and $source.Contains('RowStyle([Windows.Forms.SizeType]::Absolute,7)') -and $source.Contains('$dividerDragPreview.RailHeight=[int]$headerHost.RowStyles[1].Height')) 'classic 7px row and explicit software preview flag'
Check ($source.Contains('if($OwnerGui -and $gpuDividerAvailable)')) 'Owner-only hardware preflight present'
Check ($source.Contains('[System.Windows.Media.RenderCapability]::Tier -shr 16') -and $source.Contains('if($tier -lt 2)') -and $source.Contains('$gpuDividerAvailable=$false')) 'Tier 0/1 disables layered WPF popup before construction'
Check ($source.Contains('$script:ownerGpuDividerFallbackReason') -and $source.Contains("'WPF_TIER_UNAVAILABLE'")) 'GPU query errors fall back'
Check ($source.Contains('if ($gpuDividerAvailable) {') -and $source.Contains('$headerDivider.Controls.Add($gpuDivider)')) 'Tier 2+ retains GPU path'
Check ($source.Contains('$headerDivider.Cursor = [Windows.Forms.Cursors]::SizeNS') -and $source.Contains('$headerDivider.Add_MouseDown')) 'divider stays draggable'
Check ($source.Contains('$headerDivider.Controls.Remove($gpuDivider);$gpuDivider.Dispose()') -and $source.Contains('$headerDivider.Invalidate()')) 'partial GPU initialization detaches popup'
$begin=$source.IndexOf('$headerDivider.Add_Paint({',[StringComparison]::Ordinal)
$end=$source.IndexOf([char]10+'})',$begin,[StringComparison]::Ordinal)
if($begin -lt 0 -or $end -le $begin){throw 'PAINT_EVENT_MISSING'}
$headerDivider=New-Object Windows.Forms.Panel
$headerDivider.Size=[Drawing.Size]::new(420,7)
$headerDivider.BackColor=$bg
$OwnerGui=$true;$gpuDivider=$null
$script:softwareDividerColor=[Drawing.Color]::FromArgb(217,130,130)
try{
 . ([scriptblock]::Create($source.Substring($begin,$end-$begin+3)))
 $bitmap=New-Object Drawing.Bitmap(420,7)
 try{
  $headerDivider.DrawToBitmap($bitmap,[Drawing.Rectangle]::new(0,0,420,7))
  Check ($bitmap.GetPixel(0,4).ToArgb() -eq $script:softwareDividerColor.ToArgb() -and $bitmap.GetPixel(419,4).ToArgb() -eq $script:softwareDividerColor.ToArgb()) 'actual Paint event draws full width status'
  $white=$false
  for($x=0;$x -lt 420;$x+=7){for($y=0;$y -lt 7;$y++){$c=$bitmap.GetPixel($x,$y);if($c.R -gt 248 -and $c.G -gt 248 -and $c.B -gt 248){$white=$true}}}
  Check (!$white) 'no opaque white stripe'
  $OwnerGui=$false
  $headerDivider.DrawToBitmap($bitmap,[Drawing.Rectangle]::new(0,0,420,7))
  $c=$bitmap.GetPixel(5,3)
  Check ($c.R -lt 85 -and $c.G -lt 85) 'legacy Paint remains dark'
 }finally{$bitmap.Dispose()}
}finally{$headerDivider.Dispose()}
'RDC_SOFTWARE_DIVIDER_PASS='+$pass
