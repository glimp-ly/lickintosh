# AGENTS.md

Consignes pour les agents de code (et utile à tout contributeur) travaillant sur lickintosh : un shell inspiré de macOS Tahoe pour Hyprland 0.57, écrit en QML avec Quickshell. Licence : GPL-3.0-or-later.

## Git
- Travaille sur la branche `dev`. Ne pousse jamais sur `main` : seul le mainteneur y fusionne `dev`.
- Exception : tout ce qui touche à `plugin/` se fait sur `liquidglass-recherche`, jamais sur `dev`.
- Avant de pousser : `git pull --rebase origin dev`.
- Les commits sont faits sous l'identité du mainteneur.
- `ci-status.md` est mis à jour par la CI (commits `[skip ci]`) : ne le modifie pas à la main.

## Structure
- `src/` : tout ce que Quickshell charge (`qs -p src`) ; les chemins du code QML (`Quickshell.shellDir + "/assets/…"`) sont relatifs à ce dossier.
  - `src/shell.qml`, `src/settings.qml`, `src/installer.qml` : points d'entrée.
  - `src/ui/` : interface (barre, dock, bureau, verrouillage, réglages, widgets, installateur).
  - `src/components/` : composants réutilisables, dont `src/components/glass/` (pipeline du verre).
  - `src/services/` : singletons et états partagés (`ShellConfig`, `Theme`, `I18n`, `ShellMotion`, `WidgetState`, `GlassSceneStatus`…).
  - `src/assets/` : icônes, polices, shaders, traductions (`src/assets/i18n/{fr,en,es}.json`), configuration Hyprland en Lua (`src/assets/config/hypr/hyprlua/`).
  - `src/tools/` : scripts d'appoint, `src/tools/lickintosh-start` (lanceur), `src/tools/setup-i18n.txt` (traductions de `setup.fish`).
- `plugin/` : plugin Hyprland qui exporte la scène rendue aux clients, avec son protocole (`plugin/capture/protocol/`), des clients d'exemple (`plugin/capture/client/`), son module QML `Lickintosh.Capture` (`plugin/capture/qml/`) et sa doc (`plugin/capture/README.md`). Il reste générique : aucune logique propre à Lickintosh dans `plugin/`.
- Racine : `setup.fish`, `setup.sh`, `README*.md`, `.github/`.

## Règles de code
- Les singletons QML qui utilisent `Timer` ont besoin de `import QtQuick`.
- Les animations utilisent `ShellMotion` (`spatial()`, `fade()`, `spatialCurve`, `effectsCurve`) : pas de durées ni de courbes en dur.
- Aucun chemin, nom d'utilisateur, thème de curseur ou d'icônes écrit en dur : passe par `ShellConfig` ou l'environnement.
- Ajoute les clés de traduction dans les trois fichiers `src/assets/i18n/*.json` ; les clés sont les textes français.
- Ne modifie pas les fichiers fournis par l'utilisateur (fonds d'écran, images) et ne place pas de ressources à sa place dans le dépôt.

## `setup.fish`
- Écrit pour fish : pas de syntaxe bash. Évite les globs sans correspondance (utilise `find`), utilise `string match -q -- (cmd)` plutôt que `test (cmd) = x`.
- Les réponses invalides de l'utilisateur ne doivent pas bloquer l'installeur : repasse à l'étape suivante.
- Tout nouveau message passe par le catalogue `src/tools/setup-i18n.txt` (fr/en/es, colonne de fin `||END`).
- L'installeur doit pouvoir tout désinstaller : ce qu'il crée, il sait le retirer ou le restaurer.
- Vérifie avec `fish -n setup.fish`.

## Verre (Liquid Glass)
- Chaîne : `LiquidGlassBackdrop` (fond d'écran, capture du bureau et des fenêtres) → flou → `TahoeGlass` / `SplitGlass`.
- Après toute modification d'un shader (`src/assets/shaders/**`), recompile avec `src/tools/liquid-glass/build-shaders.sh` (outil `qsb`) et commite les `.qsb`. Un nouvel uniform s'ajoute à la fin du bloc `std140`.
- Verre d'eau : `WaterField` (simulation d'ondes dans une `ShaderEffectSource` récursive RGBA16F) et `WaterGlass` (shader `assets/shaders/watergl/`) remplacent `TahoeGlass` via `GlassSurface` quand `glass.waterStyle` est défini. Les blocs `buf` des shaders vertex et fragment doivent déclarer les mêmes membres, sinon l'édition de liens GLSL échoue.
- Le code d'origine MacTahoe Liquid KDE (GPL-3.0) est repris dans `TahoeGlass` et `SplitLiquidGlass` : garde les mentions de `THIRD_PARTY_LICENSES/`.
- La capture ne doit jamais montrer le fond d'écran seul quand des fenêtres ou des widgets sont présents : conserve la dernière image capturée (voir `CaptureGate`).

## Plugin (`plugin/`)
- Le plugin est lié à la version de Hyprland (ABI) : il se recompile après chaque mise à jour du compositeur (`setup.fish` le fait).
- Les journaux du plugin n'apparaissent que si `debug:disable_logs = false`.
