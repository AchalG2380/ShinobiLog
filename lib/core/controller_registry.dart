import 'package:get/get.dart';
import '../data/controllers/task_controller.dart';
import '../data/controllers/home_controller.dart';
import '../data/controllers/quote_controller.dart';
import '../data/controllers/reminder_controller.dart';
import '../data/controllers/note_controller.dart';
import '../data/controllers/journal_controller.dart';
import '../data/controllers/metric_controller.dart';
import '../data/controllers/news_controller.dart';
import '../data/controllers/ai_controller.dart';
import '../data/controllers/tracker_controller.dart';
import '../data/controllers/achievement_controller.dart';
import '../data/controllers/bingo_controller.dart';
import '../data/controllers/bookshelf_controller.dart';
import '../data/controllers/future_letter_controller.dart';
import '../data/controllers/movies_controller.dart';
import '../data/controllers/one_sentence_controller.dart';
import '../data/controllers/photo_a_day_controller.dart';
import '../data/controllers/vision_board_controller.dart';
import '../data/controllers/scrapbook_controller.dart';

/// Registers all GetX controllers for the logged-in (or guest) session.
/// Called from AppRouter in main.dart and from MainShell.initState() as a safety guard.
void registerAllControllers() {
  if (!Get.isRegistered<TaskController>()) Get.put(TaskController());
  if (!Get.isRegistered<HomeController>()) Get.put(HomeController());
  if (!Get.isRegistered<QuoteController>()) Get.put(QuoteController());
  if (!Get.isRegistered<ReminderController>()) Get.put(ReminderController());
  if (!Get.isRegistered<NoteController>()) Get.put(NoteController());
  if (!Get.isRegistered<JournalController>()) Get.put(JournalController());
  if (!Get.isRegistered<MetricController>()) Get.put(MetricController());
  if (!Get.isRegistered<NewsController>()) Get.put(NewsController());
  if (!Get.isRegistered<AiController>()) Get.put(AiController());
  if (!Get.isRegistered<TrackerController>()) Get.put(TrackerController());
  if (!Get.isRegistered<AchievementController>()) Get.put(AchievementController());
  if (!Get.isRegistered<BingoController>()) Get.put(BingoController());
  if (!Get.isRegistered<BookshelfController>()) Get.put(BookshelfController());
  if (!Get.isRegistered<FutureLetterController>()) Get.put(FutureLetterController());
  if (!Get.isRegistered<MoviesController>()) Get.put(MoviesController());
  if (!Get.isRegistered<OneSentenceController>()) Get.put(OneSentenceController());
  if (!Get.isRegistered<PhotoADayController>()) Get.put(PhotoADayController());
  if (!Get.isRegistered<VisionBoardController>()) Get.put(VisionBoardController());
  if (!Get.isRegistered<ScrapbookController>()) Get.put(ScrapbookController());
}

/// Deletes all GetX controllers on sign-out to force re-initialisation on next login.
void deleteAllControllers() {
  if (Get.isRegistered<TaskController>()) Get.delete<TaskController>(force: true);
  if (Get.isRegistered<HomeController>()) Get.delete<HomeController>(force: true);
  if (Get.isRegistered<QuoteController>()) Get.delete<QuoteController>(force: true);
  if (Get.isRegistered<ReminderController>()) Get.delete<ReminderController>(force: true);
  if (Get.isRegistered<NoteController>()) Get.delete<NoteController>(force: true);
  if (Get.isRegistered<JournalController>()) Get.delete<JournalController>(force: true);
  if (Get.isRegistered<MetricController>()) Get.delete<MetricController>(force: true);
  if (Get.isRegistered<NewsController>()) Get.delete<NewsController>(force: true);
  if (Get.isRegistered<AiController>()) Get.delete<AiController>(force: true);
  if (Get.isRegistered<TrackerController>()) Get.delete<TrackerController>(force: true);
  if (Get.isRegistered<AchievementController>()) Get.delete<AchievementController>(force: true);
  if (Get.isRegistered<BingoController>()) Get.delete<BingoController>(force: true);
  if (Get.isRegistered<BookshelfController>()) Get.delete<BookshelfController>(force: true);
  if (Get.isRegistered<FutureLetterController>()) Get.delete<FutureLetterController>(force: true);
  if (Get.isRegistered<MoviesController>()) Get.delete<MoviesController>(force: true);
  if (Get.isRegistered<OneSentenceController>()) Get.delete<OneSentenceController>(force: true);
  if (Get.isRegistered<PhotoADayController>()) Get.delete<PhotoADayController>(force: true);
  if (Get.isRegistered<VisionBoardController>()) Get.delete<VisionBoardController>(force: true);
  if (Get.isRegistered<ScrapbookController>()) Get.delete<ScrapbookController>(force: true);
}
