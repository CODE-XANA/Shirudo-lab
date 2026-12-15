<#
  Installation complete du lab Shirudo (Windows 11 + WSL2), sans toucher aux distros existantes.
  Usage (PowerShell, depuis le dossier du depot) :
    powershell -ExecutionPolicy Bypass -File .\install.ps1

  Etapes (reprise possible : chaque etape deja faite est sautee) :
    1. cree une distro WSL dediee "shirudo-lab" (Ubuntu 24.04), disque dans .\wsl\
    2. utilisateur "lab", systemd, memlock, clone de Shirudo au commit teste
    3. telecharge le noyau bpf-next de test (SHA-256 verifie)
    4. toolchain : clang/LLVM 23, OpenSSL 3.5, QEMU, swtpm, podman... (dans la distro uniquement)
    5. compile Shirudo et prepare la VM cible
  Duree : 1 a 2 h selon la connexion et le CPU. Espace disque : ~20 Go.
#>
param(
  [string]$ShirudoRef = 'ef358ff10296750c3e670bb6bf150639876622a7',
  [string]$Location = (Join-Path $PSScriptRoot 'wsl')
)
$ErrorActionPreference = 'Stop'
$D = 'shirudo-lab'

function Step($n, $t) { Write-Host "`n=== $n. $t ===" -ForegroundColor Cyan }
function Invoke-Lab([string]$User, [string]$Cmd) {
  wsl.exe -d $D -u $User -- bash -c $Cmd
  if ($LASTEXITCODE -ne 0) { throw "Echec (code $LASTEXITCODE) : $Cmd" }
}

# --- Verifications
if ($PSScriptRoot -match ' ') {
  throw "Le chemin du depot contient un espace ($PSScriptRoot). Clone-le par exemple dans C:\Labs\Shirudo-lab."
}
$S = '/mnt/' + $PSScriptRoot.Substring(0, 1).ToLower() + ($PSScriptRoot.Substring(2) -replace '\\', '/') + '/scripts'
wsl.exe --status *> $null
if ($LASTEXITCODE -ne 0) { throw "WSL2 n'est pas installe. Lance d'abord (en administrateur) : wsl --install --no-distribution, puis redemarre." }

# --- 1. Distro dediee
Step 1 "Distro WSL dediee $D"
$exists = (wsl.exe -l -q) -replace "`0", '' | Where-Object { $_.Trim() -eq $D }
if ($exists) {
  Write-Host "La distro $D existe deja : etape sautee."
} else {
  wsl.exe --install Ubuntu-24.04 --name $D --location $Location --no-launch --web-download
  if ($LASTEXITCODE -ne 0) { throw "Creation de la distro impossible (WSL 2.4.4 ou plus recent requis : wsl --update)." }
}

# --- 2. Utilisateur, systemd, depot Shirudo
Step 2 "Utilisateur lab, systemd et depot Shirudo ($($ShirudoRef.Substring(0,8)))"
$setup = @"
set -e
id lab >/dev/null 2>&1 || { getent group kvm >/dev/null || groupadd -r kvm; useradd -m -s /bin/bash -G sudo,kvm lab; }
echo 'lab ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/lab && chmod 440 /etc/sudoers.d/lab
printf '[user]\ndefault=lab\n[boot]\nsystemd=true\n' > /etc/wsl.conf
printf 'lab soft memlock unlimited\nlab hard memlock unlimited\n' > /etc/security/limits.d/shirudo.conf
apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq git ca-certificates curl make >/dev/null
[ -d /home/lab/shirudo/.git ] || sudo -u lab git clone -q https://github.com/shirudo-dev/shirudo /home/lab/shirudo
cd /home/lab/shirudo && sudo -u lab git fetch -q origin && sudo -u lab git checkout -q $ShirudoRef
echo "Shirudo : `$(git log -1 --format='%h %cd')"
"@
Invoke-Lab root ($setup -replace "`r", '')
wsl.exe --terminate $D | Out-Null   # active systemd et l'utilisateur par defaut
Invoke-Lab lab 'test -e /dev/kvm || { echo "ATTENTION : /dev/kvm absent, la VM sera tres lente (virtualisation imbriquee desactivee ?)"; }'

# --- 3 a 5. Noyau, toolchain, compilation
Step 3 "Noyau bpf-next de test"
Invoke-Lab lab "bash $S/10-fetch-kernel.sh"
Step 4 "Toolchain (root, dans la distro uniquement)"
Invoke-Lab root "bash $S/20-toolchain.sh"
Step 5 "Compilation de Shirudo et image de la cible"
Invoke-Lab lab "bash $S/30-build.sh"

Write-Host "`nInstallation terminee." -ForegroundColor Green
Write-Host "Suite :  .\lab.ps1 stack   (pile backend + VM cible, ~3 min la premiere fois)"
Write-Host "         .\lab.ps1 demo1   puis demo2 ... demo5  (voir README.md)"
