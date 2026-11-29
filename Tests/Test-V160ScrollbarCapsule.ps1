$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$raw=[IO.File]::ReadAllText((Join-Path $root 'Source/remote-window.ps1'))
$anchor=$raw.IndexOf('public class RdcOverlayScrollBar : Control {')
$a=$raw.LastIndexOf("Add-Type -TypeDefinition @'",$anchor)+("Add-Type -TypeDefinition @'").Length
$b=$raw.IndexOf("'@ -ReferencedAssemblies",$anchor)
Add-Type -AssemblyName System.Drawing,System.Windows.Forms
Add-Type -ReferencedAssemblies System.Drawing,System.Windows.Forms -TypeDefinition $raw.Substring($a,$b-$a)
$flags=[Reflection.BindingFlags]'Instance,NonPublic'
$geometry=[RdcOverlayScrollBar].GetMethod('Geometry',$flags)
$round=[RdcOverlayScrollBar].GetMethod('Rounded',$flags)
$pass=0
function Check([bool]$ok,[string]$msg){if(!$ok){throw ('FAIL '+$msg)};$script:pass++;'PASS '+$msg}
$s=New-Object RdcOverlayScrollBar
try{
 $s.Vertical=$true
 $script:position=0
 $s.VerticalMetricsProvider=[Func[int[]]]{return ,([int[]]@(10000,30,$script:position,9970))}
 # Keep the full dimensional matrix; assert each property once with case details.
 $issues=New-Object 'System.Collections.Generic.List[string]'
 $mappingIssues=New-Object 'System.Collections.Generic.List[string]'
 foreach($w in @(13,17,21,25,34)){
  foreach($h in @(8,16,32,44,60,90,300)){
   $s.Size=[Drawing.Size]::new($w,$h)
   $v=[object[]]@([Drawing.Rectangle]::Empty,[Drawing.Rectangle]::Empty,[Drawing.Rectangle]::Empty,[Drawing.Rectangle]::Empty)
   $last=-1
   foreach($pos in @(0,2492,4985,7477,9970)){
    $script:position=$pos
    $geometry.Invoke($s,$v)
    $track=$v[2];$thumb=$v[3]
    if($thumb.Width -le 0 -or $thumb.Width -ne $thumb.Height -or !$track.Contains($thumb) -or !$s.ClientRectangle.Contains($track)){
     $issues.Add($w.ToString()+'x'+$h+' position='+$pos)
    }
    if($thumb.Top -lt $last -or ($pos -eq 0 -and $thumb.Top -ne $track.Top) -or ($pos -eq 9970 -and $thumb.Bottom -ne $track.Bottom)){
     $mappingIssues.Add($w.ToString()+'x'+$h+' position='+$pos)
    }
    $last=$thumb.Top
   }
  }
 }
 Check ($issues.Count -eq 0) ('vertical thumb bounded and circular across 175 cases; failures='+($issues -join ','))
 Check ($mappingIssues.Count -eq 0) ('vertical mapping monotonic and reaches both endpoints; failures='+($mappingIssues -join ','))
 foreach($size in @(8,13,17,21)){
  foreach($r in @([Drawing.Rectangle]::new(0,0,$size,$size),[Drawing.Rectangle]::new(0,0,$size,$size*3),[Drawing.Rectangle]::new(0,0,$size*3,$size))){
   $p=$round.Invoke($s,@($r,[single]($size/2.0)))
   try{
    Check ($p.IsVisible([single]($r.Width/2.0),[single]($r.Height/2.0)) -and !$p.IsVisible([single]0.1,[single]0.1) -and !$p.IsVisible([single]($r.Right-0.1),[single]($r.Bottom-0.1))) ('rounded path center and corners '+$r.Width+'x'+$r.Height)
   }finally{$p.Dispose()}
  }
 }
 $s.Size=[Drawing.Size]::new(17,60);$script:position=0
 $v=[object[]]@([Drawing.Rectangle]::Empty,[Drawing.Rectangle]::Empty,[Drawing.Rectangle]::Empty,[Drawing.Rectangle]::Empty)
 $geometry.Invoke($s,$v);$t=$v[3]
 $bmp=New-Object Drawing.Bitmap 17,60
 try{
  $s.DrawToBitmap($bmp,[Drawing.Rectangle]::new(0,0,17,60))
  $center=$bmp.GetPixel($t.Left+[int][Math]::Floor($t.Width/2),$t.Top+[int][Math]::Floor($t.Height/2))
  $corner=$bmp.GetPixel($t.Left,$t.Top)
  $s.DecorativeFullTrack=$true
  try{
   $s.DrawToBitmap($bmp,[Drawing.Rectangle]::new(0,0,17,60))
   $rail=$bmp.GetPixel($t.Left+[int][Math]::Floor($t.Width/2),$t.Top+[int][Math]::Floor($t.Height/2))
   Check ($center.ToArgb() -ne $rail.ToArgb() -and $corner.ToArgb() -ne $center.ToArgb()) 'actual thumb paint distinguishable from decorative track with rounded corner'
  }finally{$s.DecorativeFullTrack=$false}
 }finally{$bmp.Dispose()}
 $s.VerticalMetricsProvider=$null;$s.Vertical=$false
 foreach($w in @(8,17,32,44,60,300)){
  $s.Size=[Drawing.Size]::new($w,17);$geometry.Invoke($s,$v)
  Check ($v[3].Width -ge $v[3].Height -and $v[2].Contains($v[3])) ('horizontal track bounds '+$w)
 }
 $s.Vertical=$true;$s.DecorativeFullTrack=$true;$s.Size=[Drawing.Size]::new(17,60);$geometry.Invoke($s,$v)
 Check ($v[2] -eq $v[3]) 'decorative full track retained'
}finally{$s.Dispose()}
'RDC_SCROLLBAR_CAPSULE_PASS='+$pass
