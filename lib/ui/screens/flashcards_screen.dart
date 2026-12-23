import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../data/caps_data.dart';
import '../widgets/common.dart';

class FlashcardsScreen extends StatefulWidget {
  const FlashcardsScreen({super.key, required this.subjectId});

  final String subjectId;

  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen> {
  int _index = 0;
  bool _flipped = false;
  late List<Flashcard> _cards;

  @override
  void initState() {
    super.initState();
    final subject = CapsData.subjectOrThrow(widget.subjectId);
    _cards = List<Flashcard>.from(subject.flashcards);
  }

  void _shuffle() {
    setState(() {
      _cards.shuffle(Random());
      _index = 0;
      _flipped = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final subject = CapsData.subjectOrThrow(widget.subjectId);
    final accent = accentFor(widget.subjectId);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${subject.shortName} cards'),
          bottom: const TabBar(
            tabs: [Tab(text: 'Flashcards'), Tab(text: 'Formula sheet')],
          ),
          actions: [
            IconButton(
              tooltip: 'Shuffle',
              onPressed: _shuffle,
              icon: const Icon(Icons.shuffle),
            ),
          ],
        ),
        body: TabBarView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              child: Column(
                children: [
                  if (_cards.isEmpty)
                    const EmptyState(
                      icon: Icons.style_outlined,
                      title: 'No cards',
                      message: 'This subject has no flashcards yet.',
                    )
                  else ...[
                    Text('${_index + 1} of ${_cards.length}',
                        style: const TextStyle(
                            fontSize: 11.5, color: AppColors.textSecondary)),
                    const SizedBox(height: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _flipped = !_flipped),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          transitionBuilder: (child, animation) => FadeTransition(
                            opacity: animation,
                            child: ScaleTransition(
                              scale: Tween<double>(begin: 0.97, end: 1).animate(animation),
                              child: child,
                            ),
                          ),
                          child: Container(
                            key: ValueKey('$_index-$_flipped'),
                            width: double.infinity,
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: LinearGradient(
                                colors: [
                                  accent.withValues(alpha: _flipped ? 0.18 : 0.28),
                                  AppColors.surface,
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(
                                  color: accent.withValues(alpha: 0.4)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(_flipped ? 'ANSWER' : 'QUESTION',
                                    style: TextStyle(
                                        fontSize: 9.5,
                                        letterSpacing: 1,
                                        fontWeight: FontWeight.w700,
                                        color: accent)),
                                const SizedBox(height: 10),
                                Text(
                                  _flipped
                                      ? _cards[_index].back
                                      : _cards[_index].front,
                                  style: const TextStyle(
                                      fontSize: 17,
                                      height: 1.5,
                                      fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _flipped
                                      ? 'Tap to see the question again'
                                      : 'Tap the card to reveal the answer',
                                  style: const TextStyle(
                                      fontSize: 10.5, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _index == 0
                                ? null
                                : () => setState(() {
                                      _index--;
                                      _flipped = false;
                                    }),
                            icon: const Icon(Icons.arrow_back, size: 16),
                            label: const Text('Previous'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _index >= _cards.length - 1
                                ? null
                                : () => setState(() {
                                      _index++;
                                      _flipped = false;
                                    }),
                            icon: const Icon(Icons.arrow_forward, size: 16),
                            label: const Text('Next'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                const Text('Formula sheet and exam tips',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                ...subject.formulaSheet.map((line) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.functions, size: 16, color: accent),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(line,
                                  style: const TextStyle(fontSize: 12.5, height: 1.45)),
                            ),
                          ],
                        ),
                      ),
                    )),
                const SizedBox(height: 10),
                Text(
                  'These tips are study aids. Always check the official DBE examination '
                  'guidelines for your subject.',
                  style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textSecondary.withValues(alpha: 0.9),
                      height: 1.4),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
