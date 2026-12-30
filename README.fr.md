<div align="center">

**🇬🇧 [English](README.md)** · **🇫🇷 Français**

# 【 lickintosh 】

**Une interface de bureau inspirée de macOS Tahoe pour Hyprland, écrite avec [Quickshell](https://quickshell.org).**

![Dernier commit](https://img.shields.io/github/last-commit/kelian-4/lickintosh/dev?style=for-the-badge&labelColor=1e1e2e)
![Version](https://img.shields.io/github/v/tag/kelian-4/lickintosh?include_prereleases&style=for-the-badge&labelColor=1e1e2e&label=version)
![Étoiles](https://img.shields.io/github/stars/kelian-4/lickintosh?style=for-the-badge&labelColor=1e1e2e)
![Taille du dépôt](https://img.shields.io/github/repo-size/kelian-4/lickintosh?style=for-the-badge&labelColor=1e1e2e)

[Fonctionnalités](#-fonctionnalités-) · [Installation](#-installation-) · [Raccourcis](#-raccourcis-clavier-) · [Configuration](#-configuration-) · [Contribuer](#-bugs-et-contributions-) · [FAQ](#-faq-) · [Remerciements](#-remerciements-et-licences-)

</div>

<img width="1366" height="768" alt="2026-11-15_13:12:24" src="https://github.com/user-attachments/assets/bba9e432-9503-44a3-b68d-7e639a09ac38" />








## • ce que contient ce dépôt •

- **Le shell** (`src/`) : le bureau Quickshell (barre de menu, dock, Centre de contrôle, écran de verrouillage, réglages), écrit en QML.
- **Le plugin** (`plugin/`) : un plugin Hyprland, utilisable seul, qui donne aux clients l'image de ce qui est derrière leurs fenêtres. Le shell s'en sert pour ses effets de verre et d'eau ; sa documentation, son protocole et une démo de shaders de verre d'eau sont dans `plugin/capture/README.md`.
- **Les barres de titre** (`plugin/bars/`) : boutons façon macOS et barre à la couleur de la fenêtre. Ce plugin est basé sur [hyprbars](https://github.com/hyprwm/hyprland-plugins) de Vaxry (BSD-3).

## • fonctionnalités •

<details>
<summary>Afficher / masquer</summary>

**Barre supérieure**
- **Menu Apple** : À propos, Réglages Système, App Store (ouvre la page des paquets officiels de ta distribution), Éléments récents, Forcer à quitter, Suspendre, Redémarrer, Éteindre, Se déconnecter, Verrouiller.
- **Menu global** : le menu de l'application active, avec des modèles par type d'application (navigateur, gestionnaire de fichiers, IDE, messagerie, lecteur multimédia, design, etc.).

<img width="344" height="436" alt="2026-11-15_13:15:11" src="https://github.com/user-attachments/assets/8964d9f3-2cb7-4f15-9c22-a10ec5304ab1" />

- **Zone d'état** : Wi-Fi, Bluetooth, volume, batterie, Spotlight, assistant IA, Centre de contrôle, centre de notifications, zone de notification (tray), horloge.

- **Notch** : une pastille qui s'étend pour les notifications et les contenus en cours. Elle respecte le mode Concentration et peut être désactivée dans les réglages.

**Dock**
- **Applications** : épinglées, avec indicateurs d'applications ouvertes, corbeille et grossissement au survol.
- **Réglages** : taille des icônes, échelle du dock, débordement et teinte des icônes.


<p align="center"><img src="src/assets/readme/dock.gif" width="800" alt="Dock"></p>


**Bureau**
- **Icônes de fichiers** : grille, sélection multiple, déplacement avec permutation animée.
- **Widgets** : batterie, Bluetooth, calendrier, horloge analogique et numérique, horloge mondiale, Concentration, image, média, notes, citation, chronomètre, tâches, minuteur, volume, météo. Trois thèmes : verre, clair et sombre.
- **Fond d'écran** : images fixes, une image distincte pour le mode sombre et fonds vidéo en boucle (nécessite le module Qt `QtMultimedia` ; en pause en mode jeu).

**Centre de contrôle**
- **Contrôles modifiables** : Wi-Fi, lecture en cours, Bluetooth, KDE Connect, Concentration, capture d'écran, partage d'écran, luminosité, son, mode sombre, calculatrice, mode jeu, minuteur, alarme, chronomètre, maintien en éveil, Night Shift (nécessite `hyprsunset`).
<img width="308" height="509" alt="2026-11-15_13:16:52" src="https://github.com/user-attachments/assets/66731d92-1944-42ce-816a-512671c8297e" />

**Spotlight**
- **Sources** : applications, fichiers (dont les fichiers récents), actions système, calculatrice, historique du presse-papiers (texte et images).
- **Réglages** : chaque source s'active ou se désactive, avec des préfixes pour cibler un mode.


<p align="center"><img src="src/assets/readme/spotlight.gif" width="800" alt="Spotlight"></p>


**Écran de verrouillage**
- **Authentification** par PAM, styles d'horloge, lecteur multimédia et notifications.
- **Verrouillage au démarrage** : l'écran de verrouillage s'affiche avant l'interface.
- **`hypridle`** : verrouillage, extinction de l'écran, mise en veille.

<img width="1366" height="768" alt="1" src="https://github.com/user-attachments/assets/6c98b03f-9987-4055-88e4-af598535ca06" />

**Verre**
- **Plugin Hyprland** (`plugin/`) : donne au shell l'image de ce qui se trouve derrière ses fenêtres pour un verre plus fidèle. Il est installé et chargé automatiquement avec le shell, et reste utilisable seul dans tes propres projets (`plugin/capture/README.md`).
- **Barres de titre** : installées par défaut, basées sur [hyprbars](https://github.com/hyprwm/hyprland-plugins). Réglages → Apparence pour les désactiver ou mettre les boutons à droite.
- **Verre d'eau** : une vraie surface d'eau simulée sur le verre (Réglages → Apparence) : Calme, Pluie, Cascade, Tourbillon et Lagon. Les vagues réagissent au pointeur.
- **Repli** : sans le plugin, le shell utilise une capture classique et te le signale par une notification.

**Autres**
- **Affichages à l'écran** pour le volume et la luminosité, popups de notifications et de batterie.
- **Assistant IA** avec quatre fournisseurs : Anthropic, OpenAI, Google (Gemini) et Ollama (local).
- **Photo de profil** : lue depuis `~/.face` (ou `~/.face.icon`) et affichée dans le notch, l'écran de verrouillage et les réglages.
- **Application de réglages** : compte, IA, apparence, batterie, Bluetooth, Centre de contrôle, Dock, général, écran de verrouillage, moniteurs, Spotlight, barre supérieure, fond d'écran, Wi-Fi.
<img width="362" height="228" alt="2026-11-06_13:00:26" src="https://github.com/user-attachments/assets/69bf0564-28a9-490e-a93e-dcb4d8228b9d" />

</details>

## • prérequis •

<details>
<summary>Afficher / masquer</summary>

| Élément | Détail |
|---|---|
| **Hyprland** | 0.57 ou plus (la configuration fournie utilise la configuration Lua) |
| **Quickshell** | 0.3 ou plus, avec les modules Qt 6 `QtGraphs`, `QtQuick.VectorImage`, `QtDeclarative` et `QtWayland` |
| **Outils** | Python 3 (calculatrice du terminal), ImageMagick, `brightnessctl`, `playerctl`, `wl-clipboard`, `grim`, `slurp`, `hyprpicker`, `jq`, `curl`, `xdg-utils`, `xdg-user-dirs`, PipeWire (`pw-dump`), WirePlumber (`wpctl`), NetworkManager (`nmcli`) |
| **Services** | NetworkManager, BlueZ, UPower, power-profiles-daemon |
| **Plugin du verre** | `hyprpm`, `cmake`, `meson`, `ninja`, `git` et un compilateur C++, installés automatiquement par l'installateur (Arch, Debian, Fedora) |
| **Configuration Hyprland fournie** | `hypridle`, `cliphist`, `hyprpolkitagent`, et les programmes de `src/assets/config/hypr/hyprlua/programs.lua` (terminal, gestionnaire de fichiers, navigateur, éditeur de code, lecteur multimédia) que tu peux remplacer par les tiens |

</details>

## • installation •

<details>
<summary>Afficher / masquer</summary>

```sh
git clone https://github.com/kelian-4/lickintosh.git
cd lickintosh
./setup.sh
```

L'installeur est écrit pour fish. `./setup.sh` fonctionne depuis n'importe quel shell : si fish manque, il propose de l'installer avec ton gestionnaire de paquets, puis lance `setup.fish` avec les mêmes options. Si fish est déjà installé, tu peux lancer `./setup.fish` directement. Ne le lance pas en root : il demande `sudo` (ou `doas`) lui-même quand il en a besoin.

| Option | Effet |
|---|---|
| `--skip-deps` | Ne vérifie ni n'installe les dépendances |
| `--no-launch` | N'essaie pas de lancer le shell à la fin |
| `--no-hypr` | Garde ta configuration Hyprland (le plugin est installé quand même) |
| `--plugin-hyprpm` / `--plugin-local` | Compile le plugin uniquement avec hyprpm, ou uniquement en local (demandé si aucun n'est donné) |
| `--reinstall` | Réinstalle complètement, même si la version est déjà à jour |
| `--cli` | Déroulé en terminal au lieu de l'installateur graphique |
| `--doctor` | Vérifie toute l'installation (session, Hyprland, modules Quickshell, outils, services, fichiers installés, erreurs récentes) et explique chaque problème |
| `--uninstall` | Retire le shell après une sauvegarde (tes réglages, polices, icônes et curseur sont conservés sauf si tu le demandes) |

Si Quickshell tourne déjà, l'installateur le relance à la fin. L'installateur te demande avant de remplacer ta configuration Hyprland.

Le plugin du verre s'installe sans question, par `hyprpm` quand c'est possible, sinon par une compilation locale. Il est rechargé à chaque lancement du shell ; après une mise à jour de Hyprland, utilise l'installateur → Outils → Recompiler le plugin.

> [!TIP]
> **Mise à jour** : `git pull` puis relance `./setup.fish`, `./setup.fish` ouvre maintenant l'installateur graphique (installation, dépendances, mise à jour, diagnostic, désinstallation) ; ajoute `--cli` pour le déroulé en terminal. Il est aussi dans le menu Apple et dans Réglages → Général → Mises à jour logicielles.

> [!NOTE]
> Le shell est lancé par `src/tools/lickintosh-start` : il attend Hyprland, ne démarre jamais une deuxième copie, relance le shell après un plantage et, après plusieurs plantages rapides, essaie des réglages graphiques plus simples. Le journal est dans `~/.local/state/lickintosh/shell.log`. Tes propres variables d'environnement vont dans `~/.config/lickintosh/env`.

</details>

## • raccourcis clavier •

<details>
<summary>Afficher / masquer</summary>

Le modificateur principal est `SUPER`.

| Raccourci | Action |
|---|---|
| `SUPER + Espace` | Spotlight |
| `CTRL + SUPER + Q` | Verrouiller l'écran |
| `SUPER + T` | Terminal |
| `SUPER + D` | Gestionnaire de fichiers |
| `SUPER + B` | Navigateur |
| `SUPER + C` | Éditeur de code |
| `SUPER + M` | Lecteur multimédia |
| `SUPER + Q` | Fermer la fenêtre |
| `SUPER + F` | Plein écran |
| `SUPER + H` | Afficher le bureau |
| `ALT + SUPER + 8` / `=` / `-` | Loupe |
| `CTRL + SUPER + Haut` | Mission Control (trois doigts vers le haut) |
| `CTRL + SUPER + Bas` | Toutes les fenêtres |
| `CTRL + SUPER + S` | Stage Manager |
| `SUPER + V` | Fenêtre flottante |
| `ALT + Tab` / `ALT + SHIFT + Tab` | Sélecteur d'applications (maintiens ALT, tape Tab pour défiler, relâche ALT pour basculer) |
| `SUPER + Tab` / `SUPER + SHIFT + Tab` | Fenêtre suivante / précédente |
| `SUPER + flèches` | Changer le focus |
| `SUPER + SHIFT + flèches` | Déplacer la fenêtre |
| `SUPER + ALT + flèches` | Redimensionner la fenêtre |
| `SUPER + 1` à `0` | Aller à l'espace de travail 1 à 10 |
| `SUPER + SHIFT + 1` à `0` | Envoyer la fenêtre à l'espace de travail |
| `CTRL + SUPER + gauche` / `droite` | Espace de travail précédent / suivant |
| `SUPER + S` | Espace de travail spécial |
| `SUPER + Impr` | Capture d'une zone, enregistrée dans `~/Pictures/Screenshots` et copiée |
| `SUPER + SHIFT + Impr` | Capture d'une zone, copiée seulement |
| `ALT + SUPER + Échap` | Tuer une fenêtre (`hyprctl kill`) |

Un script peut afficher une activité en direct dans la notch : `qs -c lickintosh ipc call activity set <id> <titre> <pourcentage>`, puis `... activity done <id>`.

</details>

## • configuration •

<details>
<summary>Afficher / masquer</summary>

Presque tout se règle dans l'application **Réglages**, ouverte depuis le menu Apple (« Réglages Système… ») ou le dock. Les valeurs sont enregistrées par le shell dans son fichier de configuration.

<p align="center">
<img width="49%" alt="Réglages" src="https://github.com/user-attachments/assets/657b6060-fc4f-4797-9326-94cabac4d5cf" />
<img width="49%" alt="Réglages" src="https://github.com/user-attachments/assets/ae88562b-6be1-4818-a47e-15a2a8c40081" />
</p>

</details>

## • structure du dépôt •

<details>
<summary>Afficher / masquer</summary>

| Dossier | Contenu |
|---|---|
| `src/` | Tout ce que Quickshell charge (`qs -p src`) : `shell.qml`, `settings.qml`, `installer.qml` et les dossiers ci-dessous |
| `src/ui/` | Interface : barre, dock, bureau, verrouillage, OSD, réglages, widgets |
| `src/components/` | Composants réutilisables (boutons, curseurs, verre, etc.) |
| `src/services/` | Services et états partagés (réseau, Bluetooth, thème, configuration, langue, etc.) |
| `src/assets/` | Icônes, polices, curseur, fonds d'écran, shaders, traductions (`src/assets/i18n`) et configuration Hyprland |
| `src/tools/` | Scripts d'appoint (historique de batterie, énergie, calculatrice, vignettes, shaders Liquid Glass) |
| `plugin/` | Deux plugins Hyprland : barres de titre (`plugin/bars/`) et, dans `plugin/capture/`, celui qui exporte la scène rendue aux clients (utilisé par le verre), son protocole, ses clients d'exemple et son module QML (`plugin/capture/README.md`) |
| `setup.fish` | Script d'installation |
| `setup.sh` | Lanceur POSIX : installe fish si besoin, puis lance `setup.fish` |

Les shaders Liquid Glass se recompilent avec `src/tools/liquid-glass/build-shaders.sh`.

</details>

## • bugs et contributions •

Lickintosh est jeune et la 1.2 est une bêta : si quelque chose casse, ouvre une [issue](https://github.com/kelian-4/lickintosh/issues) avec ta distribution, la sortie de `./setup.fish --doctor` et le fichier `~/.local/state/lickintosh/shell.log`. Les pull requests (code, traductions, correction de la documentation) sont les bienvenues ; voir `CONTRIBUTING.md`.

## • faq •

<details>
<summary>Afficher / masquer</summary>

### Comment changer la langue ?
La langue du système est détectée au lancement (français, anglais ou espagnol, anglais par défaut). Pour la forcer : **Réglages › Général › Langue et région**.

### Pourquoi les fenêtres n'ont-elles pas le style macOS Tahoe ?
Je travaille encore sur des thèmes pour les fenêtres.

### Ma distribution n'est pas Arch, Debian ou Fedora, que faire ?
Seules ces familles bénéficient de l'installation automatique des dépendances. Sur les autres, installe les paquets de la section [prérequis](#-prérequis-) à la main, puis lance `./setup.fish --skip-deps`.
Tu peux aussi procéder manuellement ou, mieux, contribuer au script.

### Quickshell est introuvable dans mes dépôts
Il n'est pas présent dans toutes les versions d'Arch, Debian et Fedora : le script l'indique et propose le dépôt tiers adapté.

### Certains textes ne sont pas traduits
Les traductions anglaise et espagnole sont récentes et peuvent contenir des erreurs. Certains textes restent en français : messages de l'assistant IA et du script d'installation. Ouvre une issue pour les signaler, ou, mieux, contribue à la traduction du projet.

</details>

## • remerciements et licences •

<details>
<summary>Afficher / masquer</summary>

- **Liquid Glass** : [OverShifted/LiquidGlass](https://github.com/OverShifted/LiquidGlass) (MIT) et MacTahoe Liquid KDE (GPL-3.0) ont servi de base d'étude pour l'effet. Les shaders ont été modifiés et améliorés, et le système de capture est le nôtre. Licences : `THIRD_PARTY_LICENSES/LiquidGlass-MIT.txt` et `THIRD_PARTY_LICENSES/MacTahoeLiquidKDE-GPL-3.0.txt`.
- **MacShell** : le widget de musique et l'installateur graphique sont adaptés de [0-ss/MacShell](https://github.com/0-ss/MacShell) (MIT). Licence : `THIRD_PARTY_LICENSES/MacShell-MIT.txt`.
- **hymission** : Mission Control, Spaces et Stage Manager viennent de [gfhdhytghd/hymission](https://github.com/gfhdhytghd/hymission) (GPL-3.0), figé sur une révision et compilé par `setup.fish`.
- **Icônes** : thème [MacTahoe-icon-theme](https://github.com/vinceliuice/MacTahoe-icon-theme) de vinceliuice, variante « bold ».
- **Polices SF, curseur et fonds d'écran** : fournis dans `src/assets/`. Leurs droits appartiennent à leurs auteurs respectifs (les polices San Francisco sont des ressources d'Apple).

lickintosh est un projet indépendant, sans lien avec Apple. macOS et Tahoe sont des marques d'Apple Inc.

</details>

## • licence •

lickintosh est un logiciel libre, publié sous [licence publique générale GNU v3.0 ou ultérieure](LICENSE) (`GPL-3.0-or-later`). Le texte complet est dans le fichier `LICENSE`. Les composants tiers conservent leurs propres licences, listées dans `THIRD_PARTY_LICENSES/`.

[Des conditions additionnelles](LICENSE-ADDITIONAL-TERMS) au titre de l'article 7 s'appliquent. Based on lickintosh by kelian-4 and contributors: https://github.com/kelian-4/lickintosh

---

<div align="center">

### ⭐ Historique des étoiles

<a href="https://star-history.com/#kelian-4/lickintosh&Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=kelian-4/lickintosh&type=Date&theme=dark" />
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=kelian-4/lickintosh&type=Date" />
    <img alt="Historique des étoiles" src="https://api.star-history.com/svg?repos=kelian-4/lickintosh&type=Date" width="600" />
  </picture>
</a>

</div>
