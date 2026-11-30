$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent $PSScriptRoot

function New-RoundedRectPath([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $r * 2
    $path.AddArc($x, $y, $d, $d, 180, 90)
    $path.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $path.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $path.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Draw-YLicenceIcon([int]$size, [bool]$transparentBg) {
    $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)

    $s = [float]$size

    if (-not $transparentBg) {
        [float]$pad = $s * 0.04
        [float]$inner = $s - (2.0 * $pad)
        [float]$radius = $s * 0.22
        $bgPath = New-RoundedRectPath -x $pad -y $pad -w $inner -h $inner -r $radius
        $bgBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
            [System.Drawing.PointF]::new(0, 0),
            [System.Drawing.PointF]::new($s, $s),
            [System.Drawing.Color]::FromArgb(255, 15, 23, 42),
            [System.Drawing.Color]::FromArgb(255, 30, 41, 59)
        )
        $g.FillPath($bgBrush, $bgPath)

        # Subtle top-right radial glow clipped to rounded rect
        $g.SetClip($bgPath)
        $glowPath = New-Object System.Drawing.Drawing2D.GraphicsPath
        $glowPath.AddEllipse($s * 0.35, -$s * 0.15, $s * 0.85, $s * 0.85)
        $pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush($glowPath)
        $pgb.CenterColor = [System.Drawing.Color]::FromArgb(42, 56, 189, 248)
        $pgb.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 56, 189, 248))
        $g.FillPath($pgb, $glowPath)
        $pgb.Dispose()
        $glowPath.Dispose()
        $g.ResetClip()

        # Subtle inner border highlight
        $borderPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(45, 148, 163, 184), [Math]::Max(1.0, $s * 0.015))
        $g.DrawPath($borderPen, $bgPath)
        $borderPen.Dispose()
        $bgBrush.Dispose()
        $bgPath.Dispose()
    }

    # Minimalist geometric Y-Key / Hexagon Emblem
    # Outer sleek hexagon ring (license seal)
    $cx = $s * 0.5
    $cy = $s * 0.5
    $hexR = $s * 0.33
    $hexPts = New-Object System.Collections.Generic.List[System.Drawing.PointF]
    for ($i = 0; $i -lt 6; $i++) {
        $angle = ([Math]::PI / 3.0) * $i - ([Math]::PI / 2.0)
        $hexPts.Add([System.Drawing.PointF]::new($cx + $hexR * [Math]::Cos($angle), $cy + $hexR * [Math]::Sin($angle)))
    }
    $hexPath = New-Object System.Drawing.Drawing2D.GraphicsPath
    $hexPath.AddPolygon($hexPts.ToArray())
    $hexBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        [System.Drawing.PointF]::new($cx - $hexR, $cy - $hexR),
        [System.Drawing.PointF]::new($cx + $hexR, $cy + $hexR),
        [System.Drawing.Color]::FromArgb(35, 99, 102, 241),
        [System.Drawing.Color]::FromArgb(35, 14, 165, 233)
    )
    $g.FillPath($hexBrush, $hexPath)
    $hexPenBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        [System.Drawing.PointF]::new($cx - $hexR, $cy - $hexR),
        [System.Drawing.PointF]::new($cx + $hexR, $cy + $hexR),
        [System.Drawing.Color]::FromArgb(255, 129, 140, 248),
        [System.Drawing.Color]::FromArgb(255, 56, 189, 248)
    )
    $hexPen = New-Object System.Drawing.Pen($hexPenBrush, [Math]::Max(1.5, $s * 0.045))
    $hexPen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
    $g.DrawPath($hexPen, $hexPath)

    # Crisp White Geometric 'Y' + Key Stem in Center
    $yPen = New-Object System.Drawing.Pen([System.Drawing.Color]::White, [Math]::Max(2.0, $s * 0.082))
    $yPen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $yPen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $yPen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round

    $topLeft = [System.Drawing.PointF]::new($cx - $s * 0.145, $cy - $s * 0.145)
    $topRight = [System.Drawing.PointF]::new($cx + $s * 0.145, $cy - $s * 0.145)
    $junction = [System.Drawing.PointF]::new($cx, $cy + $s * 0.01)
    $bottom = [System.Drawing.PointF]::new($cx, $cy + $s * 0.185)

    $g.DrawLine($yPen, $topLeft, $junction)
    $g.DrawLine($yPen, $topRight, $junction)
    $g.DrawLine($yPen, $junction, $bottom)

    # Small key-bit notch on bottom-right of Y stem (subtle key motif)
    $notchStart = [System.Drawing.PointF]::new($cx + $s * 0.018, $cy + $s * 0.125)
    $notchEnd = [System.Drawing.PointF]::new($cx + $s * 0.088, $cy + $s * 0.125)
    $notchPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 56, 189, 248), [Math]::Max(1.5, $s * 0.052))
    $notchPen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $notchPen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $g.DrawLine($notchPen, $notchStart, $notchEnd)

    $notchPen.Dispose()
    $yPen.Dispose()
    $hexPen.Dispose()
    $hexPenBrush.Dispose()
    $hexBrush.Dispose()
    $hexPath.Dispose()
    $g.Dispose()
    return $bmp
}

