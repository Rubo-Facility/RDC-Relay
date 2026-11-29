# Durable divider contrast contract, not historical exact-source comparison.
# No Git-history dependency, actual GUI, Remote, credentials or network.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$source=[IO.File]::ReadAllText((Join-Path $root 'Source\remote-window.ps1'))
$pass=0
function Check([bool]$ok,[string]$name){if(!$ok){throw ('FAIL '+$name)};$script:pass++;'PASS '+$name}
function Linear([double]$v){$v/=255;if($v -le 0.04045){return $v/12.92};return [Math]::Pow(($v+0.055)/1.055,2.4)}
function Lum([int[]]$c){return 0.2126*(Linear $c[0])+0.7152*(Linear $c[1])+0.0722*(Linear $c[2])}
function ReadRgb([string]$text,[string]$pattern,[string]$label){
 $m=[regex]::Matches($text,$pattern)
 if($m.Count -ne 1){throw ('MISSING_OR_AMBIGUOUS_COLOR '+$label)}
 $rgb=@(1..3|ForEach-Object{[int]$m[0].Groups[$_].Value})
 if(@($rgb|Where-Object{$_ -lt 0 -or $_ -gt 255}).Count){throw ('COLOR_RANGE '+$label)}
 return $rgb
}
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tokens,[ref]$errors)
Check ($errors.Count -eq 0) 'GUI script parses'
$defs=@($ast.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Set-RdcSoftwareDividerVisual'},$true))
if($defs.Count -ne 1){throw 'DIVIDER_STATE_FUNCTION'}
$sw=$defs[0].Extent.Text
$gpuStart=$source.IndexOf('public sealed class RdcGpuDividerHost : ElementHost {',[StringComparison]::Ordinal)
if($gpuStart -lt 0){throw 'GPU_DIVIDER_CLASS'}
$gpu=$source.Substring($gpuStart)
$bg=Lum @(18,20,23)
foreach($pair in @(@('warning','startupBlend'),@('fault','faultBlend'))){
 $state=$pair[0];$blend=$pair[1]
 $a=ReadRgb $sw ("'"+$state+"'\s*\{\[Drawing\.Color\]::FromArgb\((\d+),\s*(\d+),\s*(\d+)\)") ('software '+$state)
 $b=ReadRgb $gpu ('FromRgb\((\d+),\s*(\d+),\s*(\d+)\),\s*'+$blend+'\s*\)') ('GPU '+$state)
 Check (((Lum $a)+0.05)/($bg+0.05) -ge 3.0) ('software base rail contrast '+$state)
 Check (((Lum $b)+0.05)/($bg+0.05) -ge 3.0) ('GPU base rail contrast '+$state)
 Check (($a -join ',') -ceq ($b -join ',')) ('renderer base state color parity '+$state)
}
# The background is the accepted design reference, not sampled from live GPU.
# Build-time shader/binary validation and owner visual acceptance are separate gates.
'RDC_DIVIDER_PALETTE_PASS='+$pass
