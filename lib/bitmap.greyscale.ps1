# -*- coding: utf-8, tab-width: 2 -*-


#function Verify-Xterm256Greys {
#  Get-Xterm256ColorGreys | Join-AsStrings
#  Debug-HeadAndTail 3 3 Get-Xterm256GreyRampGreymap
#  Debug-HeadAndTail 3 3 Get-Xterm256GreyRampCodemap
#}


function Get-Xterm256ColorGreys {
  # These are the reliable grey values from the xterm-256color palette,
  # "reliable" meaning not affected by user's color scheme.
  [byte[]]@(
    0 # Pure black at color code 16
    # Range 95..255: The 6 greys hiding in the diagonal of the 6x6x6 RGB cube.
    foreach ($i in 0..4) { (40 * $i) + 95 }
    # Range 8..238: The final grey ramp.
    foreach ($i in 0..23) { (10 * $i) + 8 }
    # Pure white was part of the RGB cube.

  # RGB cube diagonal and the grey ramp overlap, so we have to sort:
  ) | Sort-Object -Unique
}


function Get-Xterm256GreyLookupTable {
  # Map input brightness to the closest reliable grey
  $lut = [byte[]]@(
    @(0) * 3
    0..23 | ForEach-Object { @((10 * $_) + 8) * 10 }
    @(238) * 3
    @(255) * 10
  )
  0..3 | ForEach-Object {
    $grey = (40 * $_) + 95
    $fillFrom = $grey - 3
    $fillUpto = $grey + 1
    for ($i = $fillFrom; $i -le $fillUpto; $i++) { $lut[$i] = [byte]$grey }
  }
  $lut
}


function Xterm256GreyCodeLookupTable {
  # Map input brightness to the closest reliable grey's control code number
  [byte[]]@(
    @(16) * 3
    232..255 | ForEach-Object { @($_) * 10 }
    @(255) * 3
    @(231) * 10
  )
}


function Find-GreyPaletteThresholds([byte[]]$Palette) {
  # For each palette entry, the threshold is the darkest input color
  # for which the current palette entry still is too dark.
  # That is, as long as the input is at least threshold bright,
  # go the next step in the map.
  $pal = $Palette
  if (!$pal) { $pal = ($input | ForEach-Object { [byte]$_ }) }
  $n = $pal.Length - 1
  if ($n -lt 1) { return @() }
  $thresholds = New-Object byte[] $n
  $mustGrow = Make-IncreasingIntegersEnforcer -Min 0 -Max 255
  $prev = & $mustGrow $pal[0]
  for ($i = 0; $i -lt $n; $i++) {
    $val = & $mustGrow $pal[$i + 1]
    $thresholds[$i] = [Math]::Floor(($prev + $val) / 2)
    $prev = $val
  }
  return $thresholds
}


function Find-GreyPaletteEntryByThresholds([byte[]]$Thresholds, [byte]$Orig) {
  # ATTN: Supports arbitrarily long $Thresholds list so you *could* have
  #       a greymap with thousands of lightgrey before your white.
  #       If you want a [byte] result, cast it yourself.

  $idx = [Array]::BinarySearch($Thresholds, $Orig)
  if ($idx -ge 0) { return $idx } # Found exact match.
  # Otherwise, the .NET binary search returns the bit-wise complement of the
  # stop index. The stop index is the index of the haystack element where
  # search stopped because the haystack element was greater than the needle.
  # By the rules for how integers are stored in memory, the bit-wise compliment
  # is the negated stop index minus one. That extra "minus one" is required
  # to discern the 0 result (direct match at index 0) from immediate failure
  # (haystack element at index 0 already was greater than the needle).
  # To obtain the index of the threshold that $Orig failed to reach, we can
  # thus calculate -$idx - 1, and readers would have to stop and ponder if
  # that should have been + 1. So instead we undo the bit-wise compliment:
  return -bnot $idx
}


function Convert-GreyPaletteToLookupTable([byte[]]$Palette) {
  $pal = $Palette
  if (!$pal) { $pal = ($input | ForEach-Object { [byte]$_ }) }
  $thresholds = Find-GreyPaletteThresholds -Palette $pal
  $map = New-Object byte[] 256
  $nPal = $pal.Length
  $lastPalIdx = $nPal - 1
  $mapBrushPos = 0
  for ($i = 0; $i -lt $lastPalIdx; $i++) {
    $stopBefore = $thresholds[$i]
    $grey = $pal[$i]
    for (; $mapBrushPos -lt $stopBefore; $mapBrushPos++) {
      $map[$mapBrushPos] = $grey
    }
  }
  $grey = $pal[$lastPalIdx]
  for (; $mapBrushPos -lt 256; $mapBrushPos++) {
    $map[$mapBrushPos] = $grey
  }
  return $map
}


function Get-NamedGreyMap([string]$name) {
  $name = switch -CaseSensitive ($name) {
    '=' { 'verbatim' }
    '-' { 'negative' }
    default { $name }
  }
  switch -CaseSensitive ($name) {
    'verbatim' { [byte[]](0..255) }
    'negative' { [byte[]](255..0) }
    'xterm256' { Convert-GreyPaletteToLookupTable (Get-Xterm256ColorGreys) }
    default { throw [System.ArgumentException]"Unknown greymap name: $name" }
  }
}


function Get-NegativeGreyMap {
  # The no-op lookup table
  255..0 | ForEach-Object { [byte]$_ }
}


function Get-RGBFracPerceivedLuminance {
  param([double]$r, [double]$g, [double]$b)
  ((0.2126 * $r) + (0.7152 * $g) + (0.0722 * $b))
  # CIE Rec. 709 coefficients from section "Use of relative luminance" on
  # https://en.wikipedia.org/wiki/Luma_%28video%29?oldid=1351363170
}


function Get-RGB8bitPerceivedLuminance {
  param([byte]$r, [byte]$g, [byte]$b)
  # Naive strategy: Comvert to double, divide by 255, feed to
  # Get-RGBFracPerceivedLuminance. Unfortunately, binary float/double
  # numbers would need multiples of 1/256 to make that conversion lossless,
  # not multiples of 1/255 (our use case). And even with 1/256 it would
  # waste CPU cycles. Instead, since it's a linear sum and the coefficients
  # have precisely 4 digits, we can just scale all of the intergers up by
  # a factor of 1e4 and only divide at the end.
  $lum = ((2126 * $r) + (7152 * $g) + (722 * $b))
  # Do we need to clamp to 1e4*(byte range)?
  #   * Test: black -> $lum -eq 0. Lower limit safe.
  #   * Test: white -> $lum -eq 255e4. Upper limit safe.
  $lum = [double]$lum / 1e4 # 1e4 -is [double]
  $lum = Round-AwayFromZero $lum
  # Do we need to clamp to byte range due to rounding?
  #   * Test: black -> rounded $lum = 0. Lower limit safe.
  #   * Test: white -> rounded $lum = 255. Upper limit safe.
  [byte]$lum
}


function Convert-SystemDrawingBitmapToGreyscaleBytes {
  param(
    [System.Drawing.Bitmap]$Bitmap,
    [object]$GreyMap, # can be either:
    #   * $null for no greymap
    #   * [string] for Get-NamedGreyMap
    #   * byte[]<256> for custom greymap
    [int]$PadRight=0, [int]$PadBottom=0, [int]$PadEnd=0, [byte]$PadGrey=0,
    $BgColor='Black'
  )
  if ($GreyMap -is [string]) { $GreyMap = Get-NamedGreyMap $GreyMap }
  $bgc = $BgColor
  if ($bgc -is [string]) { $bgc = [System.Drawing.Color]::FromName($bgc) }
  $w = $Bitmap.Width
  $h = $Bitmap.Height
  $sz = (($w + $PadRight) * ($h + $PadBottom)) + $PadEnd
  $buf = New-Object byte[] $sz
  $written = 0
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $color = $Bitmap.GetPixel($x, $y)
      if ($color.A -ne 255) {
        $color = $color.MixOnto($bgc)
      }
      $grey = Get-RGB8bitPerceivedLuminance $color.R $color.G $color.B
      if ($GreyMap) { $grey = $GreyMap[$grey] }
      $buf[$written] = $grey
      $written++
    }
    [System.Array]::Fill($buf, $PadGrey, $written, $PadRight)
    $written += $PadRight
  }
  # All the $padBottom and $padEnd bytes are consecutive in the output
  # buffer, so we can just fill any potential remainder:
  [System.Array]::Fill($buf, $PadGrey, $written, $sz - $written)
  return $buf
}


function Convert-SystemDrawingBitmapToGreyscaleAnsiColorCodeHalfBlocks {
  param([System.Drawing.Bitmap]$Bitmap, [byte]$PaddingGrey=0,
    [object]$GreyMap = 'xterm256')
  if ($GreyMap -is [string]) { $GreyMap = Get-NamedGreyMap $GreyMap }
  $w = $Bitmap.Width
  $h = $Bitmap.Height
  $g = Convert-SystemDrawingBitmapToGreyscaleBytes `
    -Bitmap $Bitmap -GreyMap 'xterm256' -PadBottom ($h % 2)
  $n = $g.Length
  $g = Interleave-ByteLinePairs $w $g
  $csi = [char]0x1B + '['
  $chb = $csi + '38;5;{0:D3};48;5;{1:D3}m▀'
  $eol = $csi + '0m'
  $buf = ''
  $d = $w * 2
  for ($i = 0; $i -lt $n;) {
    $f = $g[$i++]
    $b = $g[$i++]
    $buf += [string]::Format($chb, $f, $b)
    if (($i % $d) -eq 0) {
      Write-Output "$buf$eol"
      $buf = ''
    }
  }
}



if ($args -and $args[0] -eq '--debug-icon') {
  $ErrorActionPreference = 'Stop'
  Add-Type -AssemblyName System.Drawing

  # $icon = [System.Drawing.Icon]::ExtractAssociatedIcon()
  # $bitmap = [System.Drawing.Bitmap]($icon.ToBitmap())

  . .\math.misc.ps1
  . .\codec.bytes.interleaveLinePairs.ps1

  $filePath = "/usr/share/icons/gnome/22x22/categories/package_graphics.png"
  $bitmap = New-Object System.Drawing.Bitmap($filePath)
  # $bitmap = [System.Drawing.Bitmap]'palette.icon.png'
  Write-Host "Image loaded: $bitmap <- $filePath"
  Convert-SystemDrawingBitmapToGreyscaleAnsiColorCodeHalfBlocks -Bitmap $bitmap
  # Convert-SystemDrawingBitmapToAsciiPGM -Bitmap $bitmap
}


function Convert-SystemDrawingBitmapToAsciiPGM {
  param([System.Drawing.Bitmap]$Bitmap, [string]$SaveAs)
  $bytes = Convert-SystemDrawingBitmapToGreyscaleBytes -Bitmap $Bitmap
  $pgm = "P2`n$($Bitmap.Width) $($Bitmap.Height)`n255`n$(
    $bytes -join ' ')`n"
  Set-Content -Path $SaveAs -Value $pgm -Encoding ASCII
}










##
