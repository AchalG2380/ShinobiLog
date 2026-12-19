import 'tracker_model.dart';

class TrackerTemplates {
  static List<TrackerModel> get allTemplates => [
        TrackerModel(
          id: 'template_weekly_study',
          name: 'NIMCET Weekly Study Tracker',
          description: 'Track daily topics studied, problems solved, study time, and revision notes.',
          type: TrackerType.daily,
          createdAt: DateTime.now(),
          columns: [
            TrackerColumn(id: 'col_topic', name: 'Topic studied', type: ColumnType.text, order: 0),
            TrackerColumn(id: 'col_concept', name: 'New concept learned', type: ColumnType.toggle, order: 1),
            TrackerColumn(id: 'col_problems', name: 'Problems solved', type: ColumnType.number, order: 2, autoSum: true),
            TrackerColumn(id: 'col_mistake', name: 'Mistake notebook updated', type: ColumnType.toggle, order: 3),
            TrackerColumn(id: 'col_revision', name: 'Revision done', type: ColumnType.text, order: 4),
            TrackerColumn(id: 'col_time', name: 'Time spent (mins)', type: ColumnType.number, order: 5, autoSum: true),
            TrackerColumn(id: 'col_notes', name: 'Notes', type: ColumnType.text, order: 6),
          ],
        ),
        TrackerModel(
          id: 'template_mistake_notebook',
          name: 'NIMCET Mistake Notebook',
          description: 'Log your mistakes, why they happened, correct approaches, and track revision status.',
          type: TrackerType.log,
          createdAt: DateTime.now(),
          columns: [
            TrackerColumn(id: 'col_mistake_topic', name: 'Topic/Chapter', type: ColumnType.text, order: 0),
            TrackerColumn(id: 'col_what_wrong', name: 'What I did wrong', type: ColumnType.text, order: 1),
            TrackerColumn(id: 'col_why_wrong', name: 'Why it is wrong', type: ColumnType.text, order: 2),
            TrackerColumn(id: 'col_correct', name: 'Correct approach', type: ColumnType.text, order: 3),
            TrackerColumn(id: 'col_reviewed', name: 'Reviewed again', type: ColumnType.toggle, order: 4),
          ],
        ),
        TrackerModel(
          id: 'template_revision_schedule',
          name: 'NIMCET Revision Schedule',
          description: 'Spaced repetition revision dashboard. Auto-calculates Day 3, 7, and 21 tasks from start date.',
          type: TrackerType.revision,
          createdAt: DateTime.now(),
          columns: [], // Revision trackers use specific fields on TrackerRow, no dynamic columns needed.
        ),
        TrackerModel(
          id: 'template_english_habit',
          name: 'English Vocab & Habit Tracker',
          description: 'Track daily articles read, spoken practice, listening, paragraph writing, and vocabulary.',
          type: TrackerType.daily,
          createdAt: DateTime.now(),
          columns: [
            TrackerColumn(id: 'col_article', name: 'Article read', type: ColumnType.toggle, order: 0),
            TrackerColumn(id: 'col_vocab_words', name: 'New words count', type: ColumnType.number, order: 1, autoSum: true),
            TrackerColumn(id: 'col_vocab_list', name: 'Vocab Sub-list', type: ColumnType.sublist, order: 2),
            TrackerColumn(id: 'col_spoke', name: 'Spoke aloud practice', type: ColumnType.toggle, order: 3),
            TrackerColumn(id: 'col_paragraph', name: 'Paragraph written', type: ColumnType.toggle, order: 4),
            TrackerColumn(id: 'col_shadowing', name: 'Shadow-repeat listening', type: ColumnType.toggle, order: 5),
          ],
        ),
      ];
}
