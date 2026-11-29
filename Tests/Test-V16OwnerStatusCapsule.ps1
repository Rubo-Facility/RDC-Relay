# Current status indicator paint and hidden header layout contract.
# No historical Git dependency, visible window, Host, Remote or network.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
$root=Split-Path -Parent $PSScriptRoot
$src=[IO.File]::ReadAllText((Join-Path $root 'Source\remote-window.ps1'),[Text.Encoding]::UTF8)
$pass=0;$fail=0
function Check([bool]$ok,[string]$name) {
 if($ok){$script:pass++;Write-Output ('PASS '+$name)}
 else{$script:fail++;Write-Output ('FAIL '+$name)}
}
$tokens=$null;$errors=$null
[void][Management.Automation.Language.Parser]::ParseInput($src,[ref]$tokens,[ref]$errors)
Check ($errors.Count -eq 0) 'product GUI still parses under WinPS 5.1'
$start='public class RdcStatusIndicator : Control {'
$endPattern='(?m)^public (?:sealed )?class '
function Extract([string]$inputText){
 $a=$inputText.IndexOf($start,[StringComparison]::Ordinal)
 $b=if($a -ge 0){$m=[regex]::Match($inputText.Substring($a+$start.Length),$endPattern);if($m.Success){$a+$start.Length+$m.Index}else{-1}}else{-1}
 if($a -lt 0 -or $b -le $a){throw 'INDICATOR_SOURCE_EXTRACTION_MISSING'}
 return $inputText.Substring($a,$b-$a)
}
$imports="using System; using System.Drawing; using System.Drawing.Drawing2D; using System.Windows.Forms;"+[Environment]::NewLine
Add-Type -TypeDefinition ($imports+(Extract $src)) -ReferencedAssemblies @('System','System.Drawing','System.Windows.Forms')
# Render actual production control with supplied status colors; no RGB constants
# for state colors and no comparison with a previous implementation.
function InkBounds([Drawing.Bitmap]$bitmap,[Drawing.Color]$background){
 $left=$bitmap.Width;$top=$bitmap.Height;$right=-1;$bottom=-1
 for($y=0;$y -lt $bitmap.Height;$y++){for($x=0;$x -lt $bitmap.Width;$x++){
  if($bitmap.GetPixel($x,$y).ToArgb() -eq $background.ToArgb()){continue}
  $left=[Math]::Min($left,$x);$top=[Math]::Min($top,$y)
  $right=[Math]::Max($right,$x);$bottom=[Math]::Max($bottom,$y)
 }}
 if($right -lt 0){return [Drawing.Rectangle]::Empty}
 return [Drawing.Rectangle]::FromLTRB($left,$top,$right+1,$bottom+1)
}
Check ($src.Contains('$statusDot.OwnerCapsule = [bool]$OwnerGui') -and
 $src.Contains('$statusDot.IndicatorColor = $color') -and
 $src.Contains('$top.SetRowSpan($statusDot,2)')) 'current header binds mode, state color and both text rows'
