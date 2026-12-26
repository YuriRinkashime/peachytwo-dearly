import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../../../core/theme/dearly_theme.dart';
import '../domain/couple_models.dart';
import '../domain/invite_code_validator.dart';

class CoupleSessionState {
  const CoupleSessionState({
    this.profile,
    this.couple,
    this.partnerProfile,
  });

  final UserProfile? profile;
  final CoupleSpace? couple;
  final UserProfile? partnerProfile;

  bool get isOnboardingCompleted => profile?.onboardingCompleted ?? false;

  bool get isPaired =>
      profile?.coupleId != null && couple != null && couple!.isPaired;

  CoupleSessionState copyWith({
    UserProfile? profile,
    CoupleSpace? couple,
    bool clearCouple = false,
    UserProfile? partnerProfile,
    bool clearPartnerProfile = false,
  }) {
    return CoupleSessionState(
      profile: profile ?? this.profile,
      couple: clearCouple ? null : (couple ?? this.couple),
      partnerProfile:
          clearPartnerProfile ? null : (partnerProfile ?? this.partnerProfile),
    );
  }
}

class CoupleRepository {
  CoupleRepository(this._client);

  final SupabaseClient _client;

  Future<CoupleSessionState> fetchSessionState(String userId) async {
    final profileRow = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();

    final profile = profileRow != null
        ? UserProfile.fromJson(profileRow)
        : UserProfile(id: userId);

    Map<String, dynamic>? coupleRow;
    if (profile.coupleId != null) {
      coupleRow = await _client
          .from('couples')
          .select()
          .eq('id', profile.coupleId!)
          .maybeSingle();
    } else {
      coupleRow = await _client
          .from('couples')
          .select()
          .or('partner_a_id.eq.$userId,partner_b_id.eq.$userId')
          .maybeSingle();
    }

    final couple = coupleRow != null ? CoupleSpace.fromJson(coupleRow) : null;

    UserProfile? partnerProfile;
    final partnerId = couple?.partnerIdFor(userId);
    if (partnerId != null) {
      final partnerRow = await _client
          .from('profiles')
          .select()
          .eq('id', partnerId)
          .maybeSingle();
      if (partnerRow != null) {
        partnerProfile = UserProfile.fromJson(partnerRow);
      }
    }

    return CoupleSessionState(
      profile: couple != null && profile.coupleId == null
          ? profile.copyWith(coupleId: couple.id)
          : profile,
      couple: couple,
      partnerProfile: partnerProfile,
    );
  }

  Future<UserProfile> saveOnboardingProfile({
    required String userId,
    required String nickname,
    required String avatarUrl,
    String? bio,
    DateTime? birthday,
    BirthdayVisibility birthdayVisibility = BirthdayVisibility.private,
    required DearlyThemeId themeId,
  }) async {
    final cleanBio = bio?.trim();
    Map<String, dynamic> buildPayload(String persistedThemeId) => {
      'nickname': nickname.trim(),
      'avatar_url': avatarUrl,
      'bio': (cleanBio == null || cleanBio.isEmpty) ? null : cleanBio,
      'birthday': birthday != null ? formatSqlDate(birthday) : null,
      'birthday_visibility': birthdayVisibility.dbValue,
      'theme_id': persistedThemeId,
      'onboarding_completed': true,
    };

    try {
      final row = await _client
          .from('profiles')
          .update(buildPayload(themeId.id))
          .eq('id', userId)
          .select()
          .single();
      return UserProfile.fromJson(row);
    } on PostgrestException catch (e) {
      if (themeId.isExtendedPalette && e.code == '23514') {
        final row = await _client
            .from('profiles')
            .update(buildPayload(DearlyThemeId.strawberryMilk.id))
            .eq('id', userId)
            .select()
            .single();
        return UserProfile.fromJson(row);
      }
      rethrow;
    }
  }

  Future<UserProfile> updateTheme({
    required String userId,
    required DearlyThemeId themeId,
  }) async {
    try {
      final row = await _client
          .from('profiles')
          .update({'theme_id': themeId.id})
          .eq('id', userId)
          .select()
          .single();
      return UserProfile.fromJson(row);
    } on PostgrestException catch (e) {
      if (themeId.isExtendedPalette && e.code == '23514') {
        final row = await _client
            .from('profiles')
            .select()
            .eq('id', userId)
            .single();
        return UserProfile.fromJson(row);
      }
      rethrow;
    }
  }

