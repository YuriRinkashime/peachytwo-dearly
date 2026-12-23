import 'dart:math';

import 'package:flutter/foundation.dart';

import '../preferences/device_preferences.dart';

@immutable
class SweetNudgeMessage {
  const SweetNudgeMessage({required this.title, required this.body});

  final String title;
  final String body;
}

@immutable
class ScheduledNudge {
  const ScheduledNudge({
    required this.id,
    required this.scheduledAt,
    required this.title,
    required this.body,
  });

  final int id;
  final DateTime scheduledAt;
  final String title;
  final String body;
}

/// Curated bank of 24 warm, cozy couple nudges.
const List<SweetNudgeMessage> kSweetNudgeMessages = [
  SweetNudgeMessage(
    title: 'Leave a tiny sticky note? 💌',
    body: 'A two-line love note on your Home board can brighten their whole day.',
  ),
  SweetNudgeMessage(
    title: 'Today’s Daily Question is ready 💬',
    body: 'Answer today’s prompt to reveal each other’s thoughts and keep your streak warm.',
  ),
  SweetNudgeMessage(
    title: 'Send a surprise Boop! 🍑',
    body: 'Tap the Boop button on Home to let them know they just crossed your mind.',
  ),
  SweetNudgeMessage(
    title: 'Check in with your mood 💭',
    body: 'Sleepy, cozy, or craving coffee? Update your mood tile so your partner knows.',
  ),
  SweetNudgeMessage(
    title: 'Tiny appreciation moment 🌸',
    body: 'Tell your partner one small thing they did recently that made you smile.',
  ),
  SweetNudgeMessage(
    title: 'Date night tiebreaker? ✨',
    body: 'Swipe a couple of ideas in Decide so dinner plans are already waiting for you.',
  ),
  SweetNudgeMessage(
    title: 'Play a quick round together 🎲',
    body: 'Who’s more likely to steal the blankets? Start a playful round in Play.',
  ),
  SweetNudgeMessage(
    title: 'Hydration & heart check 🍓',
    body: 'Take a sip of water and send your favorite person a warm thought.',
  ),
  SweetNudgeMessage(
    title: 'Add a Know Me Trivia question 🧸',
    body: 'Stump your partner with a cute 3-choice question about your favorite things.',
  ),
  SweetNudgeMessage(
    title: 'Peek at your countdown 🗓️',
    body: 'Every day brings your next milestone a little bit closer.',
  ),
  SweetNudgeMessage(
    title: 'Quick cozy list check 📝',
    body: 'Need anything on the shared quick-list before the weekend arrives?',
  ),
  SweetNudgeMessage(
    title: 'A pocket-sized hello ☁️',
    body: 'Even a tiny “thinking of you” boop feels like a warm hug across the screen.',
  ),
  SweetNudgeMessage(
    title: 'Sweet midday pause ☕',
    body: 'Take a breath, stretch your shoulders, and check what your partner is up to.',
  ),
  SweetNudgeMessage(
    title: 'Plan a tiny treat together 🥐',
    body: 'Drop a cozy cafe or snack idea into Decide for your next hangout.',
  ),
  SweetNudgeMessage(
    title: 'Keep the streak glowing 🔥',
    body: 'Have you both answered today’s Daily Question yet? Peek in Play!',
  ),
  SweetNudgeMessage(
    title: 'Soft reminder 💕',
    body: 'Your private space for two is always here whenever you want to leave a note.',
  ),
  SweetNudgeMessage(
    title: 'Compliment delivery 🌷',
    body: 'Drop a sweet compliment on the sticky note board—no occasion needed.',
  ),
  SweetNudgeMessage(
    title: 'Cozy evening wind-down 🌙',
    body: 'Update your mood to sleepy or cuddles-needed before the night wraps up.',
  ),
  SweetNudgeMessage(
    title: 'Movie night vote? 🎬',
    body: 'Swipe a few movies in Decide so you skip the endless scrolling later.',
  ),
  SweetNudgeMessage(
    title: 'Little joy check-in ✨',
    body: 'Share one small highlight from your day on your shared dashboard.',
  ),
  SweetNudgeMessage(
    title: 'Surprise smile alert 🐰',
    body: 'A random Boop takes one second and earns guaranteed smiles.',
  ),
  SweetNudgeMessage(
    title: 'Memory spark 📸',
    body: 'Think of a favorite photo of you two and leave a note about that day.',
  ),
  SweetNudgeMessage(
    title: 'Two hearts, one cozy spot 🏡',
    body: 'Drop in for a quick look at your partner’s latest mood or sticky note.',
  ),
  SweetNudgeMessage(
    title: 'Weekend daydreaming 🌈',
    body: 'Add one fun thing you’d love to do together to your shared quick-list.',
  ),
];

