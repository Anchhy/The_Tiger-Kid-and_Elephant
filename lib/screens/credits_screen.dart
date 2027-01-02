import 'package:material_ui/material_ui.dart';

import '../ui/game_theme.dart';

const creditsTitle = 'ប្រភព និងអាជ្ញាបណ្ណ';

/// Keep the detailed notices in their original files, accessible offline.
const _credits = [
  (
    'Game-icons.net · CC BY 3.0',
    'Lorc & Delapouite · Recoloured PNG icons and HUD adaptations',
    'assets/icons/game_icons/ATTRIBUTION-CC-BY-3.0.txt',
  ),
  (
    'Microsoft Fluent UI Emoji · MIT',
    'Microsoft Corporation · Vocabulary, reward stars and tiger icon',
    'assets/images/vocabulary/LICENSE-MIT.txt',
  ),
  (
    'Noto Sans Khmer · OFL 1.1',
    'Google · Regular & Bold',
    'assets/fonts/OFL-NotoSansKhmer.txt',
  ),
  (
    'Kenney · CC0',
    'UI Pack, Foliage Sprites, Pirate Pack, Interface Sounds & RPG Audio',
    'assets/ui/kenney_ui/License.txt',
  ),
  (
    'Voyage au Cambodge · 1880',
    'Louis Delaporte · Public domain via Wikimedia Commons',
    'assets/environments/angkor_reference/ATTRIBUTION-PD.txt',
  ),
];

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: parchment,
      appBar: AppBar(
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(creditsTitle),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'ក្រុម ខ្លា កុមារ និងដំរី',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: jungleGreen,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Text('គំនូរ តួអង្គ ផ្លូវខ្វាត់ខ្វែង និងសំឡេងល្បែង'),
                  const SizedBox(height: 12),
                  for (final (title, description, path) in _credits)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(title),
                      subtitle: Text(description),
                      children: [
                        FutureBuilder<String>(
                          future: DefaultAssetBundle.of(
                            context,
                          ).loadString(path),
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return const Text('មិនអាចបើកឯកសារបានទេ។');
                            }
                            if (!snapshot.hasData) {
                              return const LinearProgressIndicator();
                            }
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: SelectableText(
                                snapshot.requireData.trim(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Material Icons · Google · Apache 2.0\nhttps://www.apache.org/licenses/LICENSE-2.0',
                    ),
                  ),
                  FilledButton(
                    onPressed: () => showLicensePage(context: context),
                    child: const Text('អាជ្ញាបណ្ណកម្មវិធី'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
