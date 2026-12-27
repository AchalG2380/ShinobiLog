import 'package:flutter/material.dart';
import 'achievement_corner/achievement_corner_screen.dart';
import 'bingo/bingo_screen.dart';
import 'bookshelf/bookshelf_screen.dart';
import 'future_letter/future_letter_screen.dart';
import 'movies/movies_screen.dart';
import 'one_sentence_a_day/one_sentence_a_day_screen.dart';
import 'photo_a_day/photo_a_day_screen.dart';
import 'scrapbooking/scrapbooking_screen.dart';
import 'vision_board/vision_board_screen.dart';

/// Temporary UI preview switcher so you can test each new journal page
/// as we build them before the Login, Card Deck, and Journal Cover are wired.
class UiPreviewSwitcher extends StatefulWidget {
  const UiPreviewSwitcher({super.key});

  @override
  State<UiPreviewSwitcher> createState() => _UiPreviewSwitcherState();
}

class _UiPreviewSwitcherState extends State<UiPreviewSwitcher> {
  int _selectedIndex = 0;

  static const List<({String label, IconData icon})> _pages = [
    (label: 'Photo a Day', icon: Icons.photo_library_outlined),
    (label: '1 Sentence a Day', icon: Icons.edit_note_rounded),
    (label: 'Achievement Corner', icon: Icons.emoji_events_outlined),
    (label: 'Future Letter', icon: Icons.mail_lock_outlined),
    (label: 'Bingos', icon: Icons.grid_on_rounded),
    (label: 'Vision Board', icon: Icons.auto_awesome_mosaic_outlined),
    (label: 'Bookshelf', icon: Icons.menu_book_rounded),
    (label: 'Movies', icon: Icons.movie_creation_outlined),
    (label: 'Scrapbooking', icon: Icons.content_cut_rounded),
  ];

  final List<Widget> _screens = const [
    PhotoADayScreen(),
    OneSentenceADayScreen(),
    AchievementCornerScreen(),
    FutureLetterScreen(),
    BingoScreen(),
    VisionBoardScreen(),
    BookshelfScreen(),
    MoviesScreen(),
    ScrapbookingScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        IndexedStack(
          index: _selectedIndex,
          children: _screens,
        ),
        // Floating pill switcher at the bottom-center
        Positioned(
          left: 0,
          right: 0,
          bottom: 14,
          child: Center(
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(30),
              color: const Color(0xFF1F1D1A).withValues(alpha: 0.92),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(_pages.length, (idx) {
                    final page = _pages[idx];
                    final active = idx == _selectedIndex;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: InkWell(
                        onTap: () => setState(() => _selectedIndex = idx),
                        borderRadius: BorderRadius.circular(24),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? const Color(0xFFFAF6EE)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                page.icon,
                                size: 16,
                                color: active
                                    ? const Color(0xFF1F1D1A)
                                    : const Color(0xFFFAF6EE),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                page.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: active
                                      ? const Color(0xFF1F1D1A)
                                      : const Color(0xFFFAF6EE),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
