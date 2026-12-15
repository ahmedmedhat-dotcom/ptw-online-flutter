import 'dart:convert';

import '../core/security/pin_hasher.dart';
import '../core/security/secure_token.dart';
import '../data/models/permit_models.dart';

/// Outcome of checking an external ENR approval link.
enum EnrLinkCheck {
  /// Token matches and the stage is open for signing.
  valid,

  /// Token matches but this stage is already done: read-only view.
  completed,

  /// Token matches Link #2 but Link #1 has not been signed yet.
  notReady,

  /// Token matches but the link has expired.
  expired,

  /// No ENR, wrong token, wrong stage, or a legacy/unsafe token.
  invalid,
}

/// Rules for the two-stage external ENR links (`Link #1` Resident Engineer ->
/// `Link #2` Track Engineer): 256-bit random tokens, per-stage expiry and
/// single use. Every portal action re-checks these rules.
abstract final class EnrLinkPolicy {
  static const Duration linkTtl = Duration(days: 7);

  static const String stage1TokenKey = 'stage1Token';
  static const String stage2TokenKey = 'stage2Token';
  static const String stage1ExpiresKey = 'stage1ExpiresAt';
  static const String stage2ExpiresKey = 'stage2ExpiresAt';
  static const String stage1UsedKey = 'stage1UsedAt';
  static const String stage2UsedKey = 'stage2UsedAt';

  /// Fresh token + expiry fields for [stage], issued at [nowMs].
  static Map<String, dynamic> issue(int stage, int nowMs) {
    final token = SecureToken.generate();
    return {
      stage == 1 ? stage1TokenKey : stage2TokenKey: token,
      stage == 1 ? stage1ExpiresKey : stage2ExpiresKey:
          nowMs + linkTtl.inMilliseconds,
      'portalToken': token,
    };
  }

  static String tokenFor(Permit enr, int stage) =>
      enr.strField(stage == 1 ? stage1TokenKey : stage2TokenKey);

  static EnrLinkCheck check({
    required Permit? enr,
    required int stage,
    required String token,
    required DateTime now,
  }) {
    if (enr == null || enr.type.code != 'ENR') return EnrLinkCheck.invalid;
    if (stage != 1 && stage != 2) return EnrLinkCheck.invalid;
    final expected = tokenFor(enr, stage);
    if (token.isEmpty || expected.isEmpty) return EnrLinkCheck.invalid;
    if (!PinHasher.constantTimeEquals(utf8.encode(token), utf8.encode(expected))) {
      return EnrLinkCheck.invalid;
    }

    final openStatus = stage == 1 ? 'enr-sent' : 'enr-endorsed';
    final usedKey = stage == 1 ? stage1UsedKey : stage2UsedKey;
    final used = enr.fields[usedKey] != null;
    if (stage == 2 && enr.status == 'enr-sent') return EnrLinkCheck.notReady;
    if (used || enr.status != openStatus) return EnrLinkCheck.completed;

    final expiresAt =
        (enr.fields[stage == 1 ? stage1ExpiresKey : stage2ExpiresKey] as num?)
            ?.toInt();
    // Links issued before expiry existed used guessable tokens: never accept.
    if (expiresAt == null) return EnrLinkCheck.expired;
    if (now.millisecondsSinceEpoch > expiresAt) return EnrLinkCheck.expired;
    return EnrLinkCheck.valid;
  }

  /// Parses `/enr-approve?stage=1&no=CL1-ENR-0001&token=...`.
  static EnrDeepLink? parse(String? routeName) {
    if (routeName == null || routeName.isEmpty) return null;
    final Uri uri;
    try {
      uri = Uri.parse(routeName.startsWith('/') ? routeName : '/$routeName');
    } on FormatException {
      return null;
    }
    if (uri.path != '/enr-approve') return null;
    final stage = int.tryParse(uri.queryParameters['stage'] ?? '');
    final no = (uri.queryParameters['no'] ?? '').trim();
    final token = (uri.queryParameters['token'] ?? '').trim();
    if (stage == null || no.isEmpty || token.isEmpty) return null;
    if (no.length > 40 || token.length > 128) return null;
    return EnrDeepLink(stage: stage, number: no, token: token);
  }
}

class EnrDeepLink {
  const EnrDeepLink({required this.stage, required this.number, required this.token});
  final int stage;
  final String number;
  final String token;
}
