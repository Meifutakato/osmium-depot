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

Gratuit à utiliser, lecture permise ; ni revente, ni redistribution sans accord ([LICENCE](LICENCE)).

## Mise en route (fabrication)

1. Sur OsmiumOS, sans root : `bash outils/regler-github.sh` crée la clé et enregistre le secret `DEPOT_CLE_PRIVEE` et la variable `DEPOT_EMPREINTE`
2. `bash outils/acces-code.sh` donne à la fabrication un accès en lecture seule au code privé
3. Copier `~/osmium-cle` sur une clé USB rangée à part, puis effacer `cle-privee.asc` du PC
4. Actions › **Paquets** › Run workflow

## Mises à jour

Chaque nuit, les outils modifiés dans `osmiumos` (branche `main`) sont compilés, testés, signés et publiés.
Si un test échoue, rien n'est publié. Pour ne pas attendre : Actions › **Paquets** › Run workflow.

## Ajouter un outil

Copier un dossier de `paquets/`, changer `pkgname`, `pkgdesc`, `depends`, et ajouter ses fichiers dans `package()`.
La version se calcule seule : version de `Cargo.toml` + nombre de modifications du module.
