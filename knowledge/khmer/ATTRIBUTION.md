# Asset Attribution & Credits Register

**Project**: *The Tiger, Kid, and Elephant* (`team_project`)  
**Rule**: Retain all original license files and creator attribution entries alongside bundled assets and in-game Credits.

---

## 1. Integrated Open-Source Asset Attributions

### Microsoft FluentUI Emoji Artwork (MIT License)
- **Source**: <https://github.com/microsoft/fluentui-emoji>
- **Creator**: Microsoft Corporation
- **License**: MIT License (copy preserved at `assets/images/vocabulary/LICENSE-MIT.txt`)
- **Bundled Assets**: 15 vocabulary PNGs (`tiger`, `water`, `elephant`, `kid`, `flower`, `book`, `fruit`, `forest`, `house`, `country`, `school`, `butterfly`, `environment`, `farmer`, `weather`), `reward_single_star.png`, `reward_three_stars.png`, `icon_tiger_threat.png`.
- **Attribution**:
  > Contains artwork from Microsoft FluentUI Emoji (© Microsoft Corporation), used under the MIT License.

### Game-icons.net (CC BY 3.0)
- **Source**: <https://game-icons.net/>
- **License**: Creative Commons Attribution 3.0 Unported (CC BY 3.0 — <https://creativecommons.org/licenses/by/3.0/>)
- **Bundled Credits** (also stored in `assets/icons/game_icons/ATTRIBUTION-CC-BY-3.0.txt`):
  - **Lorc** (<https://lorcblog.blogspot.com/>): `compass`, `open-book`, `cog`, `padlock`, `trophy`, `candle-flame`, `tied-scroll`, `light-bulb` (used in `assets/icons/game_icons/` and `icon_hint_lantern.png`, `icon_checkpoint_stele.png`).
  - **Delapouite** (<https://delapouite.com/>): `coins`, `speaker`, `stars-stack` (used in `assets/icons/game_icons/` and `icon_angkor_coin.png`).
- **Attribution**:
  > Icons by Lorc and Delapouite via https://game-icons.net/, licensed under CC BY 3.0.

### Flutter Material Icons Rounded (Apache 2.0)
- **Source**: Google Material Design Icons (`package:flutter/material.dart`)
- **License**: Apache License 2.0 (<https://www.apache.org/licenses/LICENSE-2.0>)
- **Usage**: Tier 1 UI functional glyphs across `GameIcon`, `PuzzleAnswerTile`, dialogs, and banners.

### Kenney Assets (CC0 1.0 Universal — Public Domain)
- **Source**: <https://kenney.nl/assets>
- **Creator**: Kenney
- **License**: CC0 1.0 Universal (`License.txt` preserved in `assets/ui/kenney_ui/`, `assets/environments/foliage/`, `assets/environments/docks/`, `assets/audio/ui/`, `assets/audio/rpg/`)
- **Courtesy Credit**:
  > UI sprites, tropical foliage cutouts, dock/water tiles, and audio SFX by Kenney (https://kenney.nl), dedicated to the public domain (CC0 1.0).

### Historical Cambodian Architecture Engravings (Public Domain `PD-old`)
- **Source**: <https://commons.wikimedia.org/wiki/Category:Voyage_au_Cambodge_(1880)._Illustrations>
- **Creator**: Louis Delaporte (1842–1925), *Voyage au Cambodge: L'architecture khmer* (1880)
- **License**: Public Domain (`PD-old`, verified via Wikimedia Commons metadata; preserved in `assets/environments/angkor_reference/ATTRIBUTION-PD.txt`)
- **Bundled Scans**: `delaporte_1880_angkor_p014.jpg`, `delaporte_1880_angkor_p156.jpg`, `delaporte_1880_angkor_p469.jpg`.
- **Attribution**:
  > Historical Cambodian architectural plates from *Voyage au Cambodge* (1880) by Louis Delaporte, Public Domain via Wikimedia Commons.

## 2. Fonts and project assets

- Noto Sans Khmer Regular and Bold are credited to Google Inc. and Google LLC.
  The [SIL Open Font License 1.1](../../assets/fonts/OFL-NotoSansKhmer.txt)
  ships with both fonts.
- Project artwork includes the character sheets, maze illustrations and game
  backgrounds. See [Khmer art assets](KHMER_ART_ASSETS.md) for the project inventory.
- The six WAV effects in `assets/audio/game/` are project synthesised effects.
  [Audio notes](../../docs/audio-themes-gameplay-feedback.md) describe the cues.
- The Game-icons.net PNGs include recolouring and adaptations for the HUD.
  The [per-icon register](../../assets/icons/game_icons/ATTRIBUTION-CC-BY-3.0.txt)
  lists the original artists, titles and source URLs.

On Home, open **ប្រភព និងអាជ្ញាបណ្ណ** using the information button. Expand
a credit to read its bundled notice offline. The application licenses button
opens Flutter's package notices.