foreach($owner in @($true,$false)){
 $reference=@{}
 foreach($size in @([Drawing.Size]::new(32,54),[Drawing.Size]::new(40,70),[Drawing.Size]::new(24,48))){
  $dot=New-Object RdcStatusIndicator
  $dot.Size=$size;$dot.OwnerCapsule=$owner
  $dot.BackColor=[Drawing.Color]::FromArgb(29,32,36)
  $image=[Drawing.Bitmap]::new($size.Width,$size.Height)
  try{
   $centers=New-Object 'System.Collections.Generic.HashSet[int]'
   foreach($color in @([Drawing.Color]::PaleGreen,[Drawing.Color]::Khaki,[Drawing.Color]::LightCoral,[Drawing.Color]::Gray)){
    $dot.IndicatorColor=$color
    $dot.DrawToBitmap($image,$dot.ClientRectangle)
    $ink=InkBounds $image $dot.BackColor
    $cx=[int][Math]::Floor($ink.Left+$ink.Width/2)
    $cy=[int][Math]::Floor($ink.Top+$ink.Height/2)
    # At the compact 48px fixture antialiasing may reach the bottom edge.
    # Compare ink extent to the normal-size rendering in this same run:
    # touching an edge is acceptable only when no extent was lost.
    if(!$reference.ContainsKey($color.Name)){$reference[$color.Name]=$ink.Size}
    $bottomOk=$ink.Bottom -lt $size.Height -or ($ink.Bottom -eq $size.Height -and $ink.Size -eq $reference[$color.Name])
    Check (!$ink.IsEmpty -and $ink.Left -gt 0 -and $ink.Top -gt 0 -and $ink.Right -lt $size.Width -and $bottomOk -and
      [Math]::Abs($ink.Left-($size.Width-$ink.Right)) -le 2 -and
      $(if($owner){$ink.Height -gt 2*$ink.Width}else{[Math]::Abs($ink.Height-$ink.Width) -le 1})) ('bounded centered status shape owner='+$owner+' size='+$size+' state='+$color.Name+' ink='+$ink)
    $center=$image.GetPixel($cx,$cy)
    Check ($center.ToArgb() -eq $color.ToArgb() -and $image.GetPixel($ink.Left,$ink.Top).ToArgb() -ne $center.ToArgb()) ('state color visible and rounded end owner='+$owner+' state='+$color.Name)
    [void]$centers.Add($center.ToArgb())
   }
   Check ($centers.Count -eq 4) ('all status samples visually distinct owner='+$owner+' size='+$size)
  }finally{$image.Dispose();$dot.Dispose()}
 }
}
foreach($color in @([Drawing.Color]::PaleGreen,[Drawing.Color]::Khaki,[Drawing.Color]::LightCoral)) {
 foreach($owner in @($false,$true)) {
  $form=New-Object Windows.Forms.Form
  $form.Font=New-Object Drawing.Font('Segoe UI',10)
  $form.Size=[Drawing.Size]::new(1074,500)
  $form.StartPosition='Manual'
  $form.Location=[Drawing.Point]::new(-12000,-12000)
  $form.BackColor=[Drawing.Color]::FromArgb(29,32,36)
  $form.ForeColor=[Drawing.Color]::Gainsboro
  $top=New-Object Windows.Forms.TableLayoutPanel
  $top.Dock='Top';$top.Height=78
  $top.Padding=if($owner){[Windows.Forms.Padding]::new(2,9,13,9)}else{[Windows.Forms.Padding]::new(16,9,16,9)}
  $top.ColumnCount=3;$top.RowCount=2
  [void]$top.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new([Windows.Forms.SizeType]::Absolute,38))
  [void]$top.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new([Windows.Forms.SizeType]::Percent,100))
  [void]$top.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new([Windows.Forms.SizeType]::Absolute,$(if($owner){307}else{304})))
  [void]$top.RowStyles.Add([Windows.Forms.RowStyle]::new([Windows.Forms.SizeType]::Absolute,32))
  [void]$top.RowStyles.Add([Windows.Forms.RowStyle]::new([Windows.Forms.SizeType]::Percent,100))
  $dot=New-Object RdcStatusIndicator
  $dot.Dock='Fill';$dot.OwnerCapsule=$owner;$dot.IndicatorColor=$color
  $title=New-Object Windows.Forms.Label
  $title.Text='RDC Relay  —  Подключён'
  $title.AutoSize=$true;$title.TextAlign='MiddleLeft'
  $title.Margin=[Windows.Forms.Padding]::new(0,3,8,0)
  $title.Font=New-Object Drawing.Font('Segoe UI',13,[Drawing.FontStyle]::Bold)
  $titleHost=New-Object Windows.Forms.FlowLayoutPanel
  $titleHost.Dock='Fill';$titleHost.WrapContents=$false;$titleHost.Margin=[Windows.Forms.Padding]::new(0)
  $titleHost.Padding=[Windows.Forms.Padding]::new(0)
  [void]$titleHost.Controls.Add($title)
  $detail=New-Object Windows.Forms.Label
  $detail.Dock='Fill';$detail.TextAlign='MiddleLeft'
  $detail.ForeColor=[Drawing.Color]::Silver
  $detail.Text='Сессия под управлением Host; доступна работа с инструментами.'
  [void]$top.Controls.Add($dot,0,0);$top.SetRowSpan($dot,2)
  [void]$top.Controls.Add($titleHost,1,0);[void]$top.Controls.Add($detail,1,1)
  $actionCell=New-Object Windows.Forms.Panel
  $actionCell.Dock='Fill';$actionCell.Margin=[Windows.Forms.Padding]::new(0)
  [void]$top.Controls.Add($actionCell,2,0);$top.SetRowSpan($actionCell,2)
  [void]$form.Controls.Add($top)
  try{
   # Create handles and lay out without showing or activating the form.
   [void]$form.Handle;[void]$top.Handle;[void]$dot.Handle
   $form.PerformLayout();$top.PerformLayout();$titleHost.PerformLayout()
   Check ($top.ClientRectangle.Contains($dot.Bounds) -and $top.ClientRectangle.Contains($titleHost.Bounds) -and
     $top.ClientRectangle.Contains($detail.Bounds) -and $top.ClientRectangle.Contains($actionCell.Bounds) -and
     !$dot.Bounds.IntersectsWith($titleHost.Bounds) -and !$dot.Bounds.IntersectsWith($detail.Bounds) -and
     !$actionCell.Bounds.IntersectsWith($titleHost.Bounds) -and !$actionCell.Bounds.IntersectsWith($detail.Bounds) -and
     $titleHost.Bottom -le $detail.Top) ('header cells are bounded and nonoverlapping owner='+$owner)
   $titleSize=$title.GetPreferredSize([Drawing.Size]::Empty)
   $detailSize=[Windows.Forms.TextRenderer]::MeasureText($detail.Text,$detail.Font)
   Check ($titleSize.Width -le $titleHost.ClientSize.Width -and $titleSize.Height -le $titleHost.ClientSize.Height -and
     $detailSize.Width -le $detail.ClientSize.Width -and $detailSize.Height -le $detail.ClientSize.Height) ('both text lines fit their measured cells owner='+$owner)
   $image=[Drawing.Bitmap]::new($dot.Width,$dot.Height)
   try{
    $dot.BackColor=$form.BackColor
    $dot.DrawToBitmap($image,$dot.ClientRectangle)
    $ink=InkBounds $image $dot.BackColor
    Check (!$ink.IsEmpty -and ($dot.Left+$ink.Right) -lt $titleHost.Left -and
      ($dot.Top+$ink.Top) -ge 0 -and ($dot.Top+$ink.Bottom) -le $top.ClientSize.Height) ('painted indicator stays outside text and action cells owner='+$owner)
   }finally{$image.Dispose()}
  }finally{$title.Font.Dispose();$form.Font.Dispose();$form.Dispose()}
 }
}
Write-Output ('RC1_STATUS_CAPSULE_PASS='+$pass+' FAIL='+$fail)
if($fail){exit 1}
exit 0
