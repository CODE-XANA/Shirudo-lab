# Shirudo-lab

<a href="https://github.com/CODE-XANA/Shirudo-lab/raw/main/media/shirudo-court-4x5.mp4"><img src="media/apercu-video.png" width="420" alt="Vidéo : J'ai attaqué Shirudo, en root, dans un lab réel (1 min 46)"></a>

*Vidéo de 1 min 46 : cliquez sur l'image ([`media/shirudo-court-4x5.mp4`](media/shirudo-court-4x5.mp4)).*

Un lab complet, sur un poste Windows 11, pour **tester Shirudo** : le projet open source de Cisco (Isovalent) et OpenAI qui charge à chaud, dans le noyau Linux, des programmes eBPF **signés** (les *shields*) pour bloquer ou observer une attaque sans redémarrer ni patcher.

Le lab attaque Shirudo et le met à l'épreuve sur des vulnérabilités réelles : contournements en root, faille noyau, faille JVM, faille web, intrusion observée depuis le noyau. Il montre aussi ses limites.

> Projet personnel, **non affilié** à OpenAI, Cisco ou Isovalent. Shirudo est en **pré-version** : ses mainteneurs le déclarent non prêt pour la production. Le lab a été validé sur le commit [`ef358ff1`](https://github.com/shirudo-dev/shirudo/commit/ef358ff10296750c3e670bb6bf150639876622a7) de [shirudo-dev/shirudo](https://github.com/shirudo-dev/shirudo) ; `install.ps1` épingle ce commit.

---

## Sommaire
1. [Shirudo en une minute](#1-shirudo-en-une-minute)
2. [Architecture du lab](#2-architecture-du-lab)
3. [Prérequis](#3-prérequis)
4. [Installation](#4-installation)
5. [Utilisation](#5-utilisation)
6. [Les démos et leurs résultats](#6-les-démos-et-leurs-résultats)
7. [Limites constatées](#7-limites-constatées)
8. [Désinstallation](#8-désinstallation)

---

## 1. Shirudo en une minute

Shirudo protège des **serveurs Linux pas encore patchés**. Un *shield* (ou *upatch*) est un programme eBPF attaché aux **hooks LSM** du noyau, ces points de contrôle par lesquels passe chaque action sensible (exécuter, ouvrir un fichier, se connecter…). Le shield autorise, refuse (`EACCES`) ou enregistre.

| Rôle | Dans le lab | Ce qu'il fait |
|---|---|---|
| **Opérateur** | distro WSL `shirudo-lab`, utilisateur `lab`, dossier `~/shirudo` | détient la clé privée, compile et **signe** les shields (ML-DSA-87, post-quantique) |
| **Cible** | VM QEMU/KVM `quickstart` (Ubuntu 26.04, noyau `7.4` bpf-next, TPM logiciel) | **vérifie** les signatures, charge les shields, mesure tout dans le TPM |

Sur la cible, même **root** ne peut ni charger de BPF non signé, ni toucher aux objets de Shirudo. La racine de confiance est la clé de l'opérateur, pas root.

## 2. Architecture du lab

Rien n'est modifié sur le système existant : ni les autres distros WSL, ni `%USERPROFILE%\.wslconfig`. Tout est installé **dans une distro dédiée**.

```
Windows 11
└─ WSL2 (noyau Microsoft, inchangé)
   └─ shirudo-lab  (Ubuntu 24.04, disque : .\wsl\ dans le dépôt)   ← distro dédiée
      ├─ ~/shirudo              dépôt Shirudo + binaires compilés (opérateur)
      ├─ ~/.shirudo-private     clés privées de signature
      ├─ clang/LLVM 23, OpenSSL 3.5, QEMU, swtpm, podman (sert de "docker"), JDK, bun
      ├─ pile backend (conteneurs Podman, sur 127.0.0.1)                ← .\lab.ps1 stack
      │    ├─ registre OCI      :15444  (paquets + arbre signé)
      │    ├─ collecteur OTel   :14319  (keepalives signés par le TPM, télémétrie)
      │    └─ ClickHouse        :18124  (conformité, détections en SQL)
      └─ VM "quickstart" (QEMU + KVM imbriqué)  ← la CIBLE protégée par Shirudo
```

Pourquoi une VM : Shirudo exige un noyau **bpf-next** avec l'ABI « signed loader », un TPM 2.0 et une image système dm-verity. Ni le noyau WSL ni un noyau de distribution ne conviennent aujourd'hui.

## 3. Prérequis

| | Minimum |
|---|---|
| Système | Windows 11 x64 avec **WSL2 ≥ 2.4.4** (`wsl --update`) |
| Virtualisation | VT-x/AMD-V activé ; virtualisation imbriquée disponible dans WSL (`/dev/kvm`) |
| Mémoire | 16 Go conseillés (la VM cible utilise ~4 Go et 4 vCPU) |
| Disque | ~25 Go libres |
| Réseau | téléchargements : Ubuntu, noyau de test, toolchain, images de conteneurs |
| Durée d'installation | 1 à 2 h |

**Le chemin du dépôt ne doit pas contenir d'espace** (exemple : `C:\Labs\Shirudo-lab`).

## 4. Installation

```powershell
git clone https://github.com/CODE-XANA/Shirudo-lab C:\Labs\Shirudo-lab
cd C:\Labs\Shirudo-lab
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

`install.ps1` enchaîne, en sautant ce qui est déjà fait :
1. création de la distro `shirudo-lab` (disque dans `.\wsl\`) ;
2. utilisateur `lab`, systemd, `memlock`, clone de Shirudo au commit testé ;
3. `scripts/10-fetch-kernel.sh` : noyau bpf-next de test (SHA-256 vérifié) ;
4. `scripts/20-toolchain.sh` (root) : toolchain du CI officiel + QEMU, swtpm, podman ;
5. `scripts/30-build.sh` : compilation de Shirudo et image de la cible.

Puis :
```powershell
.\lab.ps1 stack     # pile backend + VM cible enrôlée (~3 min la première fois)
.\lab.ps1 demo1     # première démo
```

## 5. Utilisation

```powershell
.\lab.ps1 up          # démarre la VM cible (~35 s ; jetable, relancée proprement à chaque fois)
.\lab.ps1 status      # état de Shirudo sur la cible
.\lab.ps1 demo1       # cycle de vie d'un shield + attaques de root
.\lab.ps1 demo2       # Apache/PHP vulnérable : sans, puis avec le shield app-sandbox
.\lab.ps1 demo3       # limites du shield app-sandbox
.\lab.ps1 selftest    # rejoue les démos 1 à 3 et vérifie 15 résultats attendus
.\lab.ps1 operator    # shell opérateur (PATH, $KEYS, memlock configurés)
.\lab.ps1 target      # shell root sur la cible
.\lab.ps1 down        # arrête la VM

.\lab.ps1 stack       # pile backend (registre, collecteur, ClickHouse) + VM enrôlée
.\lab.ps1 demo4       # chaîne « production » : publication signée → synchro auto → conformité
.\lab.ps1 demo5       # observabilité : intrusion rejouée, détections MITRE depuis le noyau
.\lab.ps1 xtop        # console terminal du backend (q pour quitter)
.\lab.ps1 stack-down  # arrête les conteneurs (données gardées) ; stack-purge efface tout
```

- **Ordre** : la VM fait confiance à la CA de la pile au moment de sa création. `.\lab.ps1 stack` crée la pile puis la VM dans le bon ordre.
- **La VM reste allumée** grâce à une session WSL cachée (`shirudo-keepalive`) : WSL arrête une distro sans session ouverte. Pense à `.\lab.ps1 down` quand tu as fini.
- Après un redémarrage de Windows, relance `.\lab.ps1 stack` (les conteneurs ne redémarrent pas seuls). Les démos 4 et 5 le font d'elles-mêmes si besoin.

## 6. Les démos et leurs résultats

Tous les résultats ci-dessous ont été obtenus dans ce lab. Un exemple de sortie de la démo 5 est dans [`resultats-exemple/`](resultats-exemple/).

### Démo 1 : anti-falsification, root contre Shirudo
| Action (en **root** sur la cible) | Sortie obtenue |
|---|---|
| Copie du binaire de confiance hors de l'image dm-verity | `shirudo: image state: Permission denied` |
| Lire les objets de Shirudo dans bpffs | `cat: /run/shirudo/bpffs/tamper: Permission denied` |
| Charger un eBPF non signé | `bpf(BPF_PROG_LOAD) -> -1 Permission denied` |
| Charger un shield dont **1 octet** a été modifié | `signature verification failed: -129` |
| Charger puis décharger le shield **signé** | OK, chaque étape mesurée dans le TPM |

### Démo 2 : PHP2Shell (CVE-2026-109618/9), Apache en sandbox
`attack.php` **simule** le code d'un attaquant qui exécute du PHP dans le serveur (la vraie CVE n'est pas exploitée).

| Action de l'attaquant | Hook LSM | Sans shield | Avec `app-sandbox` |
|---|---|---|---|
| Déposer `shell.php`, renommer en `.php`, `mkdir d.php` | `inode_create`, `inode_rename`… | ok | **refused** |
| Exécuter une commande | `bprm_check_security` | ran | **did not run** |
| Se connecter à 1.1.1.1:80 | `socket_connect` | ok | **errno 13** |
| Root retire l'étiquette de sandbox d'apache2 | | | **refusé** |

Apache et PHP ne sont ni modifiés ni redémarrés. **La faille n'est pas corrigée** : le shield en limite les conséquences.

### Démo 3 : limites de la sandbox (mesurées)
| Constat | Détail |
|---|---|
| ✅ Un Apache déjà lancé est confiné aussi | |
| ⚠️ La faille reste ouverte | du PHP arbitraire tourne toujours (uid 33) |
| ⚠️ Lectures non filtrées | `/etc/passwd`, code source du site lisibles |
| ⚠️ Liste de refus par nom | `shell.php` refusé, mais **`shell.PHP`, `.phtml` et `.phar` passent** |
| ⚠️ Réseaux privés autorisés | 10.0.2.2 (réseau privé) et 127.0.0.1 autorisés par le shield ; seule 1.1.1.1 (Internet) est bloquée |
| ⚠️ Le label suit le fichier | une copie du binaire n'est pas en sandbox (seul root hors sandbox peut la faire) |

D'après la politique fournie (`upatches/app-sandbox/sandbox.toml`, non testé) : la liste réseau autorisée inclut aussi 169.254.0.0/16, donc le service de métadonnées cloud.

### Démo 4 : chaîne « production » avec la pile backend
Aucune commande n'est lancée à la main sur la cible : tout passe par l'arbre signé.

1. **Cible non protégée** : `SPLICE_OK` (Copy Fail), `write shell.php: ok`, `connect 1.1.1.1 port 80: ok`.
2. **Opérateur** : `tools/put-shields` compile, signe et pousse 3 shields dans le registre OCI.
3. **Déploiement** : opérations ajoutées à l'arbre signé ; la cible les récupère **seule en 19 s au maximum**, vérifie, charge, mesure dans le TPM.
4. **Cible protégée**, sans redémarrage : `SPLICE_BLOCKED`, `badDecoder: refused by the guard`, `write shell.php: refused`, `connect 1.1.1.1 port 80: errno 13`.
5. **Conformité** côté ClickHouse, puis **retrait** par opérations `delete` signées (cible déchargée en moins de 15 s).

À propos des deux autres failles :
- **Copy Fail (CVE-2026-31431)**, faille du noyau (AF_ALG) : un `splice()` zéro-copie peut faire réécrire le cache de pages d'un fichier protégé. La sonde du projet n'exploite pas la faille : `SPLICE_OK` signifie que **le chemin vulnérable est ouvert**, `SPLICE_BLOCKED` que le shield refuse le splice tout en laissant passer l'usage normal d'AF_ALG (hook `socket_sendmsg`).
- **java2shell (CVE-2026-114938)**, faille de la JVM (décodeur base64 AVX-512) : le shield injecte un agent Java signé qui rejette l'entrée forgée avant `Base64.decode0`. **Le JDK du lab n'était pas vulnérable** (sans shield, il refuse déjà l'entrée : `Last unit does not have enough valid bits`) : la démo valide la garde, pas l'exploit. L'agent ne protège que les JVM démarrées après le chargement.

### Démo 5 : observabilité runtime, une intrusion vue depuis le noyau
Le shield **kernel-obs** est déployé par l'arbre signé. `scripts/target/intrusion.sh` rejoue une intrusion de 20 s sous un utilisateur `webapp` compromis. Les tables du noyau sont exportées vers ClickHouse puis interrogées en SQL (`scripts/sql/`). Résultats dans `.\resultats\`.

| Technique MITRE ATT&CK | Ce que le noyau a enregistré | Table |
|---|---|---|
| T1033 Reconnaissance | `id`, `ps` par webapp | exec |
| T1552.005 Métadonnées cloud | curl vers 169.254.169.254:80 | watch |
| T1105 Téléchargement d'outil | `/usr/bin/curl` | exec |
| T1071 Canal de commande | DNS `example.org` | dns |
| T1548 Élévation de privilèges | sudo : uid 2002 → euid 0 | priv |
| T1003 Vol d'identifiants | lecture de `/etc/shadow`, `/root/.ssh/id_rsa` | file |
| T1053 / T1098 Persistance | `/etc/cron.d/sys-update`, `authorized_keys` | file |
| T1571 Port non standard | écoute sur 0.0.0.0:4444 | listen |
| T1611 Préparation d'évasion | `unshare -U` (user namespace) | priv |

Bilan du dernier passage : **15 détections, 10 techniques**, 103 enregistrements, délai entre l'événement et sa présence en base : **médiane 44 s, max 52 s**. Le volume brut varie d'un passage à l'autre ; les détections sont stables.

## 7. Limites constatées
- **Pré-version** : noyau bpf-next spécifique, TPM 2.0 et image dm-verity obligatoires.
- **Délai d'observation** (~44 s) : outil d'investigation, pas d'alerte temps réel. kernel-obs ne bloque rien.
- **Binaires multicall** : sur Ubuntu 26.04, `id`, `cat`, `ls`, `uname` partagent un inode ; kernel-obs les enregistre tous comme « id ».
- **Faux positifs de conformité** : chaque démarrage d'un gestionnaire systemd utilisateur ajoute **+6 `LoadNotLoader`** au compteur anti-falsification, et le nœud passe `unhealthy`.
- **Doc officielle** : `tree-ingest` doit être appelé avec `--tenant` (ici `acme`), sinon les contrôles affichent `publication unknown`.
- **Toute la sécurité repose sur la clé de l'opérateur** : qui la vole peut charger n'importe quoi en noyau.

## 8. Désinstallation

```powershell
.\lab.ps1 down
wsl --unregister shirudo-lab
Remove-Item -Recurse -Force C:\Labs\Shirudo-lab
```
Rien d'autre n'est installé sur Windows.

---

### Contenu du dépôt
| Chemin | Rôle |
|---|---|
| `install.ps1` | installation complète |
| `lab.ps1` | lanceur des démos (PowerShell) |
| `scripts/` | étapes d'installation, démos, pile backend (exécutés dans WSL) |
| `scripts/target/` | scripts exécutés sur la VM cible (attaques, intrusion, contrôles) |
| `scripts/sql/` | requêtes ClickHouse de la démo 5 (détections MITRE, statistiques, chronologie) |
| `resultats-exemple/` | sorties réelles de la démo 5 |
| `media/` | vidéo explicative ; `media/animation/short.html` est l'animation source, `render.py` la convertit en MP4 (Playwright + ffmpeg) |

Pour aller plus loin : la documentation de Shirudo (`~/shirudo/Documentation/`, ou https://docs.shirudo.dev) et le lab en ligne officiel https://labs.isovalent.com/#/lab/shirudo-getting-started.
