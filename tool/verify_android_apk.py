"""Check the release archive against the campaign and credits in this checkout."""

import sys
from pathlib import Path
from zipfile import ZipFile

root = Path(__file__).resolve().parents[1]
files = [
    *(f"assets/data/mazes/level_{number:02}.json" for number in range(1, 6)),
    "assets/data/khmer_vocabulary.json",
    "assets/fonts/NotoSansKhmer-Regular.ttf",
    "assets/fonts/NotoSansKhmer-Bold.ttf",
    "assets/fonts/OFL-NotoSansKhmer.txt",
    "assets/icons/game_icons/ATTRIBUTION-CC-BY-3.0.txt",
    "assets/environments/angkor_reference/ATTRIBUTION-PD.txt",
    "assets/images/vocabulary/LICENSE-MIT.txt",
    "assets/ui/kenney_ui/License.txt",
    "assets/audio/ui/License.txt",
    "assets/audio/rpg/License.txt",
    "assets/environments/docks/License.txt",
    "assets/environments/foliage/License.txt",
]

with ZipFile(sys.argv[1]) as apk:
    corrupt = apk.testzip()
    if corrupt:
        sys.exit(f"Corrupt APK entry {corrupt}")
    for name in files:
        expected = (root / name).read_bytes()
        if not expected or apk.read(f"assets/flutter_assets/{name}") != expected:
            sys.exit(f"APK asset differs from the checkout at {name}")

print(f"APK archive passed integrity checks and all {len(files)} required files match.")
