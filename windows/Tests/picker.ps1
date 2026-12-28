param([Parameter(Mandatory)][string]$Exe)
$ErrorActionPreference = 'Stop'
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Picker {
  [DllImport("user32.dll")] public static extern IntPtr GetDlgItem(IntPtr window, int id);
  [DllImport("user32.dll")] public static extern int GetDlgCtrlID(IntPtr window);
  [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr window, int command);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)]
  public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string name, string title);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)]
  public static extern IntPtr SendMessage(IntPtr window, int msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll", EntryPoint="SendMessageW", CharSet=CharSet.Unicode, ExactSpelling=true)]
  public static extern IntPtr SendText(IntPtr window, int msg, IntPtr w, string text);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr window, int msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr window, IntPtr process);
  [DllImport("user32.dll")] static extern bool GetGUIThreadInfo(uint thread, ref GuiInfo info);
  [StructLayout(LayoutKind.Sequential)] struct GuiInfo {
    public int size, flags;
    public IntPtr active, focus, capture, menuOwner, moveSize, caret;
    public int left, top, right, bottom;
  }
  public static IntPtr FocusedWindow(IntPtr window) {
    var info = new GuiInfo { size = Marshal.SizeOf(typeof(GuiInfo)) };
    return GetGUIThreadInfo(GetWindowThreadProcessId(window, IntPtr.Zero), ref info)
      ? info.focus : IntPtr.Zero;
  }
  public static bool InMenu(IntPtr window) {
    var info = new GuiInfo { size = Marshal.SizeOf(typeof(GuiInfo)) };
    return GetGUIThreadInfo(GetWindowThreadProcessId(window, IntPtr.Zero), ref info)
      && (info.flags & 4) != 0 && info.menuOwner == window;
  }
  public static IntPtr OwnedWindow(IntPtr owner, string name) {
    IntPtr child = IntPtr.Zero;
    while ((child = FindWindowEx(IntPtr.Zero, child, name, null)) != IntPtr.Zero)
      if (GetWindow(child, 4) == owner) return child;
    return IntPtr.Zero;
  }
}
"@
$id = "BywayProbe-$([guid]::NewGuid())"
$client = "HKCU:\Software\Clients\StartMenuInternet\$id"
$otherClient = "HKCU:\Software\Clients\StartMenuInternet\$id-other"
$probe = (Resolve-Path "$PSScriptRoot\..\..\build\native\tests-gui.exe").Path
$otherProbe = Join-Path ([IO.Path]::GetTempPath()) "$id-other.exe"
$openedLink = [Threading.EventWaitHandle]::new($false, 'ManualReset', $id)
$editedUrl = "https://example.org/$([char]0x8DEF)$([char]0x5F84)?a=1&b=%2F#demo"
try {
  Copy-Item -LiteralPath $probe -Destination $otherProbe -Force
  New-Item "$client\shell\open\command" -Force | Out-Null
  Set-Item "$client\shell\open\command" -Value ('"{0}" --test {1} "%1"' -f $probe,$id)
  Set-Item $client -Value "!A-$id"
  New-Item "$otherClient\shell\open\command" -Force | Out-Null
  Set-Item "$otherClient\shell\open\command" -Value ('"{0}" --test {1}-other "%1"' -f $otherProbe,$id)
  Set-Item $otherClient -Value "!B-$id"
  $picker = Start-Process $Exe -ArgumentList 'http://example.org/' -WindowStyle Hidden -PassThru
  if (!$picker.WaitForInputIdle(10000)) { throw 'Picker startup timed out' }
  $picker.Refresh()
  $window = $picker.MainWindowHandle
  if (!$window.ToInt64()) { throw 'Missing picker' }
  $tip = [Picker]::OwnedWindow($window, 'tooltips_class32')
  # TTM_GETTOOLCOUNT
  if ([Picker]::SendMessage($tip, 0x40d, 0, 0).ToInt64() -lt 1) { throw 'No browser tooltips' }
  $edit = [Picker]::GetDlgItem($window, 12)
  [void][Picker]::SendMessage($edit, 0xb1, 2, 5) # EM_SETSEL
  [void][Picker]::SendMessage($window, 0x7e, 0, 0) # WM_DISPLAYCHANGE
  $edit = [Picker]::GetDlgItem($window, 12)
  if ([Picker]::SendMessage($edit, 0xb0, 0, 0).ToInt64() -ne 0x50002) { throw 'Selection lost' }
  # A middle click after a scheme edit must launch, follow the rescanned target across reordering, and keep focus.
  $button = [Picker]::FindWindowEx($window, 0, 'Button', "!A-$id")
  $otherButton = [Picker]::FindWindowEx($window, 0, 'Button', "!B-$id")
  if (!$button.ToInt64() -or !$otherButton.ToInt64()) { throw 'Missing probe' }
  if ([Picker]::GetDlgCtrlID($button) -ge [Picker]::GetDlgCtrlID($otherButton)) {
    throw 'Unexpected initial browser order'
  }
  Set-Item $client -Value "!C-$id"
  [void][Picker]::SendText($edit, 0x0c, 0, $editedUrl)
  [void][Picker]::PostMessage($button, 0x208, 0, 0) # WM_MBUTTONUP
  if (!$openedLink.WaitOne(5000)) { throw 'Edited URL did not reach the probe' }
  $rescannedButton = [Picker]::FindWindowEx($window, 0, 'Button', "!C-$id")
  $rescannedOther = [Picker]::FindWindowEx($window, 0, 'Button', "!B-$id")
  if (!$rescannedButton.ToInt64() -or !$rescannedOther.ToInt64()) { throw 'Stale browser list' }
  if ([Picker]::GetDlgCtrlID($rescannedButton) -le [Picker]::GetDlgCtrlID($rescannedOther)) {
    throw 'Browser order did not swap'
  }
  $focused = [Threading.SpinWait]::SpinUntil([Func[bool]]{
    [Picker]::FocusedWindow($window) -eq $rescannedButton
  }, 3000)
  if (!$focused) {
    $actual = [Picker]::FocusedWindow($window)
    throw ('Rescanned target button lost keyboard focus (actual=0x{0:X} expected=0x{1:X})' -f $actual.ToInt64(), $rescannedButton.ToInt64())
  }
  [void][Picker]::PostMessage($window, 0x104, 0x79, 0) # WM_SYSKEYDOWN, F10
  $opened = [Threading.SpinWait]::SpinUntil([Func[bool]]{
    [Picker]::InMenu($window)
  }, 3000)
  if (!$opened) { throw 'F10 menu missing' }
  'Picker checks passed'
} finally {
  $openedLink.Dispose()
  if ($picker -and !$picker.HasExited) {
    [void][Picker]::PostMessage($picker.MainWindowHandle, 0x1f, 0, 0) # WM_CANCELMODE
    [void]$picker.CloseMainWindow()
    if (!$picker.WaitForExit(3000)) {
      $picker.Kill()
      [void]$picker.WaitForExit(3000)
    }
  }
  Remove-Item -LiteralPath $client, $otherClient -Recurse -Force -ErrorAction SilentlyContinue
  Remove-Item -LiteralPath $otherProbe -Force -ErrorAction SilentlyContinue
}
