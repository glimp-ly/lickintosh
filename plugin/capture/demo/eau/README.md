# Poséidon

Les shaders de l'effet « verre d'eau » ne dépendent pas du shell Lickintosh mais du plugin `lickintosh_capture_v1` : ce sont de simples fichiers GLSL que n'importe quel client du plugin (Qt 6 / Quickshell) peut charger dans un `ShaderEffect`. Ils ont besoin de trois textures : la scène et le flou, fournis par le plugin (voir `../../docs/CLIENT.md`), et la carte de hauteur de l'eau, calculée par `WaterSim`.

## Fichiers

Les shaders sont dans `shaders/` (copie autonome, sans le reste du shell). Pour ne récupérer que ce dossier :

```fish
git clone --depth 1 --filter=blob:none --sparse https://github.com/kelian-4/lickintosh
cd lickintosh; and git sparse-checkout set plugin/capture/demo/eau
```

Les `.qsb` sont déjà compilés. Pour les recompiler après modification (Qt 6 ≥ 6.5, `qsb` de Qt) :

```fish
for f in WaterGlass.frag WaterGlass.vert WaterSim.frag WaterSim.vert
    qsb --qt6 --glsl "100 es,120,150,300 es,320 es,440" --hlsl 50 --msl 12 -o shaders/$f.qsb shaders/$f
end
```

Les blocs `buf` du `.vert` et du `.frag` d'une même paire doivent rester identiques.

## Simulation de l'eau (`WaterSim`)

Équation d'onde sur une texture récursive (`ShaderEffectSource`, `RGBA16F`, `recursive: true`) lue dans `prevState` (binding 1). À faire avancer à pas fixe de 1/60 s.

| Uniform | Type | Rôle |
|---|---|---|
| `drop0..drop3` | vec4 | Gouttes de ce pas : `x, y` (0..1), `z` rayon (fraction de la hauteur), `w` force signée |
| `texel` | vec2 | `1 / taille de la simulation` (ex. 640 px de large) |
| `flow` | vec2 | Dérive constante, `(0, 0)` pour aucune |
| `aspect` | float | Largeur / hauteur de l'écran |
| `damping` | float | Amortissement, `0.985` conseillé |
| `advance` | float | Compteur à incrémenter à chaque pas pour forcer le rendu |

## Verre (`WaterGlass`)

Textures : `sceneTex` (binding 1, scène nette), `blurTex` (binding 2, scène floue), `heightTex` (binding 3, sortie de `WaterSim`).

Uniforms principaux :

| Uniform | Rôle |
|---|---|
| `cornerRadius` (vec4) | Rayons des coins en pixels |
| `blurSize` / `backgroundSize` / `screenOrigin` | Taille de l'élément, de l'écran et position de l'élément à l'écran, en pixels |
| `simTexel` | `1 / taille de la simulation` |
| `time` | Temps en secondes |
| `swell, causticGain, tintMode, streak, fallSpeed, vortexAmount, spin, waveGain` | Réglages du style (voir ci-dessous) |
| `vortex` (vec4) | `x, y` centre du tourbillon et `z` rayon, en pixels écran |
| `shapeMode`, `bar`, `barRadius`, `bud0..3` | `0` : rectangle arrondi ; `1` : forme fendue (barre + 4 bulles) |

Réglages des cinq styles :

| Style | swell | causticGain | tintMode | streak | fallSpeed | vortexAmount | spin |
|---|---|---|---|---|---|---|---|
| Calme | 0.45 | 0 | 0 | 0 | 0 | 0 | 0 |
| Pluie | 0.3 | 1 | 0 | 0 | 0 | 0 | 0 |
| Cascade | 0.25 | 0 | 0 | 1 | 0.9 | 0 | 0 |
| Tourbillon | 0.2 | 0.5 | 0 | 0 | 0 | 1 | 1 |
| Lagon | 0.8 | 2.5 | 2 | 0 | 0 | 0 | 0 |

Pluie, cascade et sillage de la souris ne sont pas dans le shader : ils injectent des gouttes dans `WaterSim` (voir `src/components/glass/WaterField.qml`).

## Intégration QML minimale

```qml
ShaderEffect {
    property variant sceneTex: scene
    property variant blurTex: blurred
    property variant heightTex: heightSource
    property vector4d cornerRadius: Qt.vector4d(24, 24, 24, 24)
    property vector2d blurSize: Qt.vector2d(width, height)
    property vector2d backgroundSize: Qt.vector2d(screenW, screenH)
    property vector2d screenOrigin: Qt.vector2d(x, y)
    property vector2d simTexel: Qt.vector2d(1 / 640, 1 / 360)
    property real time: 0
    fragmentShader: "WaterGlass.frag.qsb"
    vertexShader: "WaterGlass.vert.qsb"
}
```

Tous les autres uniforms du bloc `buf` doivent aussi être déclarés comme propriétés (valeur `0` si inutilisés), sinon Qt les laisse à zéro. `WaterField.qml` et `WaterGlass.qml` sont des exemples complets, mais ils importent `qs.services` (configuration du shell) : copie la logique, pas les imports.

Les shaders sont sous la licence du dépôt.
