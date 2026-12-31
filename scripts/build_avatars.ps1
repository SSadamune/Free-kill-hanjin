# Regenerate native 128px avatars from the registered square crops.
[CmdletBinding()]
param(
    [string]$Id
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$sourceDirectory = Join-Path $PSScriptRoot '../image/generals'
$OutputDirectory = Join-Path $sourceDirectory 'avatar'
$frames = Import-Csv -LiteralPath (Join-Path $PSScriptRoot 'avatar_crops.csv')
if ($Id) {
    $frames = @($frames | Where-Object { $_.id -ceq $Id })
    if (!$frames.Count) { throw "Unknown avatar ID $Id" }
}
$null = New-Item -ItemType Directory -Force -Path $OutputDirectory
$codec = [Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$params = [Drawing.Imaging.EncoderParameters]::new(1)
$params.Param[0] = [Drawing.Imaging.EncoderParameter]::new([Drawing.Imaging.Encoder]::Quality, [long]98)
try {
    foreach ($frame in $frames) {
        if ($frame.id -cnotmatch '^ziqiao_(?:guest|heg)__[a-z0-9_]+$' -or
            ($frame.detail -and $frame.detail -cnotmatch '^ziqiao_(guest|heg)__[a-z0-9_]+$')) {
            throw "Invalid avatar row $frame"
        }
    }
    $groups = $frames | Group-Object id
    foreach ($group in $groups) {
        $file = $group.Name + '.jpg'
        $bitmap = [Drawing.Bitmap]::new(128, 128, [Drawing.Imaging.PixelFormat]::Format24bppRgb)
        try {
            $canvas = [Drawing.Graphics]::FromImage($bitmap)
            try {
                $canvas.InterpolationMode = 'HighQualityBicubic'
                $canvas.PixelOffsetMode = 'HighQuality'
                foreach ($frame in $group.Group) {
                    $path = if ($frame.detail) { "portraitTop/$($frame.detail).jpg" } else { $file }
                    $source = [Drawing.Image]::FromFile((Join-Path $sourceDirectory $path))
                    try {
                        $x, $y, $size = [int]$frame.x, [int]$frame.y, [int]$frame.size
                        $top, $bottom = [int]$frame.top, [int]$frame.bottom
                        # Each additional panel replaces the area to the right of its diagonal.
                        $polygon = [Drawing.Drawing2D.GraphicsPath]::new()
                        try {
                            $polygon.AddPolygon([Drawing.Point[]]@(
                                [Drawing.Point]::new($top, 0), [Drawing.Point]::new(128, 0),
                                [Drawing.Point]::new(128, 128), [Drawing.Point]::new($bottom, 128)
                            ))
                            $canvas.SetClip($polygon)
                            $canvas.DrawImage($source, [Drawing.Rectangle]::new(0, 0, 128, 128),
                                $x, $y, $size, $size, [Drawing.GraphicsUnit]::Pixel)
                        } finally { $polygon.Dispose() }
                    } finally { $source.Dispose() }
                }
            } finally { $canvas.Dispose() }
            $bitmap.Save((Join-Path $OutputDirectory $file), $codec, $params)
        } finally { $bitmap.Dispose() }
    }
} finally { $params.Dispose() }
Write-Output "Generated $($groups.Count) avatars in $OutputDirectory"