/// Pure scheduling math for Random Sweet Nudges with Quiet Hours enforcement.
abstract final class SweetNudgeScheduler {
  static const int baseNotificationId = 1000;
  static const int maxScheduledNudges = 28;

  /// Returns `true` if [hour] (0..23) falls inside the quiet window
  /// `[quietStartHour, quietEndHour)`.
  ///
  /// When `quietStartHour > quietEndHour` (e.g. 22..8), the quiet window wraps
  /// across midnight (22, 23, 0, 1, 2, 3, 4, 5, 6, 7).
  /// When `quietStartHour == quietEndHour`, quiet hours are disabled.
  static bool isHourInQuietWindow(
    int hour, {
    required int quietStartHour,
    required int quietEndHour,
  }) {
    final h = hour % 24;
    final start = quietStartHour % 24;
    final end = quietEndHour % 24;
    if (start == end) return false;
    if (start < end) {
      return h >= start && h < end;
    }
    return h >= start || h < end;
  }

  /// Returns all allowed (non-quiet) hours of the day in ascending order.
  static List<int> activeHours({
    required int quietStartHour,
    required int quietEndHour,
  }) {
    return [
      for (var h = 0; h < 24; h++)
        if (!isHourInQuietWindow(
          h,
          quietStartHour: quietStartHour,
          quietEndHour: quietEndHour,
        ))
          h,
    ];
  }

  /// Formats an hour (0..23) cleanly as e.g. `10:00 PM` or `8:00 AM`.
  static String formatHour(int hour) {
    final normalized = hour % 24;
    final period = normalized >= 12 ? 'PM' : 'AM';
    final displayHour = normalized % 12 == 0 ? 12 : normalized % 12;
    return '$displayHour:00 $period';
  }

  /// Plans upcoming sweet nudges over [daysAhead] days while strictly skipping
  /// quiet hours and ensuring every scheduled time is strictly after [now].
  static List<ScheduledNudge> planUpcomingNudges({
    required DateTime now,
    required NudgeFrequency frequency,
    required int quietStartHour,
    required int quietEndHour,
    int daysAhead = 7,
    Random? random,
  }) {
    if (frequency == NudgeFrequency.off || daysAhead <= 0) {
      return const [];
    }

    final allowed = activeHours(
      quietStartHour: quietStartHour,
      quietEndHour: quietEndHour,
    );
    if (allowed.isEmpty) {
      return const [];
    }

    final rng = random ?? Random();
    final messagePool = List<SweetNudgeMessage>.from(kSweetNudgeMessages)
      ..shuffle(rng);
    var messageCursor = 0;
    final planned = <ScheduledNudge>[];

    for (var dayOffset = 0; dayOffset < daysAhead; dayOffset++) {
      if (planned.length >= maxScheduledNudges) break;
      final day = DateTime(now.year, now.month, now.day + dayOffset);

      final targetCount = switch (frequency) {
        NudgeFrequency.off => 0,
        NudgeFrequency.cozy => 1,
        // Lively schedules 2 or 3 nudges per day.
        NudgeFrequency.lively => 2 + rng.nextInt(2),
      };

      final chosenHours = _pickSpacedHours(allowed, targetCount, rng);
      for (final hour in chosenHours) {
        if (planned.length >= maxScheduledNudges) break;
        final minute = 5 + rng.nextInt(50);
        final candidate = DateTime(day.year, day.month, day.day, hour, minute);
        if (!candidate.isAfter(now.add(const Duration(minutes: 2)))) {
          continue;
        }
        if (isHourInQuietWindow(
          candidate.hour,
          quietStartHour: quietStartHour,
          quietEndHour: quietEndHour,
        )) {
          continue;
        }
        final message = messagePool[messageCursor % messagePool.length];
        messageCursor++;
        planned.add(
          ScheduledNudge(
            id: baseNotificationId + planned.length,
            scheduledAt: candidate,
            title: message.title,
            body: message.body,
          ),
        );
      }
    }

    planned.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return [
      for (var i = 0; i < planned.length; i++)
        ScheduledNudge(
          id: baseNotificationId + i,
          scheduledAt: planned[i].scheduledAt,
          title: planned[i].title,
          body: planned[i].body,
        ),
    ];
  }

  static List<int> _pickSpacedHours(List<int> allowed, int count, Random rng) {
    if (count <= 0 || allowed.isEmpty) return const [];
    if (count == 1) {
      return [allowed[rng.nextInt(allowed.length)]];
    }
    final effectiveCount = min(count, allowed.length);
    final bucketSize = allowed.length / effectiveCount;
    final picked = <int>[];
    for (var i = 0; i < effectiveCount; i++) {
      final start = (i * bucketSize).floor();
      final end = max(start + 1, ((i + 1) * bucketSize).floor());
      final safeEnd = min(end, allowed.length);
      final idx = start + rng.nextInt(safeEnd - start);
      picked.add(allowed[idx]);
    }
    return picked;
  }
}
