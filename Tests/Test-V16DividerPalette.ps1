# Pure source/palette and offline shader reproducibility checks.
# No actual Remote, Host, network, credentials, or visible windows.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$base='351109be06eb00753d6d89453fd5f05ba3465a5b'
$pass=0
function Check([bool]$ok,[string]$name){if(!$ok){throw ('FAIL '+$name)};$script:pass++;'PASS '+$name}
function ReadSource([string]$name){[IO.File]::ReadAllText((Join-Path $root $name)).Replace([string][char]13,'')}
function ReadBaseline([string]$name){[Console]::OutputEncoding=New-Object Text.UTF8Encoding($false);$s=@(git -C $root show ($base+':'+$name));if($LASTEXITCODE){throw 'BASE_READ'};return ($s -join [char]10).TrimEnd()}
$palette=@{
 FAULT_RED='217.0/255.0,130.0/255.0,130.0/255.0'
 FAULT_RED_ORANGE='196.0/255.0,122.0/255.0,113.0/255.0'
 FAULT_HOT='233.0/255.0,179.0/255.0,164.0/255.0'
 STARTUP_YELLOW='217.0/255.0,199.0/255.0,122.0/255.0'
 STARTUP_AMBER='185.0/255.0,154.0/255.0,101.0/255.0'
 STARTUP_HOT='233.0/255.0,219.0/255.0,167.0/255.0'
}
$names=@('divider-caustic','divider-caustic-detail','divider-particles','divider-particles-core')
foreach($name in $names){
 $path='Source/'+$name+'.hlsl'
 $old=ReadBaseline $path
 $new=(ReadSource $path).TrimEnd()
 foreach($key in $palette.Keys){
  $rx=[regex]('(?m)(^static const float3 '+$key+'\s*= float3\()[^\r\n)]+(\);)')
  $count=$rx.Matches($old).Count
  $expected=if($name -eq 'divider-particles-core' -and $key.StartsWith('STARTUP_')){0}else{1}
  Check ($count -eq $expected) ($name+' baseline '+$key)
  $old=$rx.Replace($old,('${1}'+$palette[$key]+'${2}'))
 }
 if($old -cne $new){Write-Output ("DIFF_LEN="+$old.Length+","+$new.Length);for($i=0;$i -lt [Math]::Min($old.Length,$new.Length);$i++){if($old[$i] -cne $new[$i]){Write-Output ("FIRST_DIFF="+$i+" BASE="+[int]$old[$i]+" NEW="+[int]$new[$i]);break}}}
 Check ($old -ceq $new) ($name+' changes restricted to warning/danger palette; recovery and working math exact')
}
# Compare GPU and upper capsule against the accepted palette revision.
# Software fallback and its drag preview are now deliberately separate.
$path='Source/remote-window.ps1'
$new=(ReadSource $path).TrimEnd()
[Console]::OutputEncoding=New-Object Text.UTF8Encoding($false)
$accepted=(@(git -C $root show e232b1edb958b643b76aeba7db010034ce0a2917:Source/remote-window.ps1) -join [char]10).TrimEnd()
if($LASTEXITCODE){throw 'PALETTE_REVISION_READ'}
foreach($type in @('public class RdcStatusIndicator : Control {','class RdcGpuDividerHost')){
 $a=$accepted.IndexOf($type,[StringComparison]::Ordinal)
 $b=$new.IndexOf($type,[StringComparison]::Ordinal)
 if($a -lt 0 -or $b -lt 0){throw ('TYPE_ANCHOR '+$type)}
 $ae=$accepted.IndexOf([char]10+'}', $a)+2
 $be=$new.IndexOf([char]10+'}', $b)+2
 Check ($ae -gt $a -and $be -gt $b -and $accepted.Substring($a,$ae-$a) -ceq $new.Substring($b,$be-$b)) ('unchanged accepted '+$type)
}
Check ($new.Contains('FromRgb(217,199,122)') -and $new.Contains('FromRgb(217,130,130)')) 'GPU rail palette remains accepted'
$tokens=$null;$errors=$null
[void][Management.Automation.Language.Parser]::ParseInput($new,[ref]$tokens,[ref]$errors)
Check ($errors.Count -eq 0) 'GUI script parses'
function Linear([double]$v){$v/=255;if($v -le 0.04045){return $v/12.92};return [Math]::Pow(($v+0.055)/1.055,2.4)}
function Lum([int[]]$c){return 0.2126*(Linear $c[0])+0.7152*(Linear $c[1])+0.0722*(Linear $c[2])}
$bg=Lum @(18,20,23)
foreach($rgb in @(@(217,130,130),@(217,199,122))){
 Check (((Lum $rgb)+0.05)/($bg+0.05) -ge 3.0) ('base rail contrast above 3:1 '+($rgb -join ','))
}
# This source test never rewrites shader binaries; reproducibility is checked
# separately by the build job before committing.
'RDC_DIVIDER_PALETTE_PASS='+$pass
