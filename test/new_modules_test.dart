import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shinobilog/core/media_storage_service.dart';
import 'package:shinobilog/core/preset_icon_registry.dart';
import 'package:shinobilog/data/models/achievement_model.dart';
import 'package:shinobilog/data/models/bingo_board_model.dart';
import 'package:shinobilog/data/models/book_model.dart';
import 'package:shinobilog/data/models/future_letter_model.dart';
import 'package:shinobilog/data/models/movie_model.dart';
import 'package:shinobilog/data/models/one_sentence_entry_model.dart';
import 'package:shinobilog/data/models/photo_day_entry_model.dart';
import 'package:shinobilog/data/models/photo_day_month_note_model.dart';
import 'package:shinobilog/data/models/scrapbook_item_model.dart';
import 'package:shinobilog/data/models/scrapbook_page_model.dart';
import 'package:shinobilog/data/models/scrapbook_stroke_model.dart';
import 'package:shinobilog/data/models/vision_board_item_model.dart';

void main() {
  group('PresetIconRegistry', () {
    test('round-trips every registered icon key', () {
      for (final key in PresetIconRegistry.keys) {
        final icon = PresetIconRegistry.fromKey(key);
        expect(icon, isNotNull);
        expect(PresetIconRegistry.toKey(icon), key);
      }
    });

    test('returns null for unknown or empty keys', () {
      expect(PresetIconRegistry.fromKey(null), isNull);
      expect(PresetIconRegistry.fromKey(''), isNull);
      expect(PresetIconRegistry.fromKey('does_not_exist'), isNull);
      expect(PresetIconRegistry.toKey(null), isNull);
      expect(PresetIconRegistry.toKey(Icons.adb), isNull);
    });
  });

  group('MediaStorageService', () {
    test('buildUserPath matches owner-only convention', () {
      expect(
        MediaStorageService.buildUserPath(
          uid: 'u123',
          folder: 'photo_a_day',
          fileName: '2026-12-28.jpg',
        ),
        'users/u123/photo_a_day/2026-12-28.jpg',
      );
    });

    test('rejects empty, oversized, and non-image uploads', () {
      expect(
        () => MediaStorageService.validateUpload(
          bytes: Uint8List(0),
          contentType: 'image/jpeg',
        ),
        throwsArgumentError,
      );
      expect(
        () => MediaStorageService.validateUpload(
          bytes: Uint8List(MediaStorageService.maxUploadBytes + 1),
          contentType: 'image/jpeg',
        ),
        throwsArgumentError,
      );
      expect(
        () => MediaStorageService.validateUpload(
          bytes: Uint8List.fromList([1, 2, 3]),
          contentType: 'application/pdf',
        ),
        throwsArgumentError,
      );
    });

    test('default backend reports unconfigured and throws clear exception', () async {
      final storage = UnconfiguredMediaStorageService();
      expect(storage.isConfigured, isFalse);
      await expectLater(
        storage.uploadImage(
          uid: 'u1',
          folder: 'vision_board',
          fileName: 'item.jpg',
          bytes: Uint8List.fromList([1, 2, 3]),
        ),
        throwsA(isA<MediaStorageNotConfiguredException>()),
      );
    });
  });

  group('AchievementModel', () {
    test('round-trips through Firestore map', () {
      final now = DateTime(2026, 12, 28, 10, 30);
      final original = AchievementModel(
        id: 'a1',
        text: 'Shipped backend',
        createdAt: now,
        colorValue: 0xFFFFF3B0,
        tilt: -0.07,
      );
      final parsed = AchievementModel.fromMap('a1', original.toFirestore());
      expect(parsed.id, 'a1');
      expect(parsed.text, 'Shipped backend');
      expect(parsed.createdAt, now);
      expect(parsed.colorValue, 0xFFFFF3B0);
      expect(parsed.tilt, -0.07);
    });
  });

  group('BingoBoardModel', () {
    test('normalizes partial or oversized cell lists to 25', () {
      final short = BingoBoardModel(
        id: 'year_2026',
        kind: BingoBoardModel.kindYear,
        periodKey: '2026',
        cells: const [BingoCellModel(text: 'Goal 1', isStarred: true)],
      );
      expect(short.cells.length, 25);
      expect(short.cells[0].text, 'Goal 1');
      expect(short.cells[24].text, '');

      final long = BingoBoardModel(
        id: 'month_2026-12',
        kind: BingoBoardModel.kindMonth,
        periodKey: '2026-12',
        cells: List.generate(40, (i) => BingoCellModel(text: 'G$i')),
      );
      expect(long.cells.length, 25);
      expect(long.cells[24].text, 'G24');
    });

    test('counts row, column, and diagonal bingos accurately', () {
      final cells = BingoBoardModel.emptyCells();
      // Row 0
      for (int c = 0; c < 5; c++) {
        cells[c] = const BingoCellModel(text: 'x', isStarred: true);
      }
      // Col 0
      for (int r = 0; r < 5; r++) {
        cells[r * 5] = const BingoCellModel(text: 'x', isStarred: true);
      }
      // Main diagonal
      for (int i = 0; i < 5; i++) {
        cells[i * 5 + i] = const BingoCellModel(text: 'x', isStarred: true);
      }
      final board = BingoBoardModel(
        id: BingoBoardModel.docIdFor('year', '2026'),
        kind: 'year',
        periodKey: '2026',
        cells: cells,
      );
      expect(board.completedBingos, 3);
      final parsed = BingoBoardModel.fromMap(board.id, board.toFirestore());
      expect(parsed.cells.length, 25);
      expect(parsed.completedBingos, 3);
      expect(parsed.kind, 'year');
      expect(parsed.periodKey, '2026');
    });
  });

  group('BookModel & MovieModel', () {
    test('BookModel round-trips and clamps dimensions', () {
      final now = DateTime(2026, 12, 28);
      final book = BookModel(
        id: 'b1',
        title: 'Dune',
        isRead: true,
        spineColorValue: 0xFFA3B899,
        heightFactor: 3.0,
        width: 5.0,
        order: 2,
        createdAt: now,
        updatedAt: now,
      );
      final parsed = BookModel.fromMap('b1', book.toFirestore());
      expect(parsed.title, 'Dune');
      expect(parsed.isRead, isTrue);
      expect(parsed.heightFactor, 1.5);
      expect(parsed.width, 10.0);
      expect(parsed.order, 2);
    });

    test('MovieModel round-trips', () {
      final now = DateTime(2026, 12, 28);
      final movie = MovieModel(
        id: 'm1',
        title: 'Past Lives',
        isWatched: true,
        frameColorValue: 0xFFE5B85C,
        order: 1,
        createdAt: now,
        updatedAt: now,
      );
      final parsed = MovieModel.fromMap('m1', movie.toFirestore());
      expect(parsed.title, 'Past Lives');
      expect(parsed.isWatched, isTrue);
      expect(parsed.frameColorValue, 0xFFE5B85C);
      expect(parsed.order, 1);
    });
  });

  group('FutureLetterModel', () {
    test('normalizes unlockDate to UTC midnight and enforces lock/redaction', () {
      final created = DateTime(2026, 12, 28, 12, 0);
      final unlock = FutureLetterModel.normalizeUnlockDateUtc(DateTime(2027, 1, 5));
      final letter = FutureLetterModel(
        id: 'l1',
        body: 'Secret message to future self',
        createdAt: created,
        unlockDate: unlock,
        notifId: 42,
      );

      expect(unlock.isUtc, isTrue);
      expect(unlock.hour, 0);
      expect(letter.isUnlockedAt(DateTime(2027, 1, 4, 23, 59)), isFalse);
      expect(letter.isUnlockedAt(DateTime(2027, 1, 5, 0, 0)), isTrue);
      expect(letter.daysLeftFrom(DateTime(2027, 1, 2)), 3);
      expect(letter.daysLeftFrom(DateTime(2027, 1, 10)), 0);
      expect(letter.canMarkOpenedOnServerAt(DateTime.utc(2027, 1, 4, 23, 59)), isFalse);
      expect(letter.canMarkOpenedOnServerAt(DateTime.utc(2027, 1, 5, 0, 0)), isTrue);

      final lockedView = letter.redactedIfLocked(now: DateTime(2027, 1, 1));
      expect(lockedView.body, isEmpty);
      final unlockedView = letter.redactedIfLocked(now: DateTime(2027, 1, 5));
      expect(unlockedView.body, 'Secret message to future self');

      final parsed = FutureLetterModel.fromMap('l1', letter.toFirestore());
      expect(parsed.body, 'Secret message to future self');
      expect(parsed.isOpened, isFalse);
      expect(parsed.notifId, 42);
    });
  });

  group('OneSentence & PhotoADay models', () {
    test('OneSentenceEntryModel round-trips with normalized dateKey', () {
      final d = DateTime(2026, 12, 28, 19, 45);
      final key = OneSentenceEntryModel.dateKeyFor(d);
      final entry = OneSentenceEntryModel(
        dateKey: key,
        date: d,
        sentence: 'Good day.',
        updatedAt: d,
      );
      final parsed = OneSentenceEntryModel.fromMap(key, entry.toFirestore());
      expect(parsed.dateKey, '2026-12-28');
      expect(parsed.date, DateTime(2026, 12, 28));
      expect(parsed.sentence, 'Good day.');
    });

    test('PhotoDayEntryModel and PhotoDayMonthNoteModel round-trip', () {
      final d = DateTime(2026, 12, 5, 8, 15);
      final entry = PhotoDayEntryModel(
        dateKey: PhotoDayEntryModel.dateKeyFor(d),
        date: d,
        placeholderColorValue: 0xFFE8D5B7,
        placeholderIconKey: 'local_cafe',
        caption: 'Coffee break',
        updatedAt: d,
      );
      final parsedEntry = PhotoDayEntryModel.fromMap(entry.dateKey, entry.toFirestore());
      expect(parsedEntry.dateKey, '2026-12-05');
      expect(parsedEntry.placeholderIconKey, 'local_cafe');
      expect(parsedEntry.caption, 'Coffee break');
      expect(parsedEntry.imageUrl, isNull);

      final note = PhotoDayMonthNoteModel(
        monthKey: PhotoDayMonthNoteModel.monthKeyFor(2026, 12),
        year: 2026,
        month: 12,
        notes: 'December highlights',
        updatedAt: d,
      );
      final parsedNote = PhotoDayMonthNoteModel.fromMap(note.monthKey, note.toFirestore());
      expect(parsedNote.monthKey, '2026-12');
      expect(parsedNote.notes, 'December highlights');
    });
  });

  group('VisionBoard & Scrapbook models', () {
    test('VisionBoardItemModel and settings round-trip', () {
      final now = DateTime(2026, 12, 28);
      final item = VisionBoardItemModel(
        id: 'v1',
        type: VisionItemKind.photo,
        x: 0.2,
        y: 0.4,
        scale: 1.25,
        rotation: -0.05,
        zIndex: 3,
        text: 'solo travel',
        iconKey: 'flight_takeoff',
        updatedAt: now,
      );
      final parsed = VisionBoardItemModel.fromMap('v1', item.toFirestore());
      expect(parsed.type, VisionItemKind.photo);
      expect(parsed.x, 0.2);
      expect(parsed.scale, 1.25);
      expect(parsed.zIndex, 3);
      expect(parsed.iconKey, 'flight_takeoff');

      final settings = VisionBoardSettings(
        themeIndex: 2,
        showDots: false,
        updatedAt: now,
      );
      final parsedSettings = VisionBoardSettings.fromMap(settings.toFirestore());
      expect(parsedSettings.themeIndex, 2);
      expect(parsedSettings.showDots, isFalse);
    });

    test('ScrapbookPageModel and ScrapbookItemModel round-trip', () {
      final now = DateTime(2026, 12, 28);
      final page = ScrapbookPageModel(
        id: 'pg1',
        title: 'MEMORY SCRAPBOOK',
        textureIndex: 1,
        order: 0,
        createdAt: now,
        updatedAt: now,
      );
      final parsedPage = ScrapbookPageModel.fromMap('pg1', page.toFirestore());
      expect(parsedPage.title, 'MEMORY SCRAPBOOK');
      expect(parsedPage.textureIndex, 1);

      final item = ScrapbookItemModel(
        id: 'si1',
        type: ScrapItemKind.washiTape,
        x: 0.14,
        y: 0.06,
        rotation: -0.08,
        zIndex: 1,
        colorValue: 0xFFF2B8C6,
        updatedAt: now,
      );
      final parsedItem = ScrapbookItemModel.fromMap('si1', item.toFirestore());
      expect(parsedItem.type, ScrapItemKind.washiTape);
      expect(parsedItem.colorValue, 0xFFF2B8C6);
    });

    test('ScrapbookStrokeModel caps points at 1000 while preserving endpoints', () {
      final bigPoints = List.generate(
        2500,
        (i) => NormalizedPoint(i / 2499, (i % 100) / 99),
      );
      final stroke = ScrapbookStrokeModel(
        id: 'st1',
        points: bigPoints,
        colorValue: 0xFF1F1D1A,
        strokeWidth: 2.5,
        order: 4,
        createdAt: DateTime(2026, 12, 28),
      );
      expect(stroke.points.length, ScrapbookStrokeModel.maxPointsPerStroke);
      expect(stroke.points.first.x, closeTo(0.0, 0.0001));
      expect(stroke.points.last.x, closeTo(1.0, 0.0001));

      final map = stroke.toFirestore();
      final parsed = ScrapbookStrokeModel.fromMap('st1', {
        ...map,
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 28)),
      });
      expect(parsed.points.length, 1000);
      expect(parsed.strokeWidth, 2.5);
      expect(parsed.order, 4);
    });
  });
}
