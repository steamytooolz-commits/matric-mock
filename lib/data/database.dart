import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../ai/thinking.dart';
import 'coach_models.dart';
import 'models.dart';

/// Local SQLite storage. No network, no cloud.
class AppDatabase {
  AppDatabase._();

  /// Wraps an already open database. Used by tests with an in-memory database.
  AppDatabase.withDatabase(Database db) : _db = db;

  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    return init();
  }

  Future<Database> init() async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'matric_mock.db');
    _db = await openDatabase(
      path,
      version: 3,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) => createSchema(db),
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createLogTable(db);
        }
        if (oldVersion < 3) {
          await _createCoachTables(db);
        }
      },
    );
    return _db!;
  }

  /// Creates every table. Called on first run and by database tests.
  static Future<void> createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS papers(
        id TEXT PRIMARY KEY,
        subject_id TEXT NOT NULL,
        paper_number INTEGER NOT NULL,
        title TEXT NOT NULL,
        year INTEGER NOT NULL,
        session TEXT NOT NULL,
        difficulty TEXT NOT NULL,
        is_sample INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL,
        total_marks INTEGER NOT NULL,
        duration_minutes INTEGER NOT NULL,
        created_at INTEGER NOT NULL,
        json TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_papers_subject ON papers(subject_id, paper_number, created_at DESC)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS attempts(
        id TEXT PRIMARY KEY,
        paper_id TEXT NOT NULL,
        subject_id TEXT NOT NULL,
        mode TEXT NOT NULL,
        started_at INTEGER NOT NULL,
        submitted_at INTEGER,
        total_marks INTEGER NOT NULL,
        score REAL,
        percentage REAL,
        json TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_attempts_subject ON attempts(subject_id, started_at DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_attempts_started ON attempts(started_at DESC)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS proctor_events(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        attempt_id TEXT NOT NULL,
        timestamp_ms INTEGER NOT NULL,
        type TEXT NOT NULL,
        severity TEXT NOT NULL,
        detail TEXT NOT NULL,
        risk_delta REAL NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_events_attempt ON proctor_events(attempt_id, timestamp_ms)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS settings(
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    await _createLogTable(db);
    await _createCoachTables(db);
  }

  static Future<void> _createCoachTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS topic_results(
        attempt_id TEXT NOT NULL,
        subject_id TEXT NOT NULL,
        topic TEXT NOT NULL,
        awarded REAL NOT NULL,
        total INTEGER NOT NULL,
        created_at INTEGER NOT NULL,
        PRIMARY KEY(attempt_id, topic)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_topic_results_subject ON topic_results(subject_id, topic)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS revision_cards(
        id TEXT PRIMARY KEY,
        subject_id TEXT NOT NULL,
        topic TEXT NOT NULL,
        question_text TEXT NOT NULL,
        model_answer TEXT NOT NULL,
        marks INTEGER NOT NULL DEFAULT 3,
        source_attempt_id TEXT,
        source_question_id TEXT,
        created_at INTEGER NOT NULL,
        next_review_at INTEGER NOT NULL,
        interval_days INTEGER NOT NULL DEFAULT 0,
        reviews INTEGER NOT NULL DEFAULT 0,
        correct_count INTEGER NOT NULL DEFAULT 0,
        last_reviewed_at INTEGER
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_revision_due ON revision_cards(next_review_at)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_revision_source ON revision_cards(source_attempt_id, source_question_id)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS activity_log(
        id TEXT PRIMARY KEY,
        kind TEXT NOT NULL,
        subject_id TEXT,
        attempt_id TEXT,
        timestamp INTEGER NOT NULL,
        day TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_activity_day ON activity_log(day)',
    );
  }

  static Future<void> _createLogTable(Database db) async {
    await db.execute('''
      CREATE TABLE ai_logs(
        id TEXT PRIMARY KEY,
        paper_id TEXT,
        subject_id TEXT NOT NULL,
        kind TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        status TEXT NOT NULL,
        json TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_logs_paper ON ai_logs(paper_id, created_at DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_logs_created ON ai_logs(created_at DESC)',
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  // ------------------------------------------------------------- AI logs
  Future<void> saveLog(GenerationLog log) async {
    final db = await database;
    await db.insert(
      'ai_logs',
      {
        'id': log.id,
        'paper_id': log.paperId,
        'subject_id': log.subjectId,
        'kind': log.kind,
        'created_at': log.startedAtMs,
        'status': log.status.name,
        'json': log.encode(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<GenerationLog?> log(String id) async {
    final db = await database;
    final rows = await db.query('ai_logs', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return GenerationLog.decode(rows.first['json'] as String);
  }

  Future<List<GenerationLog>> logs({String? paperId, String? kind, int limit = 50}) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (paperId != null) {
      where.add('paper_id = ?');
      args.add(paperId);
    }
    if (kind != null) {
      where.add('kind = ?');
      args.add(kind);
    }
    final rows = await db.query(
      'ai_logs',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map((row) => GenerationLog.decode(row['json'] as String)).toList();
  }

  Future<GenerationLog?> latestLogForPaper(String paperId) async {
    final rows = await logs(paperId: paperId, limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> deleteLogsForPaper(String paperId) async {
    final db = await database;
    await db.delete('ai_logs', where: 'paper_id = ?', whereArgs: [paperId]);
  }

  // ---------------------------------------------------------------- papers
  Future<void> savePaper(Paper paper) async {
    final db = await database;
    await db.insert(
      'papers',
      {
        'id': paper.id,
        'subject_id': paper.subjectId,
        'paper_number': paper.paperNumber,
        'title': paper.title,
        'year': paper.year,
        'session': paper.session,
        'difficulty': paper.difficulty,
        'is_sample': paper.isSample ? 1 : 0,
        'status': paper.status,
        'total_marks': paper.totalMarks,
        'duration_minutes': paper.durationMinutes,
        'created_at': paper.createdAtMs == 0
            ? DateTime.now().millisecondsSinceEpoch
            : paper.createdAtMs,
        'json': paper.encode(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Paper>> papers({String? subjectId, int? paperNumber}) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (subjectId != null) {
      where.add('subject_id = ?');
      args.add(subjectId);
    }
    if (paperNumber != null) {
      where.add('paper_number = ?');
      args.add(paperNumber);
    }
    final rows = await db.query(
      'papers',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
    );
    return rows.map((row) => Paper.decode(row['json'] as String)).toList();
  }

  Future<Paper?> paper(String id) async {
    final db = await database;
    final rows = await db.query('papers', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return Paper.decode(rows.first['json'] as String);
  }

  Future<void> deletePaper(String id) async {
    final db = await database;
    await db.delete('papers', where: 'id = ?', whereArgs: [id]);
  }

  // -------------------------------------------------------------- attempts
  Future<void> saveAttempt(ExamAttempt attempt) async {
    final db = await database;
    await db.insert(
      'attempts',
      {
        'id': attempt.id,
        'paper_id': attempt.paperId,
        'subject_id': attempt.subjectId,
        'mode': attempt.mode == ExamMode.exam ? 'exam' : 'practice',
        'started_at': attempt.startedAtMs,
        'submitted_at': attempt.submittedAtMs,
        'total_marks': attempt.totalMarks,
        'score': attempt.score,
        'percentage': attempt.percentage,
        'json': attempt.encode(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<ExamAttempt?> attempt(String id) async {
    final db = await database;
    final rows = await db.query('attempts', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return ExamAttempt.decode(rows.first['json'] as String);
  }

  Future<List<ExamAttempt>> attempts({int limit = 100, String? subjectId}) async {
    final db = await database;
    final rows = await db.query(
      'attempts',
      where: subjectId == null ? null : 'subject_id = ?',
      whereArgs: subjectId == null ? null : [subjectId],
      orderBy: 'started_at DESC',
      limit: limit,
    );
    return rows.map((row) => ExamAttempt.decode(row['json'] as String)).toList();
  }

  Future<List<ExamAttempt>> submittedAttempts({int limit = 100}) async {
    final db = await database;
    final rows = await db.query(
      'attempts',
      where: 'submitted_at IS NOT NULL',
      orderBy: 'started_at DESC',
      limit: limit,
    );
    return rows.map((row) => ExamAttempt.decode(row['json'] as String)).toList();
  }

  Future<ExamAttempt?> activeExamAttempt() async {
    final db = await database;
    final rows = await db.query(
      'attempts',
      where: "mode = 'exam' AND submitted_at IS NULL",
      orderBy: 'started_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return ExamAttempt.decode(rows.first['json'] as String);
  }

  Future<void> deleteAttempt(String id) async {
    final db = await database;
    await db.delete('attempts', where: 'id = ?', whereArgs: [id]);
    await db.delete('proctor_events', where: 'attempt_id = ?', whereArgs: [id]);
    await db.delete('topic_results', where: 'attempt_id = ?', whereArgs: [id]);
  }

  // --------------------------------------------------------------- events
  Future<int> insertEvent(ProctorEvent event) async {
    final db = await database;
    return db.insert('proctor_events', {
      'attempt_id': event.attemptId,
      'timestamp_ms': event.timestampMs,
      'type': event.type,
      'severity': event.severity,
      'detail': event.detail,
      'risk_delta': event.riskDelta,
    });
  }

  Future<List<ProctorEvent>> events(String attemptId) async {
    final db = await database;
    final rows = await db.query(
      'proctor_events',
      where: 'attempt_id = ?',
      whereArgs: [attemptId],
      orderBy: 'timestamp_ms ASC, id ASC',
    );
    return rows
        .map((row) => ProctorEvent(
              id: row['id'] as int?,
              attemptId: row['attempt_id'] as String,
              timestampMs: row['timestamp_ms'] as int,
              type: row['type'] as String,
              severity: row['severity'] as String,
              detail: row['detail'] as String,
              riskDelta: (row['risk_delta'] as num).toDouble(),
            ))
        .toList();
  }

  // ------------------------------------------------------------- settings
  Future<Map<String, String>> allSettings() async {
    final db = await database;
    final rows = await db.query('settings');
    return {for (final row in rows) row['key'] as String: row['value'] as String};
  }

  Future<void> setSetting(String key, Object value) async {
    final db = await database;
    await db.insert(
      'settings',
      {'key': key, 'value': jsonEncode(value)},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<dynamic> getSetting(String key) async {
    final db = await database;
    final rows = await db.query('settings', where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    try {
      return jsonDecode(rows.first['value'] as String);
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------- topic results
  /// Replaces the stored topic scores for one attempt.
  Future<void> saveTopicResults(String attemptId, List<TopicResult> results) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('topic_results', where: 'attempt_id = ?', whereArgs: [attemptId]);
      final batch = txn.batch();
      for (final r in results) {
        batch.insert(
          'topic_results',
          {
            'attempt_id': attemptId,
            'subject_id': r.subjectId,
            'topic': r.topic,
            'awarded': r.awarded,
            'total': r.total,
            'created_at': r.createdAtMs,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<TopicResult>> topicResults({String? subjectId, String? attemptId}) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (subjectId != null) {
      where.add('subject_id = ?');
      args.add(subjectId);
    }
    if (attemptId != null) {
      where.add('attempt_id = ?');
      args.add(attemptId);
    }
    final rows = await db.query(
      'topic_results',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
    );
    return rows
        .map((row) => TopicResult(
              attemptId: row['attempt_id'] as String,
              subjectId: row['subject_id'] as String,
              topic: row['topic'] as String,
              awarded: (row['awarded'] as num).toDouble(),
              total: (row['total'] as num).round(),
              createdAtMs: (row['created_at'] as num).round(),
            ))
        .toList();
  }

  Future<bool> hasTopicResultsForAttempt(String attemptId) async {
    final db = await database;
    final rows = await db.query(
      'topic_results',
      columns: ['attempt_id'],
      where: 'attempt_id = ?',
      whereArgs: [attemptId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  // --------------------------------------------------------- revision bank
  Map<String, Object?> _revisionRow(RevisionCard card) => {
        'id': card.id,
        'subject_id': card.subjectId,
        'topic': card.topic,
        'question_text': card.questionText,
        'model_answer': card.modelAnswer,
        'marks': card.marks,
        'source_attempt_id': card.sourceAttemptId,
        'source_question_id': card.sourceQuestionId,
        'created_at': card.createdAtMs,
        'next_review_at': card.nextReviewAtMs,
        'interval_days': card.intervalDays,
        'reviews': card.reviews,
        'correct_count': card.correctCount,
        'last_reviewed_at': card.lastReviewedAtMs,
      };

  RevisionCard _revisionFromRow(Map<String, Object?> row) => RevisionCard(
        id: row['id'] as String,
        subjectId: row['subject_id'] as String,
        topic: row['topic'] as String,
        questionText: row['question_text'] as String,
        modelAnswer: row['model_answer'] as String,
        marks: (row['marks'] as num?)?.round() ?? 3,
        sourceAttemptId: row['source_attempt_id'] as String?,
        sourceQuestionId: row['source_question_id'] as String?,
        createdAtMs: (row['created_at'] as num).round(),
        nextReviewAtMs: (row['next_review_at'] as num).round(),
        intervalDays: (row['interval_days'] as num?)?.round() ?? 0,
        reviews: (row['reviews'] as num?)?.round() ?? 0,
        correctCount: (row['correct_count'] as num?)?.round() ?? 0,
        lastReviewedAtMs: (row['last_reviewed_at'] as num?)?.round(),
      );

  Future<void> saveRevisionCard(RevisionCard card) async {
    final db = await database;
    await db.insert(
      'revision_cards',
      _revisionRow(card),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<RevisionCard?> revisionCard(String id) async {
    final db = await database;
    final rows = await db.query(
      'revision_cards',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _revisionFromRow(rows.first);
  }

  Future<RevisionCard?> revisionCardBySource(String attemptId, String questionId) async {
    final db = await database;
    final rows = await db.query(
      'revision_cards',
      where: 'source_attempt_id = ? AND source_question_id = ?',
      whereArgs: [attemptId, questionId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _revisionFromRow(rows.first);
  }

  Future<List<RevisionCard>> revisionCards({int limit = 500}) async {
    final db = await database;
    final rows = await db.query(
      'revision_cards',
      orderBy: 'next_review_at ASC, created_at DESC',
      limit: limit,
    );
    return rows.map(_revisionFromRow).toList();
  }

  /// Cards due today or earlier. [now] is for tests.
  Future<List<RevisionCard>> dueRevisionCards({DateTime? now}) async {
    final db = await database;
    final day = now ?? DateTime.now();
    final endMs = DateTime(day.year, day.month, day.day, 23, 59, 59, 999)
        .millisecondsSinceEpoch;
    final rows = await db.query(
      'revision_cards',
      where: 'next_review_at <= ?',
      whereArgs: [endMs],
      orderBy: 'next_review_at ASC, created_at ASC',
    );
    return rows.map(_revisionFromRow).toList();
  }

  Future<void> deleteRevisionCard(String id) async {
    final db = await database;
    await db.delete('revision_cards', where: 'id = ?', whereArgs: [id]);
  }

  // ------------------------------------------------------------ study log
  /// Records one study activity (exam, practice or revision) for the streak
  /// and daily goal.
  Future<void> logActivity({
    required String kind,
    String? subjectId,
    String? attemptId,
    int? timestampMs,
  }) async {
    final db = await database;
    final stamp = timestampMs ?? DateTime.now().millisecondsSinceEpoch;
    final d = DateTime.fromMillisecondsSinceEpoch(stamp);
    final day = '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    await db.insert(
      'activity_log',
      {
        'id': 'act-$stamp-${DateTime.now().microsecondsSinceEpoch}',
        'kind': kind,
        'subject_id': subjectId,
        'attempt_id': attemptId,
        'timestamp': stamp,
        'day': day,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<int>> activityTimestamps() async {
    final db = await database;
    final rows = await db.query(
      'activity_log',
      columns: ['timestamp'],
      orderBy: 'timestamp ASC',
    );
    return rows.map((row) => (row['timestamp'] as num).round()).toList();
  }
}
