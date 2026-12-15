<#
  Lanceur du lab Shirudo (Windows PowerShell).
  Usage :  powershell -ExecutionPolicy Bypass -File .\lab.ps1 <commande>   (depuis le dossier du depot)

  up        demarre la VM cible (QEMU/KVM + TPM logiciel) dans la distro WSL shirudo-lab
  down      arrete la VM            | down-clean : arrete + efface son disque et son TPM
  status    shirudo status sur la cible
  operator  shell sur l'hote operateur (signe et construit les upatches) - dossier ~/shirudo
  target    shell root sur la cible (alias shirudo = binaire de confiance)
  demo1     cycle de vie d'un upatch + attaques de root
  demo2     Apache/PHP vulnerable : sans puis avec le shield app-sandbox
  demo3     limites du shield app-sandbox
  selftest  rejoue les 3 demos et verifie 15 resultats attendus

  stack        demarre la pile backend (registre OCI, collecteur OTel, ClickHouse) et enrole la cible
  demo4        chaine "production" : publication -> arbre signe -> synchro auto de la cible -> conformite backend
  demo5        observabilite runtime : intrusion rejouee, detections MITRE depuis le noyau ('demo5 keep' garde kernel-obs)
  xtop         console terminal du backend (q pour quitter)
  stack-down   arrete les conteneurs (donnees gardees) | stack-purge : efface registre, arbre, tables, CA
#>
param([Parameter(Position = 0)][string]$Command = 'help', [Parameter(Position = 1)][string]$Option = '')
# Chemin du depot vu depuis WSL (montage par defaut /mnt/<lettre>)
$S = '/mnt/' + $PSScriptRoot.Substring(0, 1).ToLower() + ($PSScriptRoot.Substring(2) -replace '\\', '/') + '/scripts'
$D = 'shirudo-lab'
# WSL arrete une distro sans session ouverte, ce qui tuerait la VM : une session cachee la garde active.
function Start-KeepAlive {
  $ka = Get-CimInstance Win32_Process -Filter "Name='wsl.exe'" | Where-Object { $_.CommandLine -like '*shirudo-lab*keepalive*' }
  if (-not $ka) {
    # Cree via WMI : le processus ne depend pas de cette console et survit a sa fermeture
    $cmd = "wsl.exe -d $D -- bash -c `"exec -a shirudo-keepalive sleep infinity`""
    $si = New-CimInstance -ClassName Win32_ProcessStartup -ClientOnly -Property @{ ShowWindow = [uint16]0 }
    Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = $cmd; ProcessStartupInformation = $si } | Out-Null
  }
}
function Stop-KeepAlive {
  Get-CimInstance Win32_Process -Filter "Name='wsl.exe'" | Where-Object { $_.CommandLine -like '*shirudo-lab*keepalive*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
}
if ($Command -match '^(up|status|target|operator|demo\d|selftest|stack|xtop)$') { Start-KeepAlive }
switch ($Command) {
  'up'         { wsl -d $D -- bash "$S/40-vm-up.sh" }
  'down'       { wsl -d $D -- bash "$S/90-vm-stop.sh"; Stop-KeepAlive }
  'down-clean' { wsl -d $D -- bash "$S/90-vm-stop.sh" clean; Stop-KeepAlive }
  'status'     { wsl -d $D -- bash "$S/on-target.sh" "$S/target/status.sh" }
  'operator'   { wsl -d $D --cd /home/lab/shirudo }
  'target'     { wsl -d $D -- bash "$S/on-target.sh" }
  'demo1'      { wsl -d $D -- bash "$S/51-demo-cycle-de-vie.sh" }
  'demo2'      { wsl -d $D -- bash "$S/52-demo-sandbox-apache.sh" }
  'demo3'      { wsl -d $D -- bash "$S/53-demo-limites.sh" }
  'selftest'   { wsl -d $D -- bash "$S/99-selftest.sh" }
  'stack'      { wsl -d $D -- bash "$S/60-stack-up.sh" }
  'demo4'      { Start-KeepAlive; wsl -d $D -- bash "$S/61-demo-backend.sh" }
  'demo5'      { Start-KeepAlive; wsl -d $D -- bash "$S/70-demo-observabilite.sh" $(if ($Option -eq 'keep') { '--keep' }) }
  'xtop'       { wsl -d $D -- bash "$S/63-xtop.sh" }
  'stack-down' { wsl -d $D -- bash "$S/62-stack-down.sh" }
  'stack-purge'{ wsl -d $D -- bash "$S/62-stack-down.sh" purge }
  default      { Get-Content $PSCommandPath -TotalCount 19 | Select-Object -Skip 1 }
}
