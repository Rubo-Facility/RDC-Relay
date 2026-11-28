# Hidden-control geometry and rendering contract for the current update strip.
# No module initialization, live form, network, updater, Host or Remote.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing,System.Windows.Forms
$root=Split-Path -Parent $PSScriptRoot
$source=[IO.File]::ReadAllText((Join-Path $root 'Source\update-notice.ps1'))
$startMarker="Add-Type -TypeDefinition @'"
$start=$source.IndexOf($startMarker,[StringComparison]::Ordinal)
if($start -lt 0){throw 'RENDERER_SOURCE_MISSING'}
$start+=$startMarker.Length
$end=$source.IndexOf("'@ -ReferencedAssemblies",$start,[StringComparison]::Ordinal)
if($end -le $start){throw 'RENDERER_SOURCE_BOUNDARY'}
Add-Type -TypeDefinition $source.Substring($start,$end-$start) -ReferencedAssemblies @('System.dll','System.Core.dll','System.Drawing.dll','System.Windows.Forms.dll')
$pass=0
function Check([bool]$yes,[string]$label){if(!$yes){throw ('FAIL '+$label)};$script:pass++;'PASS '+$label}
function InkBounds([Drawing.Bitmap]$image,[int]$right,[Drawing.Color]$bg){
 $left=$right;$top=$image.Height;$lastX=-1;$lastY=-1
 for($y=0;$y -lt $image.Height;$y++){
  for($x=0;$x -lt $right;$x++){
   if($image.GetPixel($x,$y).ToArgb() -eq $bg.ToArgb()){continue}
   $left=[Math]::Min($left,$x);$top=[Math]::Min($top,$y)
   $lastX=[Math]::Max($lastX,$x);$lastY=[Math]::Max($lastY,$y)
  }
 }
 if($lastX -lt 0){return [Drawing.Rectangle]::Empty}
 return [Drawing.Rectangle]::new($left,$top,$lastX-$left+1,$lastY-$top+1)
}
$type=[RdcUpdateNoticeStrip]
$flags=[Reflection.BindingFlags]'Instance,NonPublic'
$paint=$type.GetMethod('OnPaint',$flags)
$buttonField=$type.GetField('buttonBounds',$flags)
if(!$paint -or !$buttonField){throw 'RENDERER_TEST_SEAM_MISSING'}
$font=[Drawing.Font]::new('Segoe UI',10)
$control=New-Object RdcUpdateNoticeStrip
$control.CompactOwner=$true
$control.Font=$font
$control.VisualPreviewOnly=$false
$height=25
$tf=[Windows.Forms.TextFormatFlags]::NoPadding -bor [Windows.Forms.TextFormatFlags]::SingleLine -bor [Windows.Forms.TextFormatFlags]::VerticalCenter
try {
 foreach($pair in @(
  @{Installed='1.6.0';Offered='1.6.1'},
  @{Installed='123.456.789';Offered='124.456.789'},
  @{Installed='1.6.0 RC123456789012345';Offered='1.6.1 RC123456789012345'}
 )){
  $version='v'+$pair.Installed
  $measure=[Windows.Forms.TextRenderer]::MeasureText($version,$font,[Drawing.Size]::new(10000,$height),$tf)
  $reference=[Drawing.Bitmap]::new($measure.Width+24,$height)
  $g=[Drawing.Graphics]::FromImage($reference)
  try {
   $g.Clear($control.BackColor)
   [Windows.Forms.TextRenderer]::DrawText($g,$version,$font,[Drawing.Rectangle]::new(12,0,$measure.Width,$height),[Drawing.Color]::Silver,$tf)
  }finally{$g.Dispose()}
  try{$natural=InkBounds $reference $reference.Width $control.BackColor}finally{$reference.Dispose()}
  if($natural.IsEmpty){throw 'REFERENCE_TEXT_NOT_PAINTED'}
  foreach($active in @($false,$true)){
   $control.SetIdle($pair.Installed,'')
   if($active){$control.Begin($pair.Installed,$pair.Offered,'');$control.FinishAnimationForTest()}
   $control.Size=[Drawing.Size]::new($control.SuggestedWidth,$height)
   $image=[Drawing.Bitmap]::new($control.Width,$control.Height)
   $graphics=[Drawing.Graphics]::FromImage($image)
   $argsPaint=[Windows.Forms.PaintEventArgs]::new($graphics,$control.ClientRectangle)
   try {
    [void]$paint.Invoke($control,@($argsPaint))
    $button=[Drawing.Rectangle]$buttonField.GetValue($control)
    # Arrow begins to the right of installed text; exclude it from ink bounds.
    $right=if($active){$button.Left-26}else{$image.Width}
    Check ($right -ge $measure.Width -and $right -le $image.Width) ('measured version region '+$pair.Installed+' active='+$active)
    $ink=InkBounds $image $right $control.BackColor
    Check (!$ink.IsEmpty -and $ink.Left -gt 0 -and $ink.Top -gt 0 -and $ink.Right -lt $right -and $ink.Bottom -lt $image.Height -and [Math]::Abs($ink.Width-$natural.Width) -le 2 -and [Math]::Abs($ink.Height-$natural.Height) -le 2) ('visible complete version text '+$pair.Installed+' active='+$active)
    if($active){
     Check ($control.ClientRectangle.Contains($button) -and !$ink.IntersectsWith($button) -and $control.ButtonReady -and $control.OfferedVersion -ceq $pair.Offered) ('offered action bounded and ready '+$pair.Offered)
     $control.VisualPreviewOnly=$true
     Check (!$control.ButtonReady) 'preview cannot activate update'
     $control.VisualPreviewOnly=$false
    }else{Check (!$control.ButtonReady -and !$control.IsActive) 'idle cannot activate update'}
   }finally{$argsPaint.Dispose();$graphics.Dispose();$image.Dispose()}
  }
 }
}finally{$control.Dispose();$font.Dispose()}
'RDC_UPDATE_NOTICE_GEOMETRY_PASS='+$pass
