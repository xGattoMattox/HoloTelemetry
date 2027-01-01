# HoloTelemetry - elenca i monitor collegati con il nome e la risoluzione nativa scritti nel loro EDID
# (gli stessi dati che HoloTelemetry usa per riconoscere il Corsair Xeneon Edge).
# Scrive il risultato anche in xeneon_edid.txt accanto a questo file.
$righe = Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorID | ForEach-Object {
    $nome = -join ($_.UserFriendlyName | Where-Object { $_ -ne 0 } | ForEach-Object { [char]$_ })
    $prod = -join ($_.ManufacturerName | Where-Object { $_ -ne 0 } | ForEach-Object { [char]$_ })
    $id = ($_.InstanceName -split '\\')[1]
    $chiave = 'HKLM:\SYSTEM\CurrentControlSet\Enum\' + ($_.InstanceName -replace '_0$', '') + '\Device Parameters'
    $edid = (Get-ItemProperty $chiave -ErrorAction SilentlyContinue).EDID
    $res = '(EDID non trovato)'
    if ($edid) {
        $w = [int]$edid[56] + (([int]$edid[58] -shr 4) -shl 8)
        $h = [int]$edid[59] + (([int]$edid[61] -shr 4) -shl 8)
        if ($h -gt 0) { $res = '{0} x {1}  (rapporto {2:N2})' -f $w, $h, ($w / $h) }
    }
    [pscustomobject]@{ Nome = $nome; Produttore = $prod; Modello = $id; 'Risoluzione nativa' = $res }
}
$testo = $righe | Format-Table -AutoSize | Out-String -Width 200
Write-Host $testo
$testo | Out-File -FilePath (Join-Path $PSScriptRoot 'xeneon_edid.txt') -Encoding utf8
Write-Host ('Risultato salvato in ' + (Join-Path $PSScriptRoot 'xeneon_edid.txt'))
