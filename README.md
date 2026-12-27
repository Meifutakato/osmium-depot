# osmium-depot

Dépôt pacman d'OsmiumOS : paquets compilés et signés.

Ce dépôt est public. Il ne contient que les recettes et les paquets : ni le code des outils, ni clé, ni jeton.

**État : premiers paquets publiés (release `paquets`), encore à l'essai.**

Clé de signature : `AE312E54108CB19ED50129D927D864FC5AEE4A01`

| Dossier | Rôle |
|---|---|
| `paquets/` | une recette (`PKGBUILD`) par outil |
| `outils/fabriquer.sh` | compile les paquets |
| `outils/signer.sh` | les signe et met à jour la liste du dépôt |
| `outils/creer-cle.sh` | crée la clé de signature (une seule fois, sur ton PC) |
| `outils/regler-github.sh` | crée la clé et l'enregistre dans GitHub, sans copier-coller |
| `outils/acces-code.sh` | accès en lecture seule au code privé, sans copier-coller |
| `essais/essai.sh` | essai complet dans un Arch Linux jetable |

## Installer OsmiumOS sur un Arch Linux

```
curl -fLO https://raw.githubusercontent.com/Meifutakato/osmium-depot/main/installer.sh
less installer.sh          # lis-le avant de le lancer
sudo bash installer.sh
```

Il ajoute le dépôt signé, installe le paquet `osmiumos`, puis met en place le bureau de ton compte. Tes fichiers remplacés
sont gardés ; `sudo osmiumos desactiver` les remet. **Encore à l'essai : pas sur un PC dont tu as besoin.**

## Licence

- **OsmiumOS et ses outils** : logiciel libre, [GPL-3.0](LICENCE).
- **Osmium Defender** (`osmium-defender`, `osmium-gardien`, `osmium-cloison`, `osmium-rempart`, `osmium-usb`, `osmium-agents`) :
  gratuit à utiliser, mais protégé, ni revente ni redistribution sans accord ([LICENCE-DEFENDER](LICENCE-DEFENDER)).
- Les éléments d'autres auteurs gardent leur licence, jointe à leur paquet.

## Mise en route (fabrication)

1. Sur OsmiumOS, sans root : `bash outils/regler-github.sh` crée la clé et enregistre le secret `DEPOT_CLE_PRIVEE` et la variable `DEPOT_EMPREINTE`
2. `bash outils/acces-code.sh` donne à la fabrication un accès en lecture seule au code privé
3. Copier `~/osmium-cle` sur une clé USB rangée à part, puis effacer `cle-privee.asc` du PC
4. Actions › **Paquets** › Run workflow

## Deux canaux

| Canal | Release | Pour qui |
|---|---|---|
| **stable** | `paquets` | tout le monde, par défaut |
| **essai** | `essai` | les nouveautés en avance |

1. Chaque nuit, les outils modifiés dans `osmiumos` (branche `main`) sont compilés, testés, signés et publiés dans **essai**.
2. Le lot complet est installé dans un vrai Arch démarré : sur un PC neuf, puis sur un PC stable qui se met à jour.
3. S'il passe, il attend 3 jours, puis ses fichiers, exactement les mêmes, passent dans **stable**. S'il échoue, il n'y va jamais.

**Paquets d'Arch.** Chaque nuit, le lot est essayé avec Arch à une date précise. Quand le lot passe dans stable, cette date passe
avec lui (`arch.txt`, signé) : les PC sur stable reçoivent exactement les versions essayées, soit 3 à 4 jours de retard sur Arch. La liste
vient des archives d'Arch, les paquets des miroirs habituels. Canal essai : Arch en direct. Une faille grave : choix `maintenant`
ci-dessous. Si le projet s'arrête plus de 21 jours, les PC repassent seuls à Arch en direct. S'en passer : `arch=direct` dans `/etc/osmium-maj.conf`.

Changer de canal : Paramètres › Mises à jour, ou `sudo osmium-maj canal essai` / `stable`.

À la main : Actions › **Paquets** › Run workflow, choix « stable » : `maintenant` (correction urgente), `pause` (un problème est
signalé), `reprendre`.

## Ajouter un outil

Copier un dossier de `paquets/`, changer `pkgname`, `pkgdesc`, `depends`, et ajouter ses fichiers dans `package()`.
La version se calcule seule : version de `Cargo.toml` + nombre de modifications du module.
