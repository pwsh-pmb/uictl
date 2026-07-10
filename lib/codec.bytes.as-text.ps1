# -*- coding: utf-8, tab-width: 2 -*-

function Convert-BytesToUppercaseHexPairs([byte[]]$bytes) {
  return [System.BitConverter]::ToString($bytes).Replace('-', '')
}


function Convert-BytesToLowercaseHexPairs([byte[]]$bytes) {
  return (Convert-BytesToUppercaseHexPairs -bytes $bytes).ToLower()
}


function Get-BytesAsText([byte[]]$Bytes, [string]$Format) {
  switch -CaseSensitive ($Format) {
    'all' {
      $hex = Convert-BytesToUppercaseHexPairs -bytes $Bytes
      return @{
        base64 = [System.Convert]::ToBase64String($Bytes);
        bytes = $Bytes;
        hexLC = $hex.ToLower();
        hexUC = $hex;
      }
    }
    'base64' { return [System.Convert]::ToBase64String($Bytes) }
    'bytes' { return $Bytes }
    'hex' { return (Convert-BytesToLowercaseHexPairs -bytes $Bytes) }
    'HEX' { return (Convert-BytesToUppercaseHexPairs -bytes $Bytes) }
  }
  throw [System.ArgumentException]"Unsupported Format: '$Format'"
}










##
