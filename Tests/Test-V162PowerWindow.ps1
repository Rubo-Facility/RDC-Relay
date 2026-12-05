# Isolated actual native window dispatch. No system-wide power messages.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
$root=Split-Path -Parent $PSScriptRoot
$src=[IO.File]::ReadAllText((Join-Path $root 'Source\RdcOwnerRuntime.cs'))
$a=$src.IndexOf('public sealed class RdcOwnerEndSessionWindow :')
$b=$src.IndexOf('// Localized native WinForms controls',$a)
if($a -lt 0 -or $b -le $a){throw 'SOURCE'}
Add-Type -TypeDefinition ('using System;using System.Windows.Forms;'+$src.Substring($a,$b-$a)+@"
public static class PowerFixture {
 [System.Runtime.InteropServices.DllImport("user32.dll")]
 static extern IntPtr SendMessage(IntPtr hwnd,int message,IntPtr wp,IntPtr lp);
 public static System.Collections.Generic.List<bool> Events=new System.Collections.Generic.List<bool>();
 public static int Ends;
 public static RdcOwnerEndSessionWindow Make(){return new RdcOwnerEndSessionWindow(delegate{Ends++;},delegate(bool s){Events.Add(s);});}
 public static long Send(RdcOwnerEndSessionWindow w,int m,int p){
  if(w.Handle==IntPtr.Zero||w.Handle==new IntPtr(65535))throw new InvalidOperationException();
  return SendMessage(w.Handle,m,new IntPtr(p),IntPtr.Zero).ToInt64();
 }
}
"@) -ReferencedAssemblies System.Windows.Forms,System.Drawing
$n=0
function Check($ok,$label){if(!$ok){throw ('FAIL '+$label)};$script:n++;'PASS '+$label}
function Send($m,$p){[PowerFixture]::Send($win,$m,$p)}
$win=[PowerFixture]::Make()
try{
 Check ((Send 0x218 4) -eq 1) 'suspend acknowledged'
 Check ([PowerFixture]::Events.Count -eq 1 -and [PowerFixture]::Events[0]) 'suspend boundary'
 [void](Send 0x218 4);Check ([PowerFixture]::Events.Count -eq 1) 'duplicate suspend ignored'
 [void](Send 0x218 18);Check ([PowerFixture]::Events.Count -eq 2 -and ![PowerFixture]::Events[1]) 'automatic resume'
 [void](Send 0x218 7);Check ([PowerFixture]::Events.Count -eq 2) 'paired user resume ignored'
 [void](Send 0x218 10);Check ([PowerFixture]::Events.Count -eq 2) 'unrelated power status ignored'
 [void](Send 0x218 18);Check ([PowerFixture]::Events.Count -eq 3) 'resume without suspend accepted'
 [void](Send 0x218 4);[void](Send 0x218 7);Check ([PowerFixture]::Events.Count -eq 5) 'user resume fallback'
 Check ((Send 0x11 0) -eq 1 -and [PowerFixture]::Ends -eq 0) 'provisional shutdown unchanged'
 [void](Send 0x16 0);Check ([PowerFixture]::Ends -eq 0) 'cancelled shutdown'
 [void](Send 0x16 1);[void](Send 0x16 1);Check ([PowerFixture]::Ends -eq 1) 'confirmed shutdown once'
 [void](Send 0x218 4);Check ([PowerFixture]::Events.Count -eq 5) 'no power callback after confirmed shutdown'
}finally{$win.Dispose()}
"RDC_POWER_WINDOW_PASS=$n"