# -*- coding: utf-8, tab-width: 2 -*-

. ../lib/math.misc.ps1
. ../lib/bitmap.greyscale.ps1


function Write-GreyScaleBar($gs) {
  $csi = [char]0x1B + '['
  $fmt = $csi + '38;5;{0:000};48;5;{1:000}m {2}×{3:000} '
  $sb = [System.Text.StringBuilder]'('
  $brightnessToCodeNum = Xterm256GreyCodeLookupTable
  $txc = 255
  foreach ($gr in ($gs | uniq --count)) {
    $runlength, $brightness = [int[]]($gr.TrimStart() -split ' ')
    $bgc = $brightnessToCodeNum[$brightness]
    if ($runlength -ge 10) { $runlength = [char]([int]0x2487 + $runlength) }
    $null = $sb.Append([string]::Format($fmt, $txc, $bgc,
      $runlength, $brightness))
    if ($brightness -eq 128) {
      $txc = 16
      $null = $sb.Append($csi + '0m)')
      $sb.ToString()
      $sb = [System.Text.StringBuilder]'('
    }
  }
  $null = $sb.Append($csi + '0m)')
  $sb.ToString()
}


function Compare-AutoLut {
  'Convert-GreyPaletteToLookupTable:'
  $reliableGreys = Get-Xterm256ColorGreys
  $preferBright = Convert-GreyPaletteToLookupTable $reliableGreys
  Write-GreyScaleBar $preferBright
  # ( 4×000  9×008  ⒑×018  ⒑×028  ⒑×038  ⒑×048  ⒑×058  ⒑×068  ⒑×078  8×088  5×095  7×098  ⒑×108  ⒑×118  8×128 )
  # ( 5×135  7×138  ⒑×148  ⒑×158  8×168  5×175  7×178  ⒑×188  ⒑×198  8×208  5×215  7×218  ⒑×228  ⒔×238  ⒑×255 )
  # => 4 pixels in the darkest shade, and 10 in the brightest shade.

  # For comparison, we try to auto-select the closest color:
  'AutoLut:'
  $autoLUT = [byte[]]@(foreach ($i in 0..255) {
    $byDistance = $reliableGreys | Sort-Object { [math]::Abs($_ - $i) }
    $byDistance[0]
    # The difference here is that ::Abs may pick either side, while the
    # threshold approach will always choose the lower brightness as the
    # threshold. With the lower threshold, the border value for input
    # brightness just so makes the jump to the higher palette entry,
    # resulting in higher output brightness for the border values.
    # With ::Abs, both sides are equally good, and stability of the sorting
    # algorithm guarantees that equally-good candidates are returned in the
    # same order as they were in input. So autoLUT chooses the earliest
    # acceptable palette entry, and in a palette with strictly increasing
    # brightness, that results in a bias towards lower output brightness.
    # Preferring the earliest acceptable candidate is also what GDI (the .NET
    # graphics engine) would do when using closest-neighbor palette reduction.
    # Thus, in our scenario, autoLUT is the better approximation of GDI colors.
  })
  Write-GreyScaleBar $autoLUT
  # ( 5×000  9×008  ⒑×018  ⒑×028  ⒑×038  ⒑×048  ⒑×058  ⒑×068  ⒑×078  8×088  5×095  7×098  ⒑×108  9×118  9×128 )
  # ( 5×135  6×138  ⒑×148  ⒒×158  8×168  5×175  6×178  ⒑×188  ⒑×198  9×208  5×215  6×218  ⒒×228  ⒔×238  9×255 )
  # => 5 pixels in the darkest shade, and 9 in the brightest shade.

  # :TODO: Find a way to show only the common ranges with run-length encoding,
  #   to make the border values stand out more.
}






Compare-AutoLut
