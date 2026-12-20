import '../../network/result.dart';

/// `CHAN-001` — THE SALES-CHANNEL LIST, AS `api/admin/sales-channels` HANDS IT OVER.
/// =================================================================================================
///
/// The merchant web panel has a sales-channel screen (`MerchantChannelController::index`): every
/// channel the store registered, its switches, who owns the catalogue data, the rule count, the sync
/// tally, and the ledger of external orders claimed. The admin API gained a READ door onto the SAME
/// services, so the app can show whether a connected channel is in step or failing. This is the
/// reader of that payload.
///
/// THREE PROPERTIES CARRIED FROM THE SERVER, each a thing this project has got wrong before:
///   - THE ENUMERATED VOCABULARIES ARE THE SERVER'S. [authorities], [publicationStates] and
///     [syncStates] travel whole, in the server's order, so the app lays out its badges without a
///     second copy of a set that could drift.
///   - NO MONEY TRAVELS. A channel is a code, two switches, an authority and a sync tally; an import
///     is a reference and two timestamps. This model reads no price or currency.
///   - EVERYTHING FAILS CLOSED. A payload that cannot be read yields [SalesChannelView.empty], which
///     says `readable == false` — "nothing could be read", distinct from a readable store that has
///     registered no channel ([SalesChannelView.available] true, [channels] empty) and from the
///     channel tables not being installed ([available] false).
class ChannelSync {
  final int synced;
  final int failed;
  final int refused;

  const ChannelSync({required this.synced, required this.failed, required this.refused});

  int get total => synced + failed + refused;

  factory ChannelSync.fromJson(dynamic json) {
    if (json is! Map) {
      return const ChannelSync(synced: 0, failed: 0, refused: 0);
    }
    final map = Map<String, dynamic>.from(json);
    return ChannelSync(
      synced: _int(map['synced']) ?? 0,
      failed: _int(map['failed']) ?? 0,
      refused: _int(map['refused']) ?? 0,
    );
  }
}

class SalesChannel {
  final int id;
  final String code;
  final String name;

  /// The merchant's two switches.
  final bool isEnabled;
  final bool isReady;

  /// Who owns the catalogue data for this channel (`platform` / `channel`).
  final String catalogueAuthority;

  /// The default publication for new products on this channel (`published` / `withheld`).
  final String defaultPublication;

  /// How many product rules this channel carries.
  final int ruleCount;

  final ChannelSync sync;

  const SalesChannel({
    required this.id,
    required this.code,
    required this.name,
    required this.isEnabled,
    required this.isReady,
    required this.catalogueAuthority,
    required this.defaultPublication,
    required this.ruleCount,
    required this.sync,
  });

  factory SalesChannel.fromJson(Map<String, dynamic> json) {
    return SalesChannel(
      id: _int(json['id']) ?? 0,
      code: _string(json['code']),
      name: _string(json['name']),
      isEnabled: json['is_enabled'] == true,
      isReady: json['is_ready'] == true,
      catalogueAuthority: _string(json['catalogue_authority']),
      defaultPublication: _string(json['default_publication']),
      ruleCount: _int(json['rule_count']) ?? 0,
      sync: ChannelSync.fromJson(jsonMap(json['sync'])),
    );
  }
}

class ChannelImport {
  final String channelCode;
  final String channelStoreId;
  final String externalOrderId;
  final String? firstSeenAt;
  final String? lastSeenAt;

  const ChannelImport({
    required this.channelCode,
    required this.channelStoreId,
    required this.externalOrderId,
    required this.firstSeenAt,
    required this.lastSeenAt,
  });

  factory ChannelImport.fromJson(Map<String, dynamic> json) {
    return ChannelImport(
      channelCode: _string(json['channel_code']),
      channelStoreId: _string(json['channel_store_id']),
      externalOrderId: _string(json['external_order_id']),
      firstSeenAt: _nullableString(json['first_seen_at']),
      lastSeenAt: _nullableString(json['last_seen_at']),
    );
  }
}

class SalesChannelView {
  /// Whether the payload could be read at all. False is "nothing could be read", never "no channels".
  final bool readable;

  /// Whether the channel tables are installed on this store. False is a stated absence, not an error.
  final bool available;

  /// Whether the sync ledger is installed, so the app knows whether a zero tally is "in step" or
  /// "not recorded".
  final bool syncAvailable;

  final List<SalesChannel> channels;
  final List<ChannelImport> imports;

  final List<String> authorities;
  final List<String> publicationStates;
  final List<String> syncStates;

  const SalesChannelView({
    required this.readable,
    required this.available,
    required this.syncAvailable,
    required this.channels,
    required this.imports,
    required this.authorities,
    required this.publicationStates,
    required this.syncStates,
  });

  /// Fail-closed: nothing could be read.
  factory SalesChannelView.empty() => const SalesChannelView(
        readable: false,
        available: false,
        syncAvailable: false,
        channels: <SalesChannel>[],
        imports: <ChannelImport>[],
        authorities: <String>[],
        publicationStates: <String>[],
        syncStates: <String>[],
      );

  /// True when the read succeeded but no channel is registered — distinct from [readable] and from
  /// the tables not being installed.
  bool get isEmpty => channels.isEmpty;

  factory SalesChannelView.fromData(dynamic data) {
    if (data is! Map) {
      return SalesChannelView.empty();
    }

    final map = Map<String, dynamic>.from(data);

    final channels = <SalesChannel>[];
    for (final row in jsonList(map['channels'])) {
      if (row is Map) {
        channels.add(SalesChannel.fromJson(Map<String, dynamic>.from(row)));
      }
    }

    final imports = <ChannelImport>[];
    for (final row in jsonList(map['imports'])) {
      if (row is Map) {
        imports.add(ChannelImport.fromJson(Map<String, dynamic>.from(row)));
      }
    }

    return SalesChannelView(
      readable: true,
      available: map['available'] == true,
      syncAvailable: map['sync_available'] == true,
      channels: channels,
      imports: imports,
      authorities: _stringList(map['authorities']),
      publicationStates: _stringList(map['publication_states']),
      syncStates: _stringList(map['sync_states']),
    );
  }
}

List<String> _stringList(dynamic value) {
  final out = <String>[];
  for (final v in jsonList(value)) {
    out.add(v.toString());
  }
  return out;
}

String _string(dynamic value) => value == null ? '' : value.toString();

String? _nullableString(dynamic value) {
  if (value == null) {
    return null;
  }
  final s = value.toString();
  return s.isEmpty ? null : s;
}

int? _int(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value);
  }
  return null;
}