  Future<UserProfile> updateProfileDetails({
    required String userId,
    required String nickname,
    required String avatarUrl,
    String? bio,
    DateTime? birthday,
    BirthdayVisibility? birthdayVisibility,
  }) async {
    final cleanBio = bio?.trim();
    final row = await _client
        .from('profiles')
        .update({
          'nickname': nickname.trim(),
          'avatar_url': avatarUrl,
          'bio': (cleanBio == null || cleanBio.isEmpty) ? null : cleanBio,
          'birthday': birthday != null ? formatSqlDate(birthday) : null,
          if (birthdayVisibility != null)
            'birthday_visibility': birthdayVisibility.dbValue,
        })
        .eq('id', userId)
        .select()
        .single();
    return UserProfile.fromJson(row);
  }

  Future<CoupleSpace> updateCoupleDetails({
    required CoupleType coupleType,
    DateTime? anniversaryDate,
    bool? celebrateMonthsary,
  }) async {
    final raw = await _client.rpc<Map<String, dynamic>>(
      'update_couple_details',
      params: {
        'p_couple_type': coupleType.dbValue,
        'p_anniversary': anniversaryDate != null
            ? formatSqlDate(anniversaryDate)
            : null,
        'p_celebrate_monthsary': celebrateMonthsary,
      },
    );
    return CoupleSpace.fromJson(raw);
  }

  Future<CoupleSpace> createCoupleSpace({
    required CoupleType coupleType,
    DateTime? anniversaryDate,
    bool celebrateMonthsary = false,
  }) async {
    final raw = await _client.rpc<Map<String, dynamic>>(
      'create_couple_space',
      params: {
        'p_couple_type': coupleType.dbValue,
        'p_anniversary': anniversaryDate != null
            ? formatSqlDate(anniversaryDate)
            : null,
        'p_celebrate_monthsary': celebrateMonthsary,
      },
    );
    return CoupleSpace.fromJson(raw);
  }

  Future<CoupleSpace> pairWithInviteCode(String rawCode) async {
    final normalized = InviteCodeValidator.normalize(rawCode);
    final raw = await _client.rpc<Map<String, dynamic>>(
      'pair_with_invite_code',
      params: {'p_code': normalized},
    );
    return CoupleSpace.fromJson(raw);
  }

  RealtimeChannel subscribeToCouple({
    required String coupleId,
    required void Function(CoupleSpace updated) onUpdated,
  }) {
    final channel = _client.channel('couple-pairing-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'couples',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: coupleId,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            if (record.isNotEmpty) {
              onUpdated(CoupleSpace.fromJson(record));
            }
          },
        )
        .subscribe();
    return channel;
  }

  Future<void> unsubscribeChannel(RealtimeChannel channel) {
    return _client.removeChannel(channel);
  }
}

final coupleRepositoryProvider = Provider<CoupleRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return CoupleRepository(client);
});

String friendlyPairingError(Object error) {
  if (error is PostgrestException) {
    final msg = error.message.toUpperCase();
    if (msg.contains('CANNOT_PAIR_WITH_SELF')) {
      return 'You can’t pair with your own invite code — share it with your partner instead!';
    }
    if (msg.contains('ALREADY_PAIRED')) {
      return 'Your account is already paired with a partner.';
    }
    if (msg.contains('COUPLE_ALREADY_FULL')) {
      return 'This couple space already has two partners.';
    }
    if (msg.contains('INVITE_CODE_EXPIRED')) {
      return 'That invite code has expired. Ask your partner to generate a fresh one.';
    }
    if (msg.contains('INVITE_CODE_NOT_FOUND')) {
      return 'We couldn’t find that invite code. Double-check the 6 characters.';
    }
    if (msg.contains('INVALID_INVITE_CODE')) {
      return 'Please enter a valid 6-character invite code.';
    }
    if (msg.contains('NOT_AUTHENTICATED')) {
      return 'Your session expired. Please sign in again.';
    }
    return error.message;
  }
  return 'Could not connect right now. Check your internet connection and try again.';
}