function Save-Png([System.Drawing.Bitmap]$bmp, [string]$path) {
    $dir = Split-Path -Parent $path
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

# 1. Master asset icons
$master = Draw-YLicenceIcon 1024 $false
Save-Png $master "$root\assets\icon\ylicence_icon.png"
$fg = Draw-YLicenceIcon 1024 $true
Save-Png $fg "$root\assets\icon\ylicence_foreground.png"

# 2. Android mipmaps
$androidDensities = @{
    "mipmap-mdpi"    = 48
    "mipmap-hdpi"    = 72
    "mipmap-xhdpi"   = 96
    "mipmap-xxhdpi"  = 144
    "mipmap-xxxhdpi" = 192
}
foreach ($kv in $androidDensities.GetEnumerator()) {
    $bmp = Draw-YLicenceIcon $kv.Value $false
    Save-Png $bmp "$root\android\app\src\main\res\$($kv.Key)\ic_launcher.png"
}

# 3. Windows multi-resolution ICO (PNG-in-ICO format)
$icoSizes = @(16, 24, 32, 48, 64, 128, 256)
$pngStreams = @()
foreach ($sz in $icoSizes) {
    $bmp = Draw-YLicenceIcon $sz $false
    $ms = New-Object System.IO.MemoryStream
    $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    $pngStreams += ,($ms.ToArray())
    $ms.Dispose()
}

$icoPath = "$root\windows\runner\resources\app_icon.ico"
$fs = [System.IO.File]::Open($icoPath, [System.IO.FileMode]::Create)
$bw = New-Object System.IO.BinaryWriter($fs)
# ICONDIR header: reserved(2)=0, type(2)=1, count(2)
$bw.Write([UInt16]0)
$bw.Write([UInt16]1)
$bw.Write([UInt16]$icoSizes.Count)

$offset = 6 + (16 * $icoSizes.Count)
for ($i = 0; $i -lt $icoSizes.Count; $i++) {
    $sz = $icoSizes[$i]
    $data = $pngStreams[$i]
    $dimByte = if ($sz -ge 256) { [byte]0 } else { [byte]$sz }
    $bw.Write($dimByte)          # width
    $bw.Write($dimByte)          # height
    $bw.Write([byte]0)           # color count
    $bw.Write([byte]0)           # reserved
    $bw.Write([UInt16]1)         # planes
    $bw.Write([UInt16]32)        # bit count
    $bw.Write([UInt32]$data.Length)
    $bw.Write([UInt32]$offset)
    $offset += $data.Length
}
for ($i = 0; $i -lt $icoSizes.Count; $i++) {
    $bw.Write($pngStreams[$i])
}
$bw.Close()
$fs.Close()

# 4. Inno Setup Wizard BMPs (164x314 large, 55x58 small)
$largeBmp = New-Object System.Drawing.Bitmap(164, 314)
$lg = [System.Drawing.Graphics]::FromImage($largeBmp)
$lg.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$lBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    [System.Drawing.Point]::new(0, 0),
    [System.Drawing.Point]::new(164, 314),
    [System.Drawing.Color]::FromArgb(255, 15, 23, 42),
    [System.Drawing.Color]::FromArgb(255, 30, 41, 59)
)
$lg.FillRectangle($lBrush, 0, 0, 164, 314)
$lIcon = Draw-YLicenceIcon 96 $true
$lg.DrawImage($lIcon, 34, 70, 96, 96)
$font = New-Object System.Drawing.Font("Segoe UI", 13, [System.Drawing.FontStyle]::Bold)
$subFont = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Regular)
$sf = New-Object System.Drawing.StringFormat
$sf.Alignment = [System.Drawing.StringAlignment]::Center
$lg.DrawString("YLicence", $font, [System.Drawing.Brushes]::White, [System.Drawing.RectangleF]::new(0, 180, 164, 30), $sf)
$lg.DrawString("Licences & Materiel", $subFont, [System.Drawing.Brushes]::LightSkyBlue, [System.Drawing.RectangleF]::new(0, 208, 164, 24), $sf)
$lIcon.Dispose(); $lBrush.Dispose(); $font.Dispose(); $subFont.Dispose(); $sf.Dispose(); $lg.Dispose()
New-Item -ItemType Directory -Path "$root\installer" -Force | Out-Null
$largeBmp.Save("$root\installer\wizard_large.bmp", [System.Drawing.Imaging.ImageFormat]::Bmp)
$largeBmp.Dispose()

$smallBmp = Draw-YLicenceIcon 55 $false
$smallBmp.Save("$root\installer\wizard_small.bmp", [System.Drawing.Imaging.ImageFormat]::Bmp)
$smallBmp.Dispose()

Write-Host "Icons and installer graphics generated successfully."
