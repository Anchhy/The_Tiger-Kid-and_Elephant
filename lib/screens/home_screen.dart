import 'package:material_ui/material_ui.dart';

import 'level_selection_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF173A28),
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'The Tiger, Kid, and Elephant',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  if (ModalRoute.of(context)?.isCurrent != true) return;
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const LevelSelectionScreen(),
                    ),
                  );
                },
                child: const Text('Play Game'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
