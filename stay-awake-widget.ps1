Add-Type -AssemblyName System.Windows.Forms, System.Drawing

$winApi = Add-Type -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)]
public struct POINT { public int x; public int y; }

[StructLayout(LayoutKind.Sequential)]
public struct SIZE { public int cx; public int cy; }

[StructLayout(LayoutKind.Sequential)]
public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }

[StructLayout(LayoutKind.Sequential, Pack = 1)]
public struct BLENDFUNCTION {
    public byte BlendOp;
    public byte BlendFlags;
    public byte SourceConstantAlpha;
    public byte AlphaFormat;
}

public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

[DllImport("user32.dll")]
public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

[DllImport("user32.dll")]
public static extern bool IsWindowVisible(IntPtr hWnd);

[DllImport("user32.dll")]
public static extern int GetWindowLong(IntPtr hWnd, int nIndex);

[DllImport("user32.dll")]
public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

[DllImport("user32.dll", ExactSpelling = true, SetLastError = true)]
public static extern bool UpdateLayeredWindow(IntPtr hwnd, IntPtr hdcDst, ref POINT pptDst, ref SIZE psize, IntPtr hdcSrc, ref POINT pprSrc, int crKey, ref BLENDFUNCTION pblend, int dwFlags);

[DllImport("user32.dll", ExactSpelling = true, SetLastError = true)]
public static extern IntPtr GetDC(IntPtr hWnd);

[DllImport("user32.dll", ExactSpelling = true, SetLastError = true)]
public static extern int ReleaseDC(IntPtr hWnd, IntPtr hDC);

[DllImport("gdi32.dll", ExactSpelling = true, SetLastError = true)]
public static extern IntPtr CreateCompatibleDC(IntPtr hDC);

[DllImport("gdi32.dll", ExactSpelling = true, SetLastError = true)]
public static extern bool DeleteDC(IntPtr hdc);

[DllImport("gdi32.dll", ExactSpelling = true, SetLastError = true)]
public static extern IntPtr SelectObject(IntPtr hDC, IntPtr hObject);

[DllImport("gdi32.dll", ExactSpelling = true, SetLastError = true)]
public static extern bool DeleteObject(IntPtr hObject);

[DllImport("psapi.dll")]
public static extern bool EmptyWorkingSet(IntPtr hProcess);

[DllImport("kernel32.dll", SetLastError = true)]
public static extern uint SetThreadExecutionState(uint esFlags);

