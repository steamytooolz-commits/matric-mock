import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../ai/thinking.dart';
import 'models.dart';

/// Local SQLite storage. No network, no cloud.
class AppDatabase {
  AppDatabase._();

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
      version: 2,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE papers(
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
          'CREATE INDEX idx_papers_subject ON papers(subject_id, paper_number, created_at DESC)',
        );
        await db.execute('''
          CREATE TABLE attempts(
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
          'CREATE INDEX idx_attempts_subject ON attempts(subject_id, started_at DESC)',
        );
        await db.execute(
          'CREATE INDEX idx_attempts_started ON attempts(started_at DESC)',
        );
        await db.execute('''
          CREATE TABLE proctor_events(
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
          'CREATE INDEX idx_events_attempt ON proctor_events(attempt_id, timestamp_ms)',
        );
        await db.execute('''
          CREATE TABLE settings(
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
        await _createLogTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createLogTable(db);
        }
      },
    );
    return _db!;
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
}
