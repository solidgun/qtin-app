# 앱 아이콘을 원본 png 하나로 모두 만든다 (설치 필요 없음, Windows 기본 System.Drawing).
#
#   powershell -ExecutionPolicy Bypass -File D:\Claude_Project\QTin\pwa\make_icons.ps1 "원본.png" [-Bg "#3363BD"] [-Erase "30,1130,200,1230"] [-Transparent]
#
# - 모든 아이콘에 -Bg 색 배경(기본 갓피플 파랑 #3363BD). 안드로이드 런처가 일반 아이콘을 잘라 쓰기 때문
#   -Transparent 를 주면 icon-192/512(일반, PC·탭)만 배경 없이 투명
# - icon-maskable-512 (안드로이드가 둥글게 자름)·apple-touch-icon(아이폰, 투명 불가)은 늘 배경
# - ..\app\index.html 의 화면 왼쪽 위 로고와 탭 아이콘(앱 안에 박힌 그림)도 같이 바꾼다
# - 파일 이름 버전(-vN)을 하나 올려 manifest·index.html·sw.js(캐시 이름도)·..\app\Code.gs(탭 아이콘) 주소를 함께 바꾼다.
#   이름이 바뀌어야 설치된 앱·브라우저가 새 아이콘으로 알아본다. 예전 파일은 지우지 않는다.
# - -Erase "x1,y1,x2,y2": 원본에서 투명하게 지울 칸(워터마크 등). 여러 개는 ';' 로 잇는다. 원본 픽셀 기준.
# 끝나면 git 커밋·푸시와 app\deploy.ps1 배포를 따로 한다.
param(
  [Parameter(Mandatory = $true)][string]$Src,
  [string]$Bg = '#3363BD',
  [string]$Erase = '',
  [switch]$Transparent
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class IconPix {
  // 투명하게 지우기
  public static void Clear(Bitmap b, int x1, int y1, int x2, int y2) {
    for (int y = Math.Max(0, y1); y < Math.Min(b.Height, y2); y++)
      for (int x = Math.Max(0, x1); x < Math.Min(b.Width, x2); x++) b.SetPixel(x, y, Color.Transparent);
  }
  // 불투명한 부분의 테두리 → [x, y, w, h]
  public static int[] Bounds(Bitmap b) {
    var d = b.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    var px = new byte[d.Stride * b.Height]; Marshal.Copy(d.Scan0, px, 0, px.Length); b.UnlockBits(d);
    int x0 = b.Width, y0 = b.Height, x1 = -1, y1 = -1;
    for (int y = 0; y < b.Height; y++) for (int x = 0; x < b.Width; x++)
      if (px[y * d.Stride + x * 4 + 3] > 16) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; }
    if (x1 < 0) throw new Exception("원본에 그림이 없습니다");
    return new[] { x0, y0, x1 - x0 + 1, y1 - y0 + 1 };
  }
}
'@

$srcBmp = New-Object System.Drawing.Bitmap (New-Object System.Drawing.Bitmap $Src)   # 32bpp ARGB 로 복사
if ($Erase) { foreach ($r in $Erase.Split(';')) { $v = $r.Split(',') | ForEach-Object { [int]$_ }; [IconPix]::Clear($srcBmp, $v[0], $v[1], $v[2], $v[3]) } }
$bb = [IconPix]::Bounds($srcBmp)
$bgColor = [System.Drawing.ColorTranslator]::FromHtml($Bg)