[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
public class MEMORYSTATUSEX {
    public uint dwLength;
    public uint dwMemoryLoad;
    public ulong ullTotalPhys;
    public ulong ullAvailPhys;
    public ulong ullTotalPageFile;
    public ulong ullAvailPageFile;
    public ulong ullTotalVirtual;
    public ulong ullAvailVirtual;
    public ulong ullAvailExtendedVirtual;
    public MEMORYSTATUSEX() { this.dwLength = (uint)Marshal.SizeOf(typeof(MEMORYSTATUSEX)); }
}

[DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
[return: MarshalAs(UnmanagedType.Bool)]
public static extern bool GlobalMemoryStatusEx([In, Out] MEMORYSTATUSEX lpBuffer);
'@ -Name 'Native' -Namespace 'Win32' -PassThru

$formCode = @'
using System;
using System.Windows.Forms;
public class LayeredForm : Form {
    public LayeredForm() {
        this.FormBorderStyle = FormBorderStyle.None;
        this.ShowInTaskbar = false;
        this.TopMost = true;
    }
    protected override CreateParams CreateParams {
        get {
            CreateParams cp = base.CreateParams;
            cp.ExStyle |= 0x00080000;
            return cp;
        }
    }
}
'@
Add-Type -TypeDefinition $formCode -ReferencedAssemblies System.Windows.Forms

function Get-CooperativeVerticalPosition([IntPtr]$selfHandle, [int]$w, [int]$h) {
    $area = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $obstacles = New-Object System.Collections.Generic.List[Drawing.Rectangle]

    $callback = [Win32.Native+EnumWindowsProc]{
        param($hwnd, $lparam)
        if ($hwnd -ne $selfHandle -and [Win32.Native]::IsWindowVisible($hwnd)) {
            $exStyle = [Win32.Native]::GetWindowLong($hwnd, -20)
            if (($exStyle -band 0x00000008) -ne 0) {
                $r = New-Object Win32.Native+RECT
                if ([Win32.Native]::GetWindowRect($hwnd, [ref]$r)) {
                    $ow = $r.Right - $r.Left
                    $oh = $r.Bottom - $r.Top
                    if ($ow -gt 10 -and $ow -lt ($area.Width * 0.75) -and $oh -gt 10 -and $oh -lt ($area.Height * 0.75)) {
                        $obstacles.Add((New-Object Drawing.Rectangle($r.Left, $r.Top, $ow, $oh)))
                    }
                }
            }
        }
        return $true
    }
    [Win32.Native]::EnumWindows($callback, [IntPtr]::Zero) | Out-Null

    $sorted = $obstacles | Sort-Object -Property Bottom -Descending
    $x = $area.Right - $w - 10
    $y = $area.Bottom - $h - 10
    $gap = 6

    $moved = $true
    $guard = 0
    while ($moved -and $guard -lt 25) {
        $moved = $false
        $guard++
        $candidate = New-Object Drawing.Rectangle($x, $y, $w, $h)
        foreach ($obs in $sorted) {
            if ($candidate.IntersectsWith($obs)) {
                $y = $obs.Top - $h - $gap
                $moved = $true
                break
            }
        }
    }

    if ($y -lt ($area.Top + 10)) {
        $y = $area.Bottom - $h - 10
        $x = $area.Right - $w - 280
    }
    return (New-Object Drawing.Point($x, $y))
}

function New-RoundedRectPath([Drawing.Rectangle]$rect, [int]$radius) {
    $path = New-Object Drawing.Drawing2D.GraphicsPath
    $d = $radius * 2
    $path.AddArc($rect.X, $rect.Y, $d, $d, 180, 90)
    $path.AddArc($rect.Right - $d, $rect.Y, $d, $d, 270, 90)
    $path.AddArc($rect.Right - $d, $rect.Bottom - $d, $d, $d, 0, 90)
    $path.AddArc($rect.X, $rect.Bottom - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Set-LayeredBitmap([IntPtr]$hwnd, [Drawing.Bitmap]$bmp, [int]$x, [int]$y) {
    $screenDc = [Win32.Native]::GetDC([IntPtr]::Zero)
    $memDc = [Win32.Native]::CreateCompatibleDC($screenDc)
    $hBitmap = $bmp.GetHbitmap([Drawing.Color]::FromArgb(0))
    $oldBitmap = [Win32.Native]::SelectObject($memDc, $hBitmap)

    $size = New-Object Win32.Native+SIZE
    $size.cx = $bmp.Width
    $size.cy = $bmp.Height

    $pointSource = New-Object Win32.Native+POINT
    $pointSource.x = 0
    $pointSource.y = 0

    $topPos = New-Object Win32.Native+POINT
    $topPos.x = $x
    $topPos.y = $y

    $blend = New-Object Win32.Native+BLENDFUNCTION
    $blend.BlendOp = 0
    $blend.BlendFlags = 0
    $blend.SourceConstantAlpha = 255
    $blend.AlphaFormat = 1

    [Win32.Native]::UpdateLayeredWindow($hwnd, $screenDc, [ref]$topPos, [ref]$size, $memDc, [ref]$pointSource, 0, [ref]$blend, 2) | Out-Null

    [Win32.Native]::SelectObject($memDc, $oldBitmap) | Out-Null
    [Win32.Native]::DeleteObject($hBitmap) | Out-Null
    [Win32.Native]::DeleteDC($memDc) | Out-Null
    [Win32.Native]::ReleaseDC([IntPtr]::Zero, $screenDc) | Out-Null
}

$script:awake = $true
$script:textOnly = $false
$script:bgAlpha = 215

$form = New-Object LayeredForm
$form.Cursor = [Windows.Forms.Cursors]::Hand
$font = New-Object Drawing.Font('Cascadia Mono', 9.0, [Drawing.FontStyle]::Bold)

$updateUI = {
    if ($script:awake) {
        [Win32.Native]::SetThreadExecutionState(2147483651) | Out-Null
        $txt = "[*] AWAKE: ON"
        $col = if ($script:textOnly) { [Drawing.Color]::FromArgb(255, 255, 183, 3) } else { [Drawing.Color]::FromArgb(255, 251, 191, 36) }
    } else {
        [Win32.Native]::SetThreadExecutionState(2147483648) | Out-Null
        $txt = "[zZ] AWAKE: OFF"
        $col = [Drawing.Color]::FromArgb(255, 161, 161, 170)
    }

    $tmp = New-Object Drawing.Bitmap(1, 1)
    $tg = [Drawing.Graphics]::FromImage($tmp)
    $sz = $tg.MeasureString($txt, $font)
    $tg.Dispose()
    $tmp.Dispose()

    $w = [math]::Ceiling($sz.Width) + 20
    $h = [math]::Ceiling($sz.Height) + 12

    $bmp = New-Object Drawing.Bitmap($w, $h, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [Drawing.Text.TextRenderingHint]::AntiAlias

    $rect = New-Object Drawing.Rectangle(0, 0, ($w - 1), ($h - 1))
    $path = New-RoundedRectPath $rect 8

    if ($script:textOnly) {
        $g.FillPath((New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(5, 0, 0, 0))), $path)
        $sb = New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(215, 10, 10, 15))
        foreach ($dx in @(-1, 0, 1)) {
            foreach ($dy in @(-1, 0, 1)) {
                if ($dx -ne 0 -or $dy -ne 0) {
                    $g.DrawString($txt, $font, $sb, (10 + $dx), (6 + $dy))
                }
            }
        }
    } else {
        $g.FillPath((New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb($script:bgAlpha, 24, 24, 27))), $path)
        $g.DrawPath((New-Object Drawing.Pen([Drawing.Color]::FromArgb(75, 255, 255, 255), 1)), $path)
    }

    $g.DrawString($txt, $font, (New-Object Drawing.SolidBrush($col)), 10, 6)
    $g.Dispose()

    $pos = Get-CooperativeVerticalPosition $form.Handle $w $h
    $form.Size = New-Object Drawing.Size($w, $h)
    $form.Location = $pos
    Set-LayeredBitmap $form.Handle $bmp $pos.X $pos.Y
    $bmp.Dispose()
}

$menu = New-Object Windows.Forms.ContextMenuStrip
$menu.BackColor = '#27272A'
$menu.ForeColor = 'White'

$txtItem = New-Object Windows.Forms.ToolStripMenuItem('Text-Only (No Background)')
$txtItem.CheckOnClick = $true
$txtItem.Add_Click({
    $script:textOnly = $txtItem.Checked
    & $updateUI
})
$menu.Items.Add($txtItem) | Out-Null

$menu.Items.Add('-') | Out-Null
$closeItem = $menu.Items.Add('Close Widget')
$closeItem.Add_Click({
    [Win32.Native]::SetThreadExecutionState(2147483648) | Out-Null
    $form.Close()
})
$form.ContextMenuStrip = $menu

$form.Add_MouseClick({
    if ($_.Button -eq 'Left') {
        $script:awake = -not $script:awake
        & $updateUI
    }
})

$timer = New-Object Windows.Forms.Timer -Property @{ Interval = 1500 }
$timer.Add_Tick($updateUI)
$form.Add_Shown({ & $updateUI })
$timer.Start()
[Windows.Forms.Application]::Run($form)
