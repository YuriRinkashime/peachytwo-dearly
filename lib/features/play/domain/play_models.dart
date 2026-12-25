import 'package:material_ui/material_ui.dart';

// -----------------------------------------------------------------------------
// 1. Daily Question Domain Models
// -----------------------------------------------------------------------------

enum DailyPromptCategory {
  sweet(dbValue: 'sweet', label: 'Sweet', emoji: '🍓'),
  deep(dbValue: 'deep', label: 'Deep', emoji: '🌙'),
  playful(dbValue: 'playful', label: 'Playful', emoji: '✨'),
  future(dbValue: 'future', label: 'Future', emoji: '💌');

  const DailyPromptCategory({
    required this.dbValue,
    required this.label,
    required this.emoji,
  });

  final String dbValue;
  final String label;
  final String emoji;

  static DailyPromptCategory fromDbValue(String? value) {
    for (final category in DailyPromptCategory.values) {
      if (category.dbValue == value) return category;
    }
    return DailyPromptCategory.sweet;
  }
}

enum DailyPromptState {
  /// Current user has not answered yet (neither answered, or only partner has).
  unanswered,

  /// Current user answered, waiting for partner to unlock the reveal.
  waitingForPartner,

  /// Both partners have answered; both answers are unlocked and visible.
  revealed,
}

@immutable
class DailyAnswer {
  const DailyAnswer({
    required this.id,
    required this.couplePromptId,
    required this.coupleId,
    required this.userId,
    required this.answerText,
    required this.createdAt,
  });

  static const int maxAnswerLength = 500;

  final String id;
  final String couplePromptId;
  final String coupleId;
  final String userId;
  final String answerText;
  final DateTime createdAt;

  factory DailyAnswer.fromJson(Map<String, dynamic> json) {
    return DailyAnswer(
      id: json['id'] as String,
      couplePromptId: json['couple_prompt_id'] as String,
      coupleId: json['couple_id'] as String,
      userId: json['user_id'] as String,
      answerText: (json['answer_text'] as String).trim(),
      createdAt: _parseTimestamp(json['created_at']),
    );
  }
}

@immutable
class DailyPromptEntry {
  const DailyPromptEntry({
    required this.id,
    required this.coupleId,
    required this.promptDate,
    required this.promptId,
    required this.promptText,
    required this.category,
    this.coupleTypeFilter = 'all',
    this.partnerAAnsweredAt,
    this.partnerBAnsweredAt,
    this.bothAnsweredAt,
    required this.createdAt,
    this.answers = const [],
  });

  final String id;
  final String coupleId;
  final DateTime promptDate;
  final int promptId;
  final String promptText;
  final DailyPromptCategory category;
  final String coupleTypeFilter;
  final DateTime? partnerAAnsweredAt;
  final DateTime? partnerBAnsweredAt;
  final DateTime? bothAnsweredAt;
  final DateTime createdAt;
  final List<DailyAnswer> answers;

  bool get isRevealed => bothAnsweredAt != null;

  DailyAnswer? answerFor(String? userId) {
    if (userId == null) return null;
    for (final answer in answers) {
      if (answer.userId == userId) return answer;
    }
    return null;
  }

  DailyAnswer? partnerAnswerFor(String? myUserId) {
    if (myUserId == null) return null;
    for (final answer in answers) {
      if (answer.userId != myUserId) return answer;
    }
    return null;
  }

  bool hasUserAnswered({
    required String? userId,
    String? partnerAId,
    String? partnerBId,
  }) {
    if (userId == null) return false;
    if (answerFor(userId) != null) return true;
    if (partnerAId != null && userId == partnerAId) {
      return partnerAAnsweredAt != null;
    }
    if (partnerBId != null && userId == partnerBId) {
      return partnerBAnsweredAt != null;
    }
    return false;
  }

  bool hasPartnerAnswered({
    required String? myUserId,
    String? partnerAId,
    String? partnerBId,
  }) {
    if (myUserId == null) return false;
    if (partnerAnswerFor(myUserId) != null) return true;
    if (partnerAId != null && myUserId == partnerAId) {
      return partnerBAnsweredAt != null;
    }
    if (partnerBId != null && myUserId == partnerBId) {
      return partnerAAnsweredAt != null;
    }
    return false;
  }

  DailyPromptState stateFor({
    required String? myUserId,
    String? partnerAId,
    String? partnerBId,
  }) {
    if (isRevealed) return DailyPromptState.revealed;
    if (hasUserAnswered(
      userId: myUserId,
      partnerAId: partnerAId,
      partnerBId: partnerBId,
    )) {
      return DailyPromptState.waitingForPartner;
    }
    return DailyPromptState.unanswered;
  }

