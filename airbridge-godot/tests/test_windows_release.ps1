# Desktop test restricted to this build's own window and QA paths.
$ErrorActionPreference='Stop'
$base=(Resolve-Path "$PSScriptRoot\..\..").Path
$qa="$base\qa\airbridge-godot"
$exe="$base\Play-Airbridge-Godot\AirbridgeGodot.exe"
$data="$qa\release_saves"
$env:APPDATA="$qa\release_profile"
$env:LOCALAPPDATA=$env:APPDATA
$env:TEMP=$env:APPDATA
$env:TMP=$env:APPDATA
$null=New-Item -ItemType Directory -Force -Path $data,$env:APPDATA
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
public static class GameClient {
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hwnd,uint msg,IntPtr wp,IntPtr lp);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr hwnd,out Rectangle size);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr hwnd,ref Point origin);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr value);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hwnd,IntPtr dc,uint flags);
  public static Rectangle Area(IntPtr wnd) {
    Rectangle size; Point origin = new Point();
    if(!GetClientRect(wnd,out size)||!ClientToScreen(wnd,ref origin)) throw new Exception("Window unavailable");
    return new Rectangle(origin,size.Size);
  }
  static int Spread(Bitmap b) {
    int lo=255,hi=0;
    for(int y=10;y<b.Height;y+=20) for(int x=10;x<b.Width;x+=20) {
      int c=b.GetPixel(x,y).R;lo=Math.Min(lo,c);hi=Math.Max(hi,c);
    }
    return hi-lo;
  }
  public static int Capture(IntPtr hwnd,string path) {
    var area=Area(hwnd);
    using(var b=new Bitmap(area.Width,area.Height,PixelFormat.Format24bppRgb)){
      using(var g=Graphics.FromImage(b)){
        var dc=g.GetHdc();
        bool ok=PrintWindow(hwnd,dc,3);
        g.ReleaseHdc(dc);
        if(!ok || Spread(b)<80) {
          if(GetForegroundWindow()!=hwnd) return -1;
          g.CopyFromScreen(area.Location, Point.Empty, area.Size);
          if(GetForegroundWindow()!=hwnd) return -1;
        }
      }
      int contrast=Spread(b);
      if(contrast>=80) b.Save(path,ImageFormat.Png);
      return contrast;
    }
  }
}
"@
$oldDpi=[GameClient]::SetThreadDpiAwarenessContext([IntPtr](-4))
function Send-GameClick([int]$x,[int]$y) {
    $lp=[IntPtr](($y -shl 16) -bor $x)
    foreach($msg in 512,513,514) {
        $wp=if($msg -eq 513){1}else{0}
        if(![GameClient]::PostMessage($wnd,$msg,[IntPtr]$wp,$lp)){throw 'Game window no longer exists'}
        Start-Sleep -Milliseconds 60
    }
    Start-Sleep -Milliseconds 410
}
function Capture-GameView([string]$name) {
    $spread=[GameClient]::Capture($wnd,"$qa\m4_release_$name.png")
    if($spread -lt 80){throw "Cannot capture client area ($name) contrast=$spread"}
    Write-Output "Captured $name contrast=$spread"
}
function Read-GameMemory([string]$stage) {
    $proc.Refresh()
    if($proc.HasExited -or !$proc.Responding){throw "Not responding at $stage"}
    $record.memory[$stage]=[ordered]@{elapsed_ms=$watch.ElapsedMilliseconds;ws_bytes=$proc.WorkingSet64;peak_ws_bytes=$proc.PeakWorkingSet64;private_bytes=$proc.PrivateMemorySize64}
}
function Get-SavePayload {
    $save=Get-Content -LiteralPath $manual -Raw -Encoding UTF8|ConvertFrom-Json
    $sha=[Security.Cryptography.SHA256]::Create()
    $digest=[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($save.payload))).Replace('-','').ToLowerInvariant()
    $sha.Dispose()
    if($digest -ne $save.sha256){throw 'Save hash mismatch'}
    return $digest
}
$report=[ordered]@{exe_sha256=(Get-FileHash $exe).Hash;bytes=(Get-Item $exe).Length;data=$data;runs=@();ok=$false}
$manual=Join-Path $data 'manual_1.json'
$cfg=Join-Path $data 'settings.cfg'
try {
    foreach($pass in 1,2){
        $log=Join-Path $qa "m4_release_$pass.log"
        $record=[ordered]@{pass=$pass;memory=[ordered]@{}}
        $report.runs+=$record
        $start=[Diagnostics.ProcessStartInfo]::new()
        $start.FileName=$exe
        $start.WorkingDirectory=Split-Path $exe
        $start.UseShellExecute=$false
        $start.Arguments='--print-fps --log-file "'+$log+'" -- --data-dir="'+$data.Replace('\','/')+'"'
        $began=[DateTime]::UtcNow
        $watch=[Diagnostics.Stopwatch]::StartNew()
        $proc=[Diagnostics.Process]::Start($start)
        try {
            $record.pid=$proc.Id
            do {
                Start-Sleep -Milliseconds 100
                $proc.Refresh()
                $wnd=$proc.MainWindowHandle
                if($proc.HasExited -or $watch.Elapsed.TotalSeconds -gt 55){throw 'Main window failed'}
            } until($wnd -ne 0 -and $proc.MainWindowTitle.Contains('Valley Era'))
            $record.window_ms=$watch.ElapsedMilliseconds
            $record.title=$proc.MainWindowTitle
            $area=[GameClient]::Area($wnd)
            $record.client=@($area.X,$area.Y,$area.Width,$area.Height)
            Write-Output "RELEASE pass $pass pid=$($proc.Id) $($record.title) $area"
            if($area.Width -ne 1600 -or $area.Height -ne 900){throw 'Unexpected client size'}
            Start-Sleep -Seconds 7
            Read-GameMemory 'title'
            Capture-GameView "title_$pass"
            if($pass -eq 1) {
                Send-GameClick 192 700    # settings
                Send-GameClick 1155 524  # toggle auto-pause
                Capture-GameView 'settings_changed'
                if(!(Test-Path $cfg) -or (Get-Item $cfg).LastWriteTimeUtc -lt $began){throw 'No updated settings'}
                $changed=[IO.File]::ReadAllText($cfg)
                $record.settings=$changed
                Send-GameClick 1180 770
                Send-GameClick 260 628    # new
                Send-GameClick 292 490    # standard
                Start-Sleep -Milliseconds 900
                Send-GameClick 310 125    # guide
                Send-GameClick 672 868    # manifest
                Send-GameClick 1230 292   # cycle slot 1
                Start-Sleep -Seconds 3
                Capture-GameView 'manifest'
                Read-GameMemory 'manifest'
                Send-GameClick 1540 40
                Send-GameClick 965 447    # save manual 1
                if(!(Test-Path $manual) -or (Get-Item $manual).LastWriteTimeUtc -lt $began){throw 'No updated save'}
                $record.save_sha256=Get-SavePayload
                Capture-GameView 'saved'
            } else {
                Send-GameClick 193 702
                Capture-GameView 'settings_reloaded'
                Send-GameClick 1155 524
                $restored=[IO.File]::ReadAllText($cfg)
                $record.settings=$restored
                if($changed -eq $restored){throw 'Preference did not survive restart'}
                Send-GameClick 1180 770
                Send-GameClick 242 542    # continue
                Start-Sleep -Seconds 4
                Read-GameMemory 'resumed'
                Capture-GameView 'resumed'
                Send-GameClick 1540 40
                Send-GameClick 965 447
                if((Get-Item $manual).LastWriteTimeUtc -lt $began){throw 'Save after reload failed'}
                $record.save_sha256=Get-SavePayload
                if($record.save_sha256 -ne $report.runs[0].save_sha256){throw 'Sim payload changed after restart'}
            }
            Read-GameMemory 'saved'
        } finally {
            if(!$proc.HasExited) {
                $null=$proc.CloseMainWindow()
                Start-Sleep -Milliseconds 600
                if(!$proc.HasExited){Send-GameClick 964 521}
                if(!$proc.WaitForExit(12000)){throw 'Normal close failed'}
            }
            $record.exit=$proc.ExitCode
            $record.duration_ms=$watch.ElapsedMilliseconds
            Write-Output "exit=$($record.exit)"
        }
        if($record.exit -ne 0){throw 'Process error'}
        if(!(Test-Path $log) -or (Get-Item $log).Length -eq 0){throw 'No process log'}
        if(Test-Path $log) {
            $record.problems=@(Select-String -Path $log -Pattern 'ERROR:|WARNING:|Failed loading|not found' |ForEach-Object {$_.Line})
            if($record.problems.Count -gt 0){throw 'Inspect release log'}
        }
    }
    $report.ok=$true
} finally {
    $null=[GameClient]::SetThreadDpiAwarenessContext($oldDpi)
    $report|ConvertTo-Json -Depth 7|Set-Content -LiteralPath "$qa\m4_windows.json" -Encoding utf8
}
