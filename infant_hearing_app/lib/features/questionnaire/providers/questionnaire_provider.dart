import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/questionnaire_models.dart';
import '../models/questionnaire_data.dart';
import '../../../data/services/v2/app_firestore_service.dart';
import '../../../data/models/v2/screening.dart';
import '../../../shared/services/local_storage_service.dart';

class QuestionnaireProvider extends ChangeNotifier {
  final AppFirestoreService firestoreService;
  final LocalStorageService storage;

  QuestionnaireProvider({
    required this.firestoreService,
    required this.storage,
  }) {
    _loadFromStorage();
  }

  List<QuestionnaireSection> _sections = [];
  final Map<String, AnswerValue> _answers = {};
  int _currentSectionIndex = 0;
  bool _isCompleted = false;
  ScoringResult? _scoringResult;
  int _babyAgeMonths = 0;

  List<QuestionnaireSection> get sections => _sections;
  Map<String, AnswerValue> get answers => Map.unmodifiable(_answers);
  int get currentSectionIndex => _currentSectionIndex;
  bool get isCompleted => _isCompleted;
  ScoringResult? get scoringResult => _scoringResult;
  int get babyAgeMonths => _babyAgeMonths;

  String? _submitError;
  /// Non-null if the last [submit] failed to save to Firestore.
  String? get submitError => _submitError;

  bool _submitting = false;
  /// A [submit] is saving (it can take a few seconds online).
  bool get isSubmitting => _submitting;

  Screening? _lastSaved;
  /// The screening saved by the last successful [submit].
  Screening? get lastSaved => _lastSaved;

  QuestionnaireSection get currentSection => _sections[_currentSectionIndex];
  bool get isFirstSection => _currentSectionIndex == 0;
  bool get isLastSection => _currentSectionIndex == _sections.length - 1;

  double get overallProgress {
    if (_sections.isEmpty) return 0;
    final scoredQuestions = _sections
        .expand((s) => s.questions)
        .where((q) => q.scored)
        .toList();
    if (scoredQuestions.isEmpty) return 0;
    final answered = scoredQuestions
        .where((q) => _answers[q.id] != null && _answers[q.id] != AnswerValue.unanswered)
        .length;
    return answered / scoredQuestions.length;
  }

  int get answeredInCurrentSection {
    if (_sections.isEmpty) return 0;
    return currentSection.questions
        .where((q) =>
            _answers[q.id] != null &&
            _answers[q.id] != AnswerValue.unanswered)
        .length;
  }

  bool get currentSectionComplete {
    if (_sections.isEmpty) return false;
    return currentSection.questions
        .every((q) => _answers[q.id] != null && _answers[q.id] != AnswerValue.unanswered);
  }

  void initialize(int babyAgeMonths) {
    _babyAgeMonths = babyAgeMonths;
    _sections = QuestionnaireData.getSections(babyAgeMonths: babyAgeMonths);
    _answers.clear();
    _currentSectionIndex = 0;
    _isCompleted = false;
    _scoringResult = null;
    _lastSaved = null;
    _clearStorage();
    notifyListeners();
  }

  void answer(String questionId, AnswerValue value) {
    _answers[questionId] = value;
    notifyListeners();
  }

  AnswerValue getAnswer(String questionId) {
    return _answers[questionId] ?? AnswerValue.unanswered;
  }

  void nextSection() {
    if (!isLastSection) {
      _currentSectionIndex++;
      notifyListeners();
    }
  }

  void previousSection() {
    if (!isFirstSection) {
      _currentSectionIndex--;
      notifyListeners();
    }
  }

  /// Scores and saves the questionnaire. Returns the saved screening — its ID
  /// is fixed here so the PDF report can be stored under the same ID — or
  /// null when the save failed.
  Future<Screening?> submit({required String childId, required String conductedBy}) async {
    // A second tap while saving must not save the screening twice (that
    // also created duplicate follow-ups and referrals).
    if (_submitting) return null;
    _submitting = true;
    _scoringResult = _computeScore();
    _isCompleted = true;
    _saveToStorage();
    notifyListeners();

    Screening? saved;
    try {
      final answersMap = _answers.map((key, value) => MapEntry(key, value.toString()));
      
      final screening = Screening(
        screeningId: const Uuid().v4(),
        childId: childId,
        conductedBy: conductedBy,
        type: 'q',
        result: _scoringResult!.result.name, // 'pass', 'refer', 'monitor'
        date: DateTime.now(),
        qAnswers: answersMap,
        qScore: _scoringResult!.totalScore.toInt(),
        qRiskPct: _scoringResult!.riskPercentage,
        qAgeMonths: _babyAgeMonths,
      );
      
      await firestoreService.submitScreening(screening);
      _submitError = null;
      saved = screening;
      _lastSaved = screening;
    } catch (e) {
      // Result is still shown locally; surface the save failure so the UI
      // can tell the user the screening was NOT stored in the cloud.
      _submitError = e.toString();
      debugPrint('QuestionnaireProvider: failed to save screening: $e');
    } finally {
      _submitting = false;
      notifyListeners();
    }
    return saved;
  }

  ScoringResult _computeScore() => scoreAnswers(_sections, _answers);

  void reset() {
    _lastSaved = null;
    _answers.clear();
    _currentSectionIndex = 0;
    _isCompleted = false;
    _scoringResult = null;
    _clearStorage();
    notifyListeners();
  }

  // ── Persistence ──────────────────────────────────────────────────────────

  static const String _keyPrefix = 'questionnaire_';
  static const String _keyCompleted = '${_keyPrefix}completed';
  static const String _keyScoring = '${_keyPrefix}scoring';
  static const String _keyAge = '${_keyPrefix}age';

  void _saveToStorage() {
    storage.setBool(_keyCompleted, value: _isCompleted);
    storage.setInt(_keyAge, _babyAgeMonths);
    if (_scoringResult != null) {
      final map = {
        'totalScore': _scoringResult!.totalScore,
        'maxScore': _scoringResult!.maxScore,
        'riskPercentage': _scoringResult!.riskPercentage,
        'result': _scoringResult!.result.index,
        'sectionScores': _scoringResult!.sectionScores.map((k, v) => MapEntry(k.toString(), v)),
      };
      storage.setString(_keyScoring, jsonEncode(map));
    }
  }

  void _loadFromStorage() {
    _isCompleted = storage.getBool(_keyCompleted) ?? false;
    _babyAgeMonths = storage.getInt(_keyAge) ?? 0;
    final scoringStr = storage.getString(_keyScoring);
    if (scoringStr != null) {
      try {
        final map = jsonDecode(scoringStr) as Map<String, dynamic>;
        _scoringResult = ScoringResult(
          totalScore: (map['totalScore'] as num).toDouble(),
          maxScore: (map['maxScore'] as num).toDouble(),
          riskPercentage: (map['riskPercentage'] as num).toDouble(),
          result: RiskResult.values[map['result'] as int],
          sectionScores: (map['sectionScores'] as Map<String, dynamic>).map(
            (k, v) => MapEntry(int.parse(k), (v as num).toDouble()),
          ),
        );
        // Also re-initialize sections if we have age
        if (_babyAgeMonths > 0) {
          _sections = QuestionnaireData.getSections(babyAgeMonths: _babyAgeMonths);
        }
      } catch (e) {
        debugPrint('QuestionnaireProvider: Error loading scoring result: $e');
      }
    }
  }

  void _clearStorage() {
    storage.remove(_keyCompleted);
    storage.remove(_keyScoring);
    storage.remove(_keyAge);
  }
}