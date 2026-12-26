import 'package:material_ui/material_ui.dart';

enum CoupleType {
  longDistance(
    dbValue: 'long_distance',
    label: 'Long-Distance',
    subtitle: 'Miles apart, close at heart',
    emoji: '✈️',
  ),
  dating(
    dbValue: 'dating',
    label: 'Dating',
    subtitle: 'Making sweet memories together',
    emoji: '🍓',
  ),
  livingTogether(
    dbValue: 'living_together',
    label: 'Living Together',
    subtitle: 'Sharing cozy everyday moments',
    emoji: '🏡',
  ),
  engagedMarried(
    dbValue: 'engaged_married',
    label: 'Engaged / Married',
    subtitle: 'Building forever side by side',
    emoji: '💍',
  );

  const CoupleType({
    required this.dbValue,
    required this.label,
    required this.subtitle,
    required this.emoji,
  });

  final String dbValue;
  final String label;
  final String subtitle;
  final String emoji;

  static CoupleType? tryFromDbValue(String? value) {
    if (value == null) return null;
    for (final type in CoupleType.values) {
      if (type.dbValue == value) return type;
    }
    return null;
  }

  static CoupleType fromDbValue(String? value) {
    return tryFromDbValue(value) ?? CoupleType.dating;
  }
}

@immutable
class AvatarPreset {
  const AvatarPreset({
    required this.id,
    required this.emoji,
    required this.label,
    required this.tint,
  });

  final String id;
  final String emoji;
  final String label;
  final Color tint;

  String get storageValue => 'preset:$id';

  String get portraitId => switch (id) {
    'bear' => 'teddy',
    'sakura' => 'blossom',
    _ => id,
  };

  static const List<AvatarPreset> presets = [
    AvatarPreset(
      id: 'peach',
      emoji: '🍑',
      label: 'Peachy',
      tint: Color(0xFFFFE5D9),
    ),
    AvatarPreset(
      id: 'strawberry',
      emoji: '🍓',
      label: 'Berry',
      tint: Color(0xFFFFE0EA),
    ),
    AvatarPreset(
      id: 'bunny',
      emoji: '🐰',
      label: 'Bunny',
      tint: Color(0xFFF3E8FF),
    ),
    AvatarPreset(
      id: 'teddy',
      emoji: '🧸',
      label: 'Teddy',
      tint: Color(0xFFF7E8D8),
    ),
    AvatarPreset(
      id: 'cat',
      emoji: '🐱',
      label: 'Mochi',
      tint: Color(0xFFFFF1DA),
    ),
    AvatarPreset(
      id: 'cloud',
      emoji: '☁️',
      label: 'Cloud',
      tint: Color(0xFFE6F3FF),
    ),
    AvatarPreset(
      id: 'blossom',
      emoji: '🌸',
      label: 'Blossom',
      tint: Color(0xFFFFE6F0),
    ),
    AvatarPreset(
      id: 'star',
      emoji: '✨',
      label: 'Starry',
      tint: Color(0xFFFFF6CC),
    ),
    AvatarPreset(
      id: 'puppy',
      emoji: '🐶',
      label: 'Puppy',
      tint: Color(0xFFFFEDDA),
    ),
    AvatarPreset(
      id: 'panda',
      emoji: '🐼',
      label: 'Panda',
      tint: Color(0xFFE1F4E4),
    ),
  ];

  // Keep legacy spellings intact when a saved profile is edited.
  static const _aliases = [
    AvatarPreset(
      id: 'bear',
      emoji: '🧸',
      label: 'Teddy',
      tint: Color(0xFFF7E8D8),
    ),
    AvatarPreset(
      id: 'sakura',
      emoji: '🌸',
      label: 'Blossom',
      tint: Color(0xFFFFE6F0),
    ),
  ];

  static AvatarPreset fromStorageValue(String? value) {
    if (value == null || value.isEmpty) return presets.first;
    final cleanId = value.startsWith('preset:') ? value.substring(7) : value;
    for (final preset in presets.followedBy(_aliases)) {
      if (preset.id == cleanId) return preset;
    }
    return presets.first;
  }
}

enum BirthdayVisibility {
  private(
    dbValue: 'private',
    label: 'Private',
    subtitle: 'Only visible to you',
  ),
  public(
    dbValue: 'public',
    label: 'Public',
    subtitle: 'Shared with your partner',
  );

  const BirthdayVisibility({
    required this.dbValue,
    required this.label,
    required this.subtitle,
  });

  final String dbValue;
  final String label;
  final String subtitle;

  static BirthdayVisibility fromDbValue(String? value) {
    for (final v in BirthdayVisibility.values) {
      if (v.dbValue == value) return v;
    }
    return BirthdayVisibility.private;
  }
}

@immutable
class UserProfile {
  const UserProfile({
    required this.id,
    this.nickname,
    this.avatarUrl,
    this.bio,
    this.birthday,
    this.birthdayVisibility = BirthdayVisibility.private,
    this.themeId = 'strawberry_milk',
    this.onboardingCompleted = false,
    this.coupleId,
  });

  static const int maxBioLength = 160;

  final String id;
  final String? nickname;
  final String? avatarUrl;
  final String? bio;
  final DateTime? birthday;
  final BirthdayVisibility birthdayVisibility;
  final String themeId;
  final bool onboardingCompleted;
  final String? coupleId;

  bool get hasBio => bio != null && bio!.trim().isNotEmpty;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final rawBio = json['bio'] as String?;
    final cleanBio = rawBio?.trim();
    return UserProfile(
      id: json['id'] as String,
      nickname: json['nickname'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      bio: (cleanBio == null || cleanBio.isEmpty) ? null : cleanBio,
      birthday: _parseDate(json['birthday']),
      birthdayVisibility: BirthdayVisibility.fromDbValue(
        json['birthday_visibility'] as String?,
      ),
      themeId: (json['theme_id'] as String?) ?? 'strawberry_milk',
      onboardingCompleted: (json['onboarding_completed'] as bool?) ?? false,
      coupleId: json['couple_id'] as String?,
    );
  }

  UserProfile copyWith({
    String? nickname,
    String? avatarUrl,
    String? bio,
    bool clearBio = false,
    DateTime? birthday,
    bool clearBirthday = false,
    BirthdayVisibility? birthdayVisibility,
    String? themeId,
    bool? onboardingCompleted,
    String? coupleId,
    bool clearCoupleId = false,
  }) {
    return UserProfile(
      id: id,
      nickname: nickname ?? this.nickname,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      bio: clearBio ? null : (bio ?? this.bio),
      birthday: clearBirthday ? null : (birthday ?? this.birthday),
      birthdayVisibility: birthdayVisibility ?? this.birthdayVisibility,
      themeId: themeId ?? this.themeId,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      coupleId: clearCoupleId ? null : (coupleId ?? this.coupleId),
    );
  }
}

@immutable
class CoupleSpace {
  const CoupleSpace({
    required this.id,
    required this.partnerAId,
    this.partnerBId,
    required this.coupleType,
    this.anniversaryDate,
    this.celebrateMonthsary = false,
    this.inviteCode,
    this.inviteExpiresAt,
    this.pairedAt,
  });

  final String id;
  final String partnerAId;
  final String? partnerBId;
  final CoupleType coupleType;
  final DateTime? anniversaryDate;
  final bool celebrateMonthsary;
  final String? inviteCode;
  final DateTime? inviteExpiresAt;
  final DateTime? pairedAt;

  bool get isPaired => partnerBId != null && partnerBId!.isNotEmpty;

  bool get isInviteExpired {
    if (inviteCode == null || inviteExpiresAt == null) return true;
    return !inviteExpiresAt!.isAfter(DateTime.now().toUtc());
  }

  String? partnerIdFor(String myUserId) {
    if (partnerAId == myUserId) return partnerBId;
    if (partnerBId == myUserId) return partnerAId;
    return null;
  }

  factory CoupleSpace.fromJson(Map<String, dynamic> json) {
    final rawCode = json['invite_code'] as String?;
    return CoupleSpace(
      id: json['id'] as String,
      partnerAId: json['partner_a_id'] as String,
      partnerBId: json['partner_b_id'] as String?,
      coupleType: CoupleType.fromDbValue(json['couple_type'] as String?),
      anniversaryDate: _parseDate(json['anniversary_date']),
      celebrateMonthsary: (json['celebrate_monthsary'] as bool?) ?? false,
      inviteCode: rawCode?.trim(),
      inviteExpiresAt: _parseDateTime(json['invite_expires_at']),
      pairedAt: _parseDateTime(json['paired_at']),
    );
  }
}

DateTime? _parseDate(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value);
}

DateTime? _parseDateTime(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toUtc();
}

String formatSqlDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}
