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
}