  factory DailyPromptEntry.fromJson(Map<String, dynamic> json) {
    final bankRaw = json['daily_prompt_bank'];
    final bank = bankRaw is Map<String, dynamic>
        ? bankRaw
        : (bankRaw is Map ? Map<String, dynamic>.from(bankRaw) : null);

    final answersRaw = json['daily_question_answers'];
    final answers = <DailyAnswer>[];
    if (answersRaw is List) {
      for (final item in answersRaw) {
        if (item is Map<String, dynamic>) {
          answers.add(DailyAnswer.fromJson(item));
        } else if (item is Map) {
          answers.add(DailyAnswer.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    return DailyPromptEntry(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      promptDate: _parseDateOnly(json['prompt_date']),
      promptId: (json['prompt_id'] as num).toInt(),
      promptText:
          ((bank?['prompt_text'] ?? json['prompt_text']) as String?)?.trim() ??
          'What made you smile today?',
      category: DailyPromptCategory.fromDbValue(
        (bank?['category'] ?? json['category']) as String?,
      ),
      coupleTypeFilter:
          ((bank?['couple_type_filter'] ?? json['couple_type_filter'])
              as String?) ??
          'all',
      partnerAAnsweredAt: _parseNullableTimestamp(
        json['partner_a_answered_at'],
      ),
      partnerBAnsweredAt: _parseNullableTimestamp(
        json['partner_b_answered_at'],
      ),
      bothAnsweredAt: _parseNullableTimestamp(json['both_answered_at']),
      createdAt: _parseTimestamp(json['created_at']),
      answers: List.unmodifiable(answers),
    );
  }

  DailyPromptEntry copyWith({
    DateTime? partnerAAnsweredAt,
    DateTime? partnerBAnsweredAt,
    DateTime? bothAnsweredAt,
    List<DailyAnswer>? answers,
  }) {
    return DailyPromptEntry(
      id: id,
      coupleId: coupleId,
      promptDate: promptDate,
      promptId: promptId,
      promptText: promptText,
      category: category,
      coupleTypeFilter: coupleTypeFilter,
      partnerAAnsweredAt: partnerAAnsweredAt ?? this.partnerAAnsweredAt,
      partnerBAnsweredAt: partnerBAnsweredAt ?? this.partnerBAnsweredAt,
      bothAnsweredAt: bothAnsweredAt ?? this.bothAnsweredAt,
      createdAt: createdAt,
      answers: answers ?? this.answers,
    );
  }
}

// -----------------------------------------------------------------------------
// 2. Couple Streak Domain Model & Pure Streak Math
// -----------------------------------------------------------------------------

@immutable
class CoupleStreak {
  const CoupleStreak({
    required this.coupleId,
    required this.currentStreak,
    required this.longestStreak,
    this.lastCompletedDate,
    required this.updatedAt,
  });

  final String coupleId;
  final int currentStreak;
  final int longestStreak;
  final DateTime? lastCompletedDate;
  final DateTime updatedAt;

  factory CoupleStreak.empty(String coupleId) {
    return CoupleStreak(
      coupleId: coupleId,
      currentStreak: 0,
      longestStreak: 0,
      lastCompletedDate: null,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }

  factory CoupleStreak.fromJson(Map<String, dynamic> json) {
    final lastDateRaw = json['last_completed_date'];
    return CoupleStreak(
      coupleId: json['couple_id'] as String,
      currentStreak: (json['current_streak'] as num?)?.toInt() ?? 0,
      longestStreak: (json['longest_streak'] as num?)?.toInt() ?? 0,
      lastCompletedDate: lastDateRaw == null
          ? null
          : _parseDateOnly(lastDateRaw),
      updatedAt: _parseTimestamp(json['updated_at']),
    );
  }

  CoupleStreak copyWith({
    int? currentStreak,
    int? longestStreak,
    DateTime? lastCompletedDate,
    DateTime? updatedAt,
  }) {
    return CoupleStreak(
      coupleId: coupleId,
      currentStreak: currentStreak ?? this.currentStreak,
      longestStreak: longestStreak ?? this.longestStreak,
      lastCompletedDate: lastCompletedDate ?? this.lastCompletedDate,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

abstract final class StreakCalculator {
  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static int dayDifference(DateTime from, DateTime to) {
    final a = DateTime.utc(from.year, from.month, from.day);
    final b = DateTime.utc(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }

  /// Applies a completed daily prompt on [promptDate] using the exact same
  /// consecutive-day rules enforced by `submit_daily_answer` in Postgres.
  static CoupleStreak applyCompletion({
    required CoupleStreak current,
    required DateTime promptDate,
    DateTime? now,
  }) {
    final targetDate = dateOnly(promptDate);
    final lastDate = current.lastCompletedDate == null
        ? null
        : dateOnly(current.lastCompletedDate!);

    late final int nextCurrent;
    late final DateTime nextLastDate;

    if (lastDate == null) {
      nextCurrent = 1;
      nextLastDate = targetDate;
    } else {
      final delta = dayDifference(lastDate, targetDate);
      if (delta == 0) {
        nextCurrent = current.currentStreak < 1 ? 1 : current.currentStreak;
        nextLastDate = lastDate;
      } else if (delta == 1) {
        nextCurrent = current.currentStreak + 1;
        nextLastDate = targetDate;
      } else if (delta > 1) {
        nextCurrent = 1;
        nextLastDate = targetDate;
      } else {
        // Older catch-up day does not regress an existing streak.
        nextCurrent = current.currentStreak;
        nextLastDate = lastDate;
      }
    }

    final nextLongest = nextCurrent > current.longestStreak
        ? nextCurrent
        : current.longestStreak;

    return current.copyWith(
      currentStreak: nextCurrent,
      longestStreak: nextLongest,
      lastCompletedDate: nextLastDate,
      updatedAt: (now ?? DateTime.now()).toUtc(),
    );
  }

  /// Returns the live display streak on [today]: stays active if the couple
  /// completed today or yesterday, and shows 0 if a full day was missed.
  static int effectiveCurrentStreak({
    required CoupleStreak streak,
    required DateTime today,
  }) {
    if (streak.currentStreak <= 0 || streak.lastCompletedDate == null) {
      return 0;
    }
    final delta = dayDifference(streak.lastCompletedDate!, today);
    if (delta <= 1) return streak.currentStreak;
    return 0;
  }
}

// -----------------------------------------------------------------------------
// 3. "Who's More Likely To?" Domain Models
// -----------------------------------------------------------------------------

enum LikelyRoundState { unvoted, waitingForPartner, revealed }

/// Maximum number of unanswered ("open") Most Likely rounds allowed at once
/// to prevent round spam. Mirrors `create_likely_round` in Postgres.
const int kMaxOpenLikelyRounds = 3;

/// Maximum number of preset Most Likely rounds per rolling 1-hour window
/// before a gentle cooldown kicks in. Mirrors `create_likely_round` in Postgres.
const int kMaxLikelyPresetsPerHour = 3;
const Duration kLikelyPresetCooldownWindow = Duration(hours: 1);

int countOpenLikelyRounds(List<LikelyRound> rounds) =>
    rounds.where((r) => !r.isRevealed).length;

bool canCreateLikelyRound(List<LikelyRound> rounds) =>
    countOpenLikelyRounds(rounds) < kMaxOpenLikelyRounds;

/// Returns the remaining cooldown before the couple can generate another
/// preset Most Likely round, or [Duration.zero] when a fresh preset is ready.
Duration likelyPresetCooldownRemaining(
  List<LikelyRound> rounds, {
  DateTime? now,
}) {
  final current = (now ?? DateTime.now()).toUtc();
  final cutoff = current.subtract(kLikelyPresetCooldownWindow);
  final recentPresets = rounds
      .where((r) => r.isPreset && r.createdAt.toUtc().isAfter(cutoff))
      .toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  if (recentPresets.length < kMaxLikelyPresetsPerHour) {
    return Duration.zero;
  }

  final oldestInQuota = recentPresets[kMaxLikelyPresetsPerHour - 1].createdAt
      .toUtc();
  final unlocksAt = oldestInQuota.add(kLikelyPresetCooldownWindow);
  final remaining = unlocksAt.difference(current);
  return remaining.isNegative ? Duration.zero : remaining;
}

/// Parses `PRESET_HOURLY_COOLDOWN:<seconds>` from a Postgres RPC error message.
int? parseLikelyPresetCooldownSeconds(String errorMessage) {
  final match = RegExp(r'PRESET_HOURLY_COOLDOWN:(\d+)').firstMatch(errorMessage);
  if (match == null) return null;
  return int.tryParse(match.group(1)!);
}

@immutable
class LikelyVote {
  const LikelyVote({
    required this.id,
    required this.roundId,
    required this.coupleId,
    required this.voterId,
    this.pickedUserId,
    this.isNobody = false,
    required this.votedAt,
  });

  final String id;
  final String roundId;
  final String coupleId;
  final String voterId;
  final String? pickedUserId;
  final bool isNobody;
  final DateTime votedAt;

  bool matchesChoice(LikelyVote other) {
    if (isNobody || other.isNobody) {
      return isNobody && other.isNobody;
    }
    return pickedUserId != null && pickedUserId == other.pickedUserId;
  }

  factory LikelyVote.fromJson(Map<String, dynamic> json) {
    final picked = json['picked_user_id'] as String?;
    final isNobody = (json['is_nobody'] as bool?) ?? (picked == null);
    return LikelyVote(
      id: json['id'] as String,
      roundId: json['round_id'] as String,
      coupleId: json['couple_id'] as String,
      voterId: json['voter_id'] as String,
      pickedUserId: isNobody ? null : picked,
      isNobody: isNobody,
      votedAt: _parseTimestamp(json['voted_at']),
    );
  }
}

@immutable
class LikelyRound {
  const LikelyRound({
    required this.id,
    required this.coupleId,
    required this.promptText,
    this.isPreset = true,
    this.createdBy,
    this.bothVotedAt,
    required this.createdAt,
    this.votes = const [],
  });

  static const int maxPromptLength = 160;

  final String id;
  final String coupleId;
  final String promptText;
  final bool isPreset;
  final String? createdBy;
  final DateTime? bothVotedAt;
  final DateTime createdAt;
  final List<LikelyVote> votes;

  bool get isRevealed => bothVotedAt != null;

  LikelyVote? voteFor(String? userId) {
    if (userId == null) return null;
    for (final vote in votes) {
      if (vote.voterId == userId) return vote;
    }
    return null;
  }

  LikelyVote? partnerVoteFor(String? myUserId) {
    if (myUserId == null) return null;
    for (final vote in votes) {
      if (vote.voterId != myUserId) return vote;
    }
    return null;
  }

  LikelyRoundState stateFor(String? myUserId) {
    if (isRevealed) return LikelyRoundState.revealed;
    if (voteFor(myUserId) != null) return LikelyRoundState.waitingForPartner;
    return LikelyRoundState.unvoted;
  }

  /// Returns `true` when both partners voted for the same option (including
  /// when both picked "Nobody"), `false` when they disagreed, or `null` if
  /// not yet revealed.
  bool? get agreed {
    if (!isRevealed || votes.length < 2) return null;
    return votes[0].matchesChoice(votes[1]);
  }

  bool get agreedOnNobody => agreed == true && votes.first.isNobody;

  /// Returns the unanimously picked user ID when [agreed] is `true` and the
  /// agreed pick was a partner (null when both picked Nobody).
  String? get agreedPickedUserId {
    if (agreed != true || votes.first.isNobody) return null;
    return votes.first.pickedUserId;
  }

  factory LikelyRound.fromJson(Map<String, dynamic> json) {
    final votesRaw = json['likely_votes'];
    final votes = <LikelyVote>[];
    if (votesRaw is List) {
      for (final item in votesRaw) {
        if (item is Map<String, dynamic>) {
          votes.add(LikelyVote.fromJson(item));
        } else if (item is Map) {
          votes.add(LikelyVote.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    return LikelyRound(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      promptText: (json['prompt_text'] as String).trim(),
      isPreset: (json['is_preset'] as bool?) ?? true,
      createdBy: json['created_by'] as String?,
      bothVotedAt: _parseNullableTimestamp(json['both_voted_at']),
      createdAt: _parseTimestamp(json['created_at']),
      votes: List.unmodifiable(votes),
    );
  }

  LikelyRound copyWith({
    DateTime? bothVotedAt,
    List<LikelyVote>? votes,
  }) {
    return LikelyRound(
      id: id,
      coupleId: coupleId,
      promptText: promptText,
      isPreset: isPreset,
      createdBy: createdBy,
      bothVotedAt: bothVotedAt ?? this.bothVotedAt,
      createdAt: createdAt,
      votes: votes ?? this.votes,
    );
  }
}

@immutable
class LikelyAgreementSummary {
  const LikelyAgreementSummary({
    required this.revealedCount,
    required this.agreedCount,
  });

  final int revealedCount;
  final int agreedCount;

  int get agreementPercent =>
      revealedCount == 0 ? 0 : ((agreedCount / revealedCount) * 100).round();

  factory LikelyAgreementSummary.fromRounds(List<LikelyRound> rounds) {
    var revealed = 0;
    var agreed = 0;
    for (final round in rounds) {
      final match = round.agreed;
      if (match != null) {
        revealed++;
        if (match) agreed++;
      }
    }
    return LikelyAgreementSummary(
      revealedCount: revealed,
      agreedCount: agreed,
    );
  }
}

// -----------------------------------------------------------------------------
// 4. "Know Me Trivia" Domain Models & Scoring
// -----------------------------------------------------------------------------

@immutable
class CoupleTrivia {
  const CoupleTrivia({
    required this.id,
    required this.coupleId,
    required this.authorId,
    required this.questionText,
    required this.options,
    required this.correctIndex,
    this.guessedBy,
    this.guessedIndex,
    this.isCorrect,
    this.answeredAt,
    required this.createdAt,
  });

  static const int maxQuestionLength = 160;
  static const int maxOptionLength = 80;
  static const int requiredOptionCount = 3;

  final String id;
  final String coupleId;
  final String authorId;
  final String questionText;
  final List<String> options;
  final int correctIndex;
  final String? guessedBy;
  final int? guessedIndex;
  final bool? isCorrect;
  final DateTime? answeredAt;
  final DateTime createdAt;

  bool get isAnswered => answeredAt != null;

  bool isAuthoredBy(String? userId) => userId != null && authorId == userId;

  bool canAnswer(String? userId) =>
      userId != null && !isAnswered && authorId != userId;

  factory CoupleTrivia.fromJson(Map<String, dynamic> json) {
    final optionsRaw = json['options'];
    final parsedOptions = <String>[];
    if (optionsRaw is List) {
      for (final item in optionsRaw) {
        parsedOptions.add(item.toString().trim());
      }
    }

    return CoupleTrivia(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      authorId: json['author_id'] as String,
      questionText: (json['question_text'] as String).trim(),
      options: List.unmodifiable(parsedOptions),
      correctIndex: (json['correct_index'] as num).toInt(),
      guessedBy: json['guessed_by'] as String?,
      guessedIndex: (json['guessed_index'] as num?)?.toInt(),
      isCorrect: json['is_correct'] as bool?,
      answeredAt: _parseNullableTimestamp(json['answered_at']),
      createdAt: _parseTimestamp(json['created_at']),
    );
  }

  CoupleTrivia copyWith({
    String? guessedBy,
    int? guessedIndex,
    bool? isCorrect,
    DateTime? answeredAt,
  }) {
    return CoupleTrivia(
      id: id,
      coupleId: coupleId,
      authorId: authorId,
      questionText: questionText,
      options: options,
      correctIndex: correctIndex,
      guessedBy: guessedBy ?? this.guessedBy,
      guessedIndex: guessedIndex ?? this.guessedIndex,
      isCorrect: isCorrect ?? this.isCorrect,
      answeredAt: answeredAt ?? this.answeredAt,
      createdAt: createdAt,
    );
  }
}

@immutable
class TriviaScoreSummary {
  const TriviaScoreSummary({
    required this.totalAnswered,
    required this.totalCorrect,
    required this.myAnswered,
    required this.myCorrect,
    required this.partnerAnswered,
    required this.partnerCorrect,
    required this.pendingForMe,
    required this.pendingForPartner,
  });

  final int totalAnswered;
  final int totalCorrect;
  final int myAnswered;
  final int myCorrect;
  final int partnerAnswered;
  final int partnerCorrect;
  final int pendingForMe;
  final int pendingForPartner;

  int get accuracyPercent =>
      totalAnswered == 0 ? 0 : ((totalCorrect / totalAnswered) * 100).round();

  factory TriviaScoreSummary.compute(
    List<CoupleTrivia> items, {
    required String? myUserId,
  }) {
    var totalAnswered = 0;
    var totalCorrect = 0;
    var myAnswered = 0;
    var myCorrect = 0;
    var partnerAnswered = 0;
    var partnerCorrect = 0;
    var pendingForMe = 0;
    var pendingForPartner = 0;

    for (final item in items) {
      if (item.isAnswered) {
        totalAnswered++;
        final right = item.isCorrect == true;
        if (right) totalCorrect++;
        if (myUserId != null && item.guessedBy == myUserId) {
          myAnswered++;
          if (right) myCorrect++;
        } else if (item.guessedBy != null) {
          partnerAnswered++;
          if (right) partnerCorrect++;
        }
      } else if (myUserId != null) {
        if (item.authorId == myUserId) {
          pendingForPartner++;
        } else {
          pendingForMe++;
        }
      }
    }

    return TriviaScoreSummary(
      totalAnswered: totalAnswered,
      totalCorrect: totalCorrect,
      myAnswered: myAnswered,
      myCorrect: myCorrect,
      partnerAnswered: partnerAnswered,
      partnerCorrect: partnerCorrect,
      pendingForMe: pendingForMe,
      pendingForPartner: pendingForPartner,
    );
  }
}

// -----------------------------------------------------------------------------
// 5. Timed 2-Hour Drop Window Math (Mirrors `utc_two_hour_slot_key` in Postgres)
// -----------------------------------------------------------------------------

abstract final class PlayDropWindow {
  static const Duration windowDuration = Duration(hours: 2);

  /// Returns the UTC start timestamp of the 2-hour drop window containing [ts].
  static DateTime windowStartFor(DateTime ts) {
    final utc = ts.toUtc();
    final bucketHour = (utc.hour ~/ 2) * 2;
    return DateTime.utc(utc.year, utc.month, utc.day, bucketHour);
  }

  /// Deterministic 2-hour UTC window key: `YYYY-MM-DD-H{00,02,...,22}`.
  static String slotKeyFor(DateTime ts) {
    final start = windowStartFor(ts);
    final yyyy = start.year.toString().padLeft(4, '0');
    final mm = start.month.toString().padLeft(2, '0');
    final dd = start.day.toString().padLeft(2, '0');
    final hh = start.hour.toString().padLeft(2, '0');
    return '$yyyy-$mm-$dd-H$hh';
  }

  /// Returns the UTC timestamp when the next 2-hour pack unlocks.
  static DateTime nextDropAt(DateTime ts) {
    return windowStartFor(ts).add(windowDuration);
  }

  /// Remaining time until the next 2-hour pack unlocks.
  static Duration timeUntilNextDrop(DateTime now) {
    final remaining = nextDropAt(now).difference(now.toUtc());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  /// Friendly compact countdown label (e.g. `"1h 24m"`, `"42m"`, `"< 1m"`).
  static String formatCountdown(Duration remaining) {
    if (remaining <= Duration.zero) return '0m';
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes.remainder(60);
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    if (minutes > 0) {
      return '${minutes}m';
    }
    return '< 1m';
  }
}

// -----------------------------------------------------------------------------
// 6. "This or That" — 2-Hour Sync Drop Domain Models
// -----------------------------------------------------------------------------

enum TotCategory {
  cozy(dbValue: 'cozy', label: 'Cozy', emoji: '🧸'),
  food(dbValue: 'food', label: 'Food', emoji: '🍓'),
  travel(dbValue: 'travel', label: 'Travel', emoji: '✈️'),
  chaotic(dbValue: 'chaotic', label: 'Chaotic', emoji: '⚡'),
  dateNight(dbValue: 'date_night', label: 'Date Night', emoji: '🕯️');

  const TotCategory({
    required this.dbValue,
    required this.label,
    required this.emoji,
  });

  final String dbValue;
  final String label;
  final String emoji;

  static TotCategory fromDbValue(String? value) {
    for (final category in TotCategory.values) {
      if (category.dbValue == value) return category;
    }
    return TotCategory.cozy;
  }
}

enum TotSessionState {
  /// Current user hasn't finished picking all 5 choices yet.
  playing,

  /// Current user submitted all 5 choices; waiting on partner to unlock reveal.
  waitingForPartner,

  /// Both partners completed the pack; Sync % and comparisons are unlocked.
  revealed,
}

@immutable
class TotPrompt {
  const TotPrompt({
    required this.id,
    required this.optionA,
    required this.optionB,
    required this.emojiA,
    required this.emojiB,
    required this.category,
  });

  final String id;
  final String optionA;
  final String optionB;
  final String emojiA;
  final String emojiB;
  final TotCategory category;

  String labelForChoice(String choice) => choice == 'a' ? optionA : optionB;
  String emojiForChoice(String choice) => choice == 'a' ? emojiA : emojiB;

  factory TotPrompt.fromJson(Map<String, dynamic> json) {
    return TotPrompt(
      id: json['id'] as String,
      optionA: (json['option_a'] as String).trim(),
      optionB: (json['option_b'] as String).trim(),
      emojiA: ((json['emoji_a'] as String?) ?? '🍓').trim(),
      emojiB: ((json['emoji_b'] as String?) ?? '🍑').trim(),
      category: TotCategory.fromDbValue(json['category'] as String?),
    );
  }
}

@immutable
class TotAnswer {
  const TotAnswer({
    required this.id,
    required this.sessionId,
    required this.coupleId,
    required this.userId,
    required this.answers,
    required this.createdAt,
  });

  final String id;
  final String sessionId;
  final String coupleId;
  final String userId;

  /// Map of `promptId -> 'a' | 'b'`.
  final Map<String, String> answers;
  final DateTime createdAt;

  factory TotAnswer.fromJson(Map<String, dynamic> json) {
    final rawAnswers = json['answers'];
    final parsed = <String, String>{};
    if (rawAnswers is Map) {
      for (final entry in rawAnswers.entries) {
        final key = entry.key.toString();
        final value = entry.value?.toString().toLowerCase().trim() ?? '';
        if (value == 'a' || value == 'b') {
          parsed[key] = value;
        }
      }
    }
    return TotAnswer(
      id: json['id'] as String,
      sessionId: json['session_id'] as String,
      coupleId: json['couple_id'] as String,
      userId: json['user_id'] as String,
      answers: Map.unmodifiable(parsed),
      createdAt: _parseTimestamp(json['created_at']),
    );
  }
}

@immutable
class TotPromptComparison {
  const TotPromptComparison({
    required this.prompt,
    required this.myChoice,
    required this.partnerChoice,
  });

  final TotPrompt prompt;
  final String myChoice;
  final String partnerChoice;

  bool get isMatch => myChoice == partnerChoice;
}

@immutable
class TotSyncSummary {
  const TotSyncSummary({
    required this.matchedCount,
    required this.totalCount,
    required this.syncPercent,
    required this.comparisons,
  });

  final int matchedCount;
  final int totalCount;
  final int syncPercent;
  final List<TotPromptComparison> comparisons;

  int get differenceCount => totalCount - matchedCount;

  /// Pure Sync % calculation across all answered prompts.
  factory TotSyncSummary.compute({
    required List<TotPrompt> prompts,
    required Map<String, String> myAnswers,
    required Map<String, String> partnerAnswers,
  }) {
    final comparisons = <TotPromptComparison>[];
    var matched = 0;

    for (final prompt in prompts) {
      final mine = myAnswers[prompt.id];
      final theirs = partnerAnswers[prompt.id];
      if (mine == null || theirs == null) continue;
      final comp = TotPromptComparison(
        prompt: prompt,
        myChoice: mine,
        partnerChoice: theirs,
      );
      comparisons.add(comp);
      if (comp.isMatch) matched++;
    }

    final total = comparisons.length;
    final percent = total == 0 ? 0 : ((matched / total) * 100).round();

    return TotSyncSummary(
      matchedCount: matched,
      totalCount: total,
      syncPercent: percent,
      comparisons: List.unmodifiable(comparisons),
    );
  }
}

@immutable
class TotSession {
  const TotSession({
    required this.id,
    required this.coupleId,
    required this.slotKey,
    required this.promptIds,
    this.prompts = const [],
    this.partnerACompletedAt,
    this.partnerBCompletedAt,
    this.bothCompletedAt,
    required this.createdAt,
    this.answers = const [],
  });

  static const int packSize = 5;

  final String id;
  final String coupleId;
  final String slotKey;
  final List<String> promptIds;
  final List<TotPrompt> prompts;
  final DateTime? partnerACompletedAt;
  final DateTime? partnerBCompletedAt;
  final DateTime? bothCompletedAt;
  final DateTime createdAt;
  final List<TotAnswer> answers;

  bool get isRevealed => bothCompletedAt != null;

  TotAnswer? answerFor(String? userId) {
    if (userId == null) return null;
    for (final answer in answers) {
      if (answer.userId == userId) return answer;
    }
    return null;
  }

  TotAnswer? partnerAnswerFor(String? myUserId) {
    if (myUserId == null) return null;
    for (final answer in answers) {
      if (answer.userId != myUserId) return answer;
    }
    return null;
  }

  bool hasUserCompleted({
    required String? userId,
    String? partnerAId,
    String? partnerBId,
  }) {
    if (userId == null) return false;
    if (answerFor(userId) != null) return true;
    if (partnerAId != null && userId == partnerAId) {
      return partnerACompletedAt != null;
    }
    if (partnerBId != null && userId == partnerBId) {
      return partnerBCompletedAt != null;
    }
    return false;
  }

  bool hasPartnerCompleted({
    required String? myUserId,
    String? partnerAId,
    String? partnerBId,
  }) {
    if (myUserId == null) return false;
    if (partnerAnswerFor(myUserId) != null) return true;
    if (partnerAId != null && myUserId == partnerAId) {
      return partnerBCompletedAt != null;
    }
    if (partnerBId != null && myUserId == partnerBId) {
      return partnerACompletedAt != null;
    }
    return false;
  }

  TotSessionState stateFor({
    required String? myUserId,
    String? partnerAId,
    String? partnerBId,
  }) {
    if (isRevealed) return TotSessionState.revealed;
    if (hasUserCompleted(
      userId: myUserId,
      partnerAId: partnerAId,
      partnerBId: partnerBId,
    )) {
      return TotSessionState.waitingForPartner;
    }
    return TotSessionState.playing;
  }

  TotSyncSummary? syncSummaryFor(String? myUserId) {
    if (!isRevealed) return null;
    final myAns = answerFor(myUserId);
    final partnerAns = partnerAnswerFor(myUserId);
    if (myAns == null || partnerAns == null) return null;
    return TotSyncSummary.compute(
      prompts: prompts,
      myAnswers: myAns.answers,
      partnerAnswers: partnerAns.answers,
    );
  }

  factory TotSession.fromJson(
    Map<String, dynamic> json, {
    List<TotPrompt> prompts = const [],
  }) {
    final idsRaw = json['prompt_ids'];
    final promptIds = <String>[];
    if (idsRaw is List) {
      for (final item in idsRaw) {
        promptIds.add(item.toString());
      }
    }

    final answersRaw = json['couple_tot_answers'];
    final answers = <TotAnswer>[];
    if (answersRaw is List) {
      for (final item in answersRaw) {
        if (item is Map<String, dynamic>) {
          answers.add(TotAnswer.fromJson(item));
        } else if (item is Map) {
          answers.add(TotAnswer.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    return TotSession(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      slotKey: (json['slot_key'] as String).trim(),
      promptIds: List.unmodifiable(promptIds),
      prompts: List.unmodifiable(prompts),
      partnerACompletedAt: _parseNullableTimestamp(
        json['partner_a_completed_at'],
      ),
      partnerBCompletedAt: _parseNullableTimestamp(
        json['partner_b_completed_at'],
      ),
      bothCompletedAt: _parseNullableTimestamp(json['both_completed_at']),
      createdAt: _parseTimestamp(json['created_at']),
      answers: List.unmodifiable(answers),
    );
  }

  TotSession copyWith({
    List<TotPrompt>? prompts,
    DateTime? partnerACompletedAt,
    DateTime? partnerBCompletedAt,
    DateTime? bothCompletedAt,
    List<TotAnswer>? answers,
  }) {
    return TotSession(
      id: id,
      coupleId: coupleId,
      slotKey: slotKey,
      promptIds: promptIds,
      prompts: prompts ?? this.prompts,
      partnerACompletedAt: partnerACompletedAt ?? this.partnerACompletedAt,
      partnerBCompletedAt: partnerBCompletedAt ?? this.partnerBCompletedAt,
      bothCompletedAt: bothCompletedAt ?? this.bothCompletedAt,
      createdAt: createdAt,
      answers: answers ?? this.answers,
    );
  }
}

// -----------------------------------------------------------------------------
// 7. "Finish My Sentence" — 2-Hour Co-op Drop Domain Models
// -----------------------------------------------------------------------------

enum SentenceCategory {
  funny(dbValue: 'funny', label: 'Funny', emoji: '😂'),
  sweet(dbValue: 'sweet', label: 'Sweet', emoji: '🍓'),
  adventure(dbValue: 'adventure', label: 'Adventure', emoji: '✈️'),
  cozy(dbValue: 'cozy', label: 'Cozy', emoji: '🧸'),
  future(dbValue: 'future', label: 'Future', emoji: '💌');

  const SentenceCategory({
    required this.dbValue,
    required this.label,
    required this.emoji,
  });

  final String dbValue;
  final String label;
  final String emoji;

  static SentenceCategory fromDbValue(String? value) {
    for (final category in SentenceCategory.values) {
      if (category.dbValue == value) return category;
    }
    return SentenceCategory.sweet;
  }
}

enum SentenceRoundState {
  /// Current user hasn't finished the sentence yet.
  unanswered,

  /// Current user submitted; waiting for partner to unlock keepsake reveal.
  waitingForPartner,

  /// Both partners finished the sentence; unlocked side-by-side keepsake.
  revealed,
}

@immutable
class SentenceAnswer {
  const SentenceAnswer({
    required this.id,
    required this.roundId,
    required this.coupleId,
    required this.userId,
    required this.answerText,
    required this.createdAt,
  });

  static const int maxAnswerLength = 280;

  final String id;
  final String roundId;
  final String coupleId;
  final String userId;
  final String answerText;
  final DateTime createdAt;

  factory SentenceAnswer.fromJson(Map<String, dynamic> json) {
    return SentenceAnswer(
      id: json['id'] as String,
      roundId: json['round_id'] as String,
      coupleId: json['couple_id'] as String,
      userId: json['user_id'] as String,
      answerText: (json['answer_text'] as String).trim(),
      createdAt: _parseTimestamp(json['created_at']),
    );
  }
}

@immutable
class SentenceRound {
  const SentenceRound({
    required this.id,
    required this.coupleId,
    required this.slotKey,
    required this.promptId,
    required this.promptText,
    required this.category,
    this.partnerAAnsweredAt,
    this.partnerBAnsweredAt,
    this.bothAnsweredAt,
    required this.createdAt,
    this.answers = const [],
  });

  final String id;
  final String coupleId;
  final String slotKey;
  final String promptId;
  final String promptText;
  final SentenceCategory category;
  final DateTime? partnerAAnsweredAt;
  final DateTime? partnerBAnsweredAt;
  final DateTime? bothAnsweredAt;
  final DateTime createdAt;
  final List<SentenceAnswer> answers;

  bool get isRevealed => bothAnsweredAt != null;

  SentenceAnswer? answerFor(String? userId) {
    if (userId == null) return null;
    for (final answer in answers) {
      if (answer.userId == userId) return answer;
    }
    return null;
  }

  SentenceAnswer? partnerAnswerFor(String? myUserId) {
    if (myUserId == null) return null;
    for (final answer in answers) {
      if (answer.userId != myUserId) return answer;
    }
    return null;
  }

  bool hasUserAnswered({
    required String? userId,
    String? partnerAId,
    String? partnerBId,
  }) {
    if (userId == null) return false;
    if (answerFor(userId) != null) return true;
    if (partnerAId != null && userId == partnerAId) {
      return partnerAAnsweredAt != null;
    }
    if (partnerBId != null && userId == partnerBId) {
      return partnerBAnsweredAt != null;
    }
    return false;
  }

  bool hasPartnerAnswered({
    required String? myUserId,
    String? partnerAId,
    String? partnerBId,
  }) {
    if (myUserId == null) return false;
    if (partnerAnswerFor(myUserId) != null) return true;
    if (partnerAId != null && myUserId == partnerAId) {
      return partnerBAnsweredAt != null;
    }
    if (partnerBId != null && myUserId == partnerBId) {
      return partnerAAnsweredAt != null;
    }
    return false;
  }

  SentenceRoundState stateFor({
    required String? myUserId,
    String? partnerAId,
    String? partnerBId,
  }) {
    if (isRevealed) return SentenceRoundState.revealed;
    if (hasUserAnswered(
      userId: myUserId,
      partnerAId: partnerAId,
      partnerBId: partnerBId,
    )) {
      return SentenceRoundState.waitingForPartner;
    }
    return SentenceRoundState.unanswered;
  }

  factory SentenceRound.fromJson(Map<String, dynamic> json) {
    final bankRaw = json['sentence_prompt_bank'];
    final bank = bankRaw is Map<String, dynamic>
        ? bankRaw
        : (bankRaw is Map ? Map<String, dynamic>.from(bankRaw) : null);

    final answersRaw = json['couple_sentence_answers'];
    final answers = <SentenceAnswer>[];
    if (answersRaw is List) {
      for (final item in answersRaw) {
        if (item is Map<String, dynamic>) {
          answers.add(SentenceAnswer.fromJson(item));
        } else if (item is Map) {
          answers.add(SentenceAnswer.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    return SentenceRound(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      slotKey: (json['slot_key'] as String).trim(),
      promptId: json['prompt_id'] as String,
      promptText:
          ((bank?['prompt_text'] ?? json['prompt_text']) as String?)?.trim() ??
          'The funniest thing we’ve ever done together is...',
      category: SentenceCategory.fromDbValue(
        (bank?['category'] ?? json['category']) as String?,
      ),
      partnerAAnsweredAt: _parseNullableTimestamp(
        json['partner_a_answered_at'],
      ),
      partnerBAnsweredAt: _parseNullableTimestamp(
        json['partner_b_answered_at'],
      ),
      bothAnsweredAt: _parseNullableTimestamp(json['both_answered_at']),
      createdAt: _parseTimestamp(json['created_at']),
      answers: List.unmodifiable(answers),
    );
  }

  SentenceRound copyWith({
    DateTime? partnerAAnsweredAt,
    DateTime? partnerBAnsweredAt,
    DateTime? bothAnsweredAt,
    List<SentenceAnswer>? answers,
  }) {
    return SentenceRound(
      id: id,
      coupleId: coupleId,
      slotKey: slotKey,
      promptId: promptId,
      promptText: promptText,
      category: category,
      partnerAAnsweredAt: partnerAAnsweredAt ?? this.partnerAAnsweredAt,
      partnerBAnsweredAt: partnerBAnsweredAt ?? this.partnerBAnsweredAt,
      bothAnsweredAt: bothAnsweredAt ?? this.bothAnsweredAt,
      createdAt: createdAt,
      answers: answers ?? this.answers,
    );
  }
}

// -----------------------------------------------------------------------------
// 8. Partner-Waiting Dot Indicators across Play Game Tabs
// -----------------------------------------------------------------------------

@immutable
class PlayWaitingDots {
  const PlayWaitingDots({
    this.daily = false,
    this.thisOrThat = false,
    this.finishIt = false,
    this.mostLikely = false,
    this.trivia = false,
  });

  final bool daily;
  final bool thisOrThat;
  final bool finishIt;
  final bool mostLikely;
  final bool trivia;

  /// Ordered flags matching PlayScreen's 5 tabs:
  /// `[Daily, This or That, Finish It, Most Likely, Trivia]`.
  List<bool> get tabDots => [
    daily,
    thisOrThat,
    finishIt,
    mostLikely,
    trivia,
  ];

  bool get anyWaiting =>
      daily || thisOrThat || finishIt || mostLikely || trivia;

  factory PlayWaitingDots.compute({
    required String? myUserId,
    String? partnerAId,
    String? partnerBId,
    DailyPromptEntry? dailyPrompt,
    TotSession? totSession,
    SentenceRound? sentenceRound,
    List<LikelyRound> likelyRounds = const [],
    List<CoupleTrivia> triviaItems = const [],
  }) {
    if (myUserId == null) return const PlayWaitingDots();

    final dailyWaiting =
        dailyPrompt != null &&
        !dailyPrompt.isRevealed &&
        dailyPrompt.hasPartnerAnswered(
          myUserId: myUserId,
          partnerAId: partnerAId,
          partnerBId: partnerBId,
        ) &&
        !dailyPrompt.hasUserAnswered(
          userId: myUserId,
          partnerAId: partnerAId,
          partnerBId: partnerBId,
        );

    final totWaiting =
        totSession != null &&
        !totSession.isRevealed &&
        totSession.hasPartnerCompleted(
          myUserId: myUserId,
          partnerAId: partnerAId,
          partnerBId: partnerBId,
        ) &&
        !totSession.hasUserCompleted(
          userId: myUserId,
          partnerAId: partnerAId,
          partnerBId: partnerBId,
        );

    final finishItWaiting =
        sentenceRound != null &&
        !sentenceRound.isRevealed &&
        sentenceRound.hasPartnerAnswered(
          myUserId: myUserId,
          partnerAId: partnerAId,
          partnerBId: partnerBId,
        ) &&
        !sentenceRound.hasUserAnswered(
          userId: myUserId,
          partnerAId: partnerAId,
          partnerBId: partnerBId,
        );

    final likelyWaiting = likelyRounds.any(
      (round) =>
          !round.isRevealed &&
          round.voteFor(myUserId) == null &&
          round.partnerVoteFor(myUserId) != null,
    );

    final triviaWaiting = triviaItems.any((item) => item.canAnswer(myUserId));

    return PlayWaitingDots(
      daily: dailyWaiting,
      thisOrThat: totWaiting,
      finishIt: finishItWaiting,
      mostLikely: likelyWaiting,
      trivia: triviaWaiting,
    );
  }
}

// -----------------------------------------------------------------------------
// 9. Parsing Helpers
// -----------------------------------------------------------------------------

DateTime _parseTimestamp(Object? value) {
  if (value is String && value.isNotEmpty) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed.toUtc();
  }
  return DateTime.now().toUtc();
}

DateTime? _parseNullableTimestamp(Object? value) {
  if (value is String && value.isNotEmpty) {
    return DateTime.tryParse(value)?.toUtc();
  }
  return null;
}

DateTime _parseDateOnly(Object? value) {
  if (value is String && value.isNotEmpty) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) {
      return DateTime(parsed.year, parsed.month, parsed.day);
    }
  }
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}
