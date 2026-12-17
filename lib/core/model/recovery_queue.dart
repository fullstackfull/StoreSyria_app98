import 'package:get/get.dart';

/// `MKT-007` — THE RECOVERY QUEUE, CLIENT SIDE.
/// =================================================================================================
///
/// The merchant web panel has shown the recovery queue since `MKT-007` — the abandoned baskets and
/// unfinished payments worth recovering, each carrying the reason it was HELD. The admin API gained
/// its read door (`GET api/admin/recovery-queue`) onto the same single tenant-scoped reader the web
/// screen uses, and this is the reader of that payload.
///
/// WHAT THESE CLASSES ARE, AND WHAT THEY ARE NOT. They are READERS of a payload: no network, no
/// state, no money. `marketing_recovery_candidates` has no amount column, so a candidate is an
/// operational fact, not a figure — there is no basket value to parse and none is shown.
///
/// IT SAYS NOTHING IS SENT. Automatic promotional sending is off by owner decision; the server sends
/// a [RecoverySending] block whose `enabled` is false and names the two gates, so the screen can say
/// in words that nothing is being chased rather than leaving a merchant to infer it from a queue that
/// never empties.
///
/// EVERYTHING FAILS CLOSED. A payload that cannot be read yields [RecoveryQueue.empty], which says
/// `readable == false` and carries no candidates — "nothing could be read", not "no baskets".

/// One held recovery candidate: the thing to recover, who, when, and why it is still held.
class RecoveryCandidate {
  final int id;

  /// `abandoned_basket` | `incomplete_payment` (server vocabulary; see `RecoveryCandidates::KINDS`).
  final String kind;

  /// `cart` | `order` — the subject's type, named rather than carried as two nullable keys.
  final String subjectType;
  final int subjectId;

  /// The shopper, or null for a guest checkout that has no customer row.
  final int? customerId;

  /// When the sweep first saw it (ISO-8601), or empty when the server sent none.
  final String detectedAt;

  /// `held` | `released`. Today always `held`.
  final String sendState;

  /// Which gate held it, in the server's vocabulary, or empty.
  final String heldReason;

  const RecoveryCandidate({
    required this.id,
    required this.kind,
    required this.subjectType,
    required this.subjectId,
    required this.customerId,
    required this.detectedAt,
    required this.sendState,
    required this.heldReason,
  });

  factory RecoveryCandidate.fromJson(Map<String, dynamic> json) {
    return RecoveryCandidate(
      id: _int(json['id']),
      kind: json['kind']?.toString() ?? '',
      subjectType: json['subject_type']?.toString() ?? '',
      subjectId: _int(json['subject_id']),
      customerId: json['customer_id'] == null ? null : _int(json['customer_id']),
      detectedAt: json['detected_at']?.toString() ?? '',
      sendState: json['send_state']?.toString() ?? '',
      heldReason: json['held_reason']?.toString() ?? '',
    );
  }

  /// The merchant-language label for this kind. Known kinds go through a literal `.tr`; an unknown
  /// kind falls back to the raw server string rather than an empty cell.
  String get kindLabel {
    switch (kind) {
      case 'abandoned_basket':
        return 'recovery_kind_abandoned_basket'.tr;
      case 'incomplete_payment':
        return 'recovery_kind_incomplete_payment'.tr;
      default:
        return kind;
    }
  }

  /// The merchant-language reason this candidate is still held, or empty when the server sent none.
  String get heldReasonLabel {
    switch (heldReason) {
      case 'consent_enforcement_off':
        return 'recovery_held_consent_off'.tr;
      case 'no_approved_cadence':
        return 'recovery_held_no_cadence'.tr;
      default:
        return heldReason;
    }
  }

  /// True when nobody can be messaged about this candidate (a guest checkout).
  bool get isGuest => customerId == null || customerId == 0;
}

/// Whether anything is sent, and the two gates the web screen reads — mirrored so the app can state
/// in words that nothing is being chased.
class RecoverySending {
  /// Always false today: there is no send control, automatic sending is off by owner decision.
  final bool enabled;
  final bool consentEnforced;
  final bool cadenceConfigured;

  const RecoverySending({
    required this.enabled,
    required this.consentEnforced,
    required this.cadenceConfigured,
  });

  factory RecoverySending.off() {
    return const RecoverySending(enabled: false, consentEnforced: false, cadenceConfigured: false);
  }

  factory RecoverySending.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return RecoverySending.off();
    }
    return RecoverySending(
      enabled: json['enabled'] == true,
      consentEnforced: json['consent_enforced'] == true,
      cadenceConfigured: json['cadence_configured'] == true,
    );
  }
}

/// The whole queue payload: the held candidates, the total, the page window and the sending gates.
class RecoveryQueue {
  /// Whether the payload was read. False is "nothing could be read", distinct from a real empty queue.
  final bool readable;

  final List<RecoveryCandidate> candidates;
  final int total;
  final int limit;
  final int offset;
  final RecoverySending sending;

  const RecoveryQueue({
    required this.readable,
    required this.candidates,
    required this.total,
    required this.limit,
    required this.offset,
    required this.sending,
  });

  /// The fail-closed value: readable is false, no candidates, sending off.
  factory RecoveryQueue.empty() {
    return RecoveryQueue(
      readable: false,
      candidates: const <RecoveryCandidate>[],
      total: 0,
      limit: 0,
      offset: 0,
      sending: RecoverySending.off(),
    );
  }

  /// Read the `data` envelope of a successful `GET recovery-queue`.
  factory RecoveryQueue.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return RecoveryQueue.empty();
    }

    final rawCandidates = data['candidates'];
    final candidates = <RecoveryCandidate>[];
    if (rawCandidates is List) {
      for (final row in rawCandidates) {
        if (row is Map) {
          candidates.add(RecoveryCandidate.fromJson(Map<String, dynamic>.from(row)));
        }
      }
    }

    return RecoveryQueue(
      readable: true,
      candidates: candidates,
      total: _int(data['total']),
      limit: _int(data['limit']),
      offset: _int(data['offset']),
      sending: RecoverySending.fromJson(
        data['sending'] is Map ? Map<String, dynamic>.from(data['sending'] as Map) : null,
      ),
    );
  }

  /// True when the store has no held candidates — a real, readable empty queue.
  bool get isEmpty => readable && candidates.isEmpty;
}

int _int(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '') ?? 0;
}
