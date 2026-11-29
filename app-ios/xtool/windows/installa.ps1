# Compila e installa Recomp (iPhone + Apple Watch) dal PC Windows. Da PowerShell, nella cartella del repository:
#   powershell -ExecutionPolicy Bypass -File app-ios\xtool\windows\installa.ps1            rinnovo e aggiornamento (iPhone + orologio)
#   ... installa.ps1 rinnova     come sopra, ma rinnova sempre la firma da Apple (/ricarica)
#   ... installa.ps1 orologio    rifà solo l'installazione sull'orologio
#   ... installa.ps1 compila     controlla che compili, senza telefono
#   ... installa.ps1 wifi        come il primo ma SENZA CAVO (iPhone sbloccato, stessa rete Wi-Fi); anche «rinnova wifi»
# Prima: iPhone collegato col cavo e sbloccato (oppure in Wi-Fi con «wifi»), orologio sbloccato e al polso.
param([string]$Cosa = 'tutto', [string]$Come = '')
$qui = Split-Path -Parent $MyInvocation.MyCommand.Path
$xtool = Split-Path -Parent $qui

if ($Cosa -ne 'compila' -and $Cosa -ne 'wifi' -and $Come -ne 'wifi') {
    # col cavo serve il servizio Apple di Windows (è lui che parla con l'iPhone via USB): lo avvio senza aprire la
    # finestra di «Apple Devices». In Wi-Fi non serve: fa tutto usbmux_wifi.py dentro WSL.
    if (-not (Get-Process -Name 'AppleMobileDeviceProcess' -ErrorAction SilentlyContinue)) {
        $p = Get-AppxPackage AppleInc.AppleDevices
        if ($p) { Invoke-CommandInDesktopPackage -PackageFamilyName $p.PackageFamilyName -AppId App -Command (Join-Path $p.InstallLocation 'AppleMobileDeviceLauncher.exe') }
        Start-Sleep 4
    }
    # se l'iPhone è «prestato» a Linux con usbipd, restituiscilo a Windows
    $usbipd = 'C:\Program Files\usbipd-win\usbipd.exe'
    if (Test-Path $usbipd) {
        $riga = & $usbipd list 2>$null | Select-String 'Apple Mobile Device.*Attached'
        if ($riga) { & $usbipd detach --busid ($riga.Line -split '\s+')[0] }
    }
}

wsl -d Ubuntu -u root --cd $xtool --exec bash ./installa.sh $Cosa $Come