# 정사각형 캔버스(size)에 그림을 fill 비율로 가운데 놓는다. bg 가 $null 이면 투명
function New-Icon([int]$size, [double]$fill, $bg, [string]$out) {
  $bmp = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode = 'HighQualityBicubic'; $g.SmoothingMode = 'HighQuality'; $g.PixelOffsetMode = 'HighQuality'; $g.CompositingQuality = 'HighQuality'
  if ($bg) { $g.Clear($bg) } else { $g.Clear([System.Drawing.Color]::Transparent) }
  $s = $size * $fill / [Math]::Max($bb[2], $bb[3]); $w = $bb[2] * $s; $h = $bb[3] * $s
  $dst = New-Object System.Drawing.RectangleF ((($size - $w) / 2), (($size - $h) / 2), $w, $h)
  $srcR = New-Object System.Drawing.RectangleF $bb[0], $bb[1], $bb[2], $bb[3]
  $g.DrawImage($srcBmp, $dst, $srcR, [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose(); $bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
  Write-Host "  $([IO.Path]::GetFileName($out))  ${size}px"
}

# 지금 버전 → 다음 버전
$man = Join-Path $here 'manifest.webmanifest'
$m = [regex]::Match((Get-Content $man -Raw -Encoding UTF8), 'icon-192-v(\d+)\.png')
$old = if ($m.Success) { [int]$m.Groups[1].Value } else { 0 }
$new = $old + 1
Write-Host "아이콘 v$old → v$new (배경 $Bg)"
$anyBg = if ($Transparent) { $null } else { $bgColor }; $anyFill = if ($Transparent) { 0.92 } else { 0.70 }
New-Icon 192 $anyFill $anyBg (Join-Path $here "icon-192-v$new.png")
New-Icon 512 $anyFill $anyBg (Join-Path $here "icon-512-v$new.png")
New-Icon 512 0.54 $bgColor (Join-Path $here "icon-maskable-512-v$new.png")   # 안드로이드 런처는 가운데 약 2/3만 보여 준다
New-Icon 180 0.84 $bgColor (Join-Path $here "apple-touch-icon-v$new.png")
# 앱 화면 안의 그림(로고 96px, 탭 아이콘 64px)은 base64 로 박는다
$tmp = Join-Path $env:TEMP 'qtin-logo.png'
New-Icon 96 0.84 $bgColor $tmp; $logo64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($tmp))
New-Icon 64 0.84 $bgColor $tmp; $fav64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($tmp))
Remove-Item $tmp
$srcBmp.Dispose()

# 주소 바꾸기 (UTF-8, BOM 없이)
$utf8 = New-Object System.Text.UTF8Encoding $false
function Update-File([string]$path, [scriptblock]$fn) {
  if (-not (Test-Path $path)) { Write-Host "  (없음: $path)"; return }
  $t = [IO.File]::ReadAllText($path, $utf8); $u = & $fn $t
  if ($u -ne $t) { [IO.File]::WriteAllText($path, $u, $utf8); Write-Host "  고침: $([IO.Path]::GetFileName($path))" }
}
$pat = '(icon-192|icon-512|icon-maskable-512|apple-touch-icon)(-v\d+)?\.png'
$rep = { param($x) $x.Groups[1].Value + "-v$new.png" }
foreach ($f in 'manifest.webmanifest', 'index.html', 'sw.js') {
  Update-File (Join-Path $here $f) { param($t) $t = [regex]::Replace($t, $pat, $rep); [regex]::Replace($t, "qtin-shell-v(\d+)", { param($x) 'qtin-shell-v' + ([int]$x.Groups[1].Value + 1) }) }
}
Update-File (Join-Path (Split-Path $here -Parent) 'app\Code.gs') { param($t) [regex]::Replace($t, "qtin-app/$pat", { param($x) 'qtin-app/' + $x.Groups[1].Value + "-v$new.png" }) }
Update-File (Join-Path (Split-Path $here -Parent) 'app\index.html') { param($t)
  $t = [regex]::Replace($t, '(<div class="logo"[^>]*><img alt="" src=")data:image/png;base64,[A-Za-z0-9+/=]+', { param($x) $x.Groups[1].Value + 'data:image/png;base64,' + $logo64 })
  $t = [regex]::Replace($t, '(<link rel="icon" type="image/png" href=")data:image/png;base64,[A-Za-z0-9+/=]+', { param($x) $x.Groups[1].Value + 'data:image/png;base64,' + $fav64 })
  $t -replace '(\.logo\{[^}]*?background:)[^;}]+', ('${1}' + $Bg) }
Write-Host "완료. 다음: pwa 폴더 git 커밋·푸시, app\deploy.ps1 배포"
