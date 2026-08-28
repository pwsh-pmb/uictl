# -*- coding: utf-8, tab-width: 2 -*-

if (!$env:SystemRoot) { return }

Add-Type -AssemblyName System.Windows.Forms


function Set-ClipboardText () {
  [CmdletBinding()]
  param(
    [Parameter(
      Mandatory = $true, Position = 0,
      ValueFromPipeline = $true,
      ValueFromPipelineByPropertyName = $true
    )][ValidateNotNullOrEmpty()][string]$Text
  )
  process {
    [System.Windows.Forms.Clipboard]::SetText($Text)
  }
}


function Read-ClipboardTextFromHostLines () {
  param(
    [string]$StopLine = '',
    [bool]$Trim = $true
  )
  while ($true) {
    $ln = Read-Host
    if ($Trim) { $ln = $ln.Trim() }
    if ($ln -eq $StopLine) { break }
    [System.Windows.Forms.Clipboard]::SetText($ln)
  }
}





##
