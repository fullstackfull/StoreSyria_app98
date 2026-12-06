/// STORE PAYMENT METHOD CONFIGURATION -- the three gateways a merchant can set up from this app.
/// =================================================================================================
///
/// WHY THIS EXISTS. `PaymentSettingScreen` could only LIST the methods that were already switched
/// on (`getActivePaymentMethods`), so a merchant holding nothing but this app had no way to turn
/// Cash on Delivery on, publish the bank account a shopper is told to transfer into, or enter their
/// Stripe keys. Six endpoints for exactly that have existed on the admin API all along --
/// `get-cod-payment` / `cod-payment`, `get-bank-payment` / `bank-payment`,
/// `get-stripe-payment` / `stripe-payment` -- and nothing in this app called any of them. The
/// merchant's answer to "how do I get paid" was "open a desktop browser".
///
/// -------------------------------------------------------------------------------------------------
///  THE REQUEST SHAPE IS SPELLED ONCE, HERE
/// -------------------------------------------------------------------------------------------------
///
/// The three write handlers do NOT share a field vocabulary -- COD writes `cod_info`, bank transfer
/// writes `bank_transfer` (not `bank_transfer_info`), Stripe writes `stripe_unfo` (the server's own
/// spelling, kept because it is the settings ROW NAME every reader looks up). Spreading three
/// near-identical-but-not vocabularies across a screen, a controller and a repository is how one of
/// them silently stops being written. [PaymentGatewayKind] therefore carries the whole per-gateway
/// contract -- paths, field names, labels -- and `test/models/payment_gateway_config_test.dart`
/// asserts the field sets in both directions, so an incomplete edit fails instead of posting a body
/// with a stale key.
///
/// -------------------------------------------------------------------------------------------------
///  `CURRENCY` AND `CURRENCY_NAME` ARE REQUIRED BY ALL THREE WRITERS AND ARE NOT EDITABLE HERE
/// -------------------------------------------------------------------------------------------------
///
/// Every one of the three POST handlers validates `CURRENCY` and `CURRENCY_NAME` as `required` and
/// writes them back into `settings`. They are the currency the payment gateways charge in, and
/// `PaymentService::processStripe` reads `CURRENCY_NAME` to decide whether the amount is a
/// zero-decimal currency -- i.e. a wrong value here multiplies or divides a charge by 100.
///
/// DECISION (lane P, 2026-12-06): this app ROUND-TRIPS them and never lets the merchant retype
/// them. The read handler returns the stored pair, [toFields] sends exactly that pair back, and the
/// screen shows it read-only with a pointer to Store language and currencies, which is the one
/// surface that owns the store's currency. A free-text currency box on a phone, in a form whose
/// subject is something else, is a way to break pricing by accident; and the tie-break order in the
/// owner's directive puts financial correctness above convenience.
///
/// When the store has no stored pair yet -- a store that has never opened the web payment settings
/// page -- the caller supplies the fallback from `getCurrentLanguageAndCurrency`
/// (`data.current_currency.code` / `.name`), which is the store's own default currency and is the
/// value those rows would have been given anyway. [PaymentGatewayConfig.withCurrencyFallback] is
/// that step, and it never overwrites a stored value.
library;

import 'package:get/get.dart';

import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// Which of the three configurable gateways, and everything that differs between them.
class PaymentGatewayKind {
  const PaymentGatewayKind._({
    required this.key,
    required this.readUrl,
    required this.writeUrl,
    required this.enabledField,
    required this.infoField,
    required this.imageField,
    required this.carriesStripeKeys,
  });

  /// The gateway id the server keys on -- `is_{key}_enabled` is the settings row, and the same
  /// string arrives in `active_methods[].key` from `getActivePaymentMethods`, which is how the list
  /// screen knows whether a gateway is already on without a second request per gateway.
  final String key;

  final String readUrl;
  final String writeUrl;

  /// The `on` / `off` settings row. These are strings and not booleans on the wire: the server
  /// compares `== 'on'` literally, and a `true` would read as off.
  final String enabledField;

  /// The free-text block shown to a SHOPPER at checkout -- payment instructions for COD, the bank
  /// account and IBAN for a transfer, whatever the merchant wants said for Stripe. Three different
  /// row names for the same idea; see the file docblock.
  final String infoField;

  /// The badge image row. The server only writes it when the gateway is being ENABLED and a file is
  /// actually attached, and it deletes the previously stored file through `StoredUpload` first.
  final String imageField;

  /// Whether `publishable_key` and `stripe_secret` belong on this gateway's body.
  final bool carriesStripeKeys;

  static final PaymentGatewayKind cod = PaymentGatewayKind._(
    key: 'cod',
    readUrl: API.getCodPaymentUrl,
    writeUrl: API.codPaymentUrl,
    enabledField: 'is_cod_enabled',
    infoField: 'cod_info',
    imageField: 'cod_image',
    carriesStripeKeys: false,
  );

  static final PaymentGatewayKind bankTransfer = PaymentGatewayKind._(
    key: 'bank_transfer',
    readUrl: API.getBankPaymentUrl,
    writeUrl: API.bankPaymentUrl,
    enabledField: 'is_bank_transfer_enabled',
    infoField: 'bank_transfer',
    imageField: 'bank_transfer_image',
    carriesStripeKeys: false,
  );

  static final PaymentGatewayKind stripe = PaymentGatewayKind._(
    key: 'stripe',
    readUrl: API.getStripePaymentUrl,
    writeUrl: API.stripePaymentUrl,
    enabledField: 'is_stripe_enabled',
    infoField: 'stripe_unfo',
    imageField: 'stripe_image',
    carriesStripeKeys: true,
  );

  /// In the order a merchant meets them: cash first, because that is how most Syrian orders are
  /// actually paid, then the bank transfer, then the card gateway.
  static List<PaymentGatewayKind> get all => <PaymentGatewayKind>[
        cod,
        bankTransfer,
        stripe,
      ];

  static PaymentGatewayKind? forKey(String? key) {
    final String wanted = key?.trim().toLowerCase() ?? '';

    for (final PaymentGatewayKind kind in all) {
      if (kind.key == wanted) return kind;
    }

    return null;
  }

  /// THE FOUR MERCHANT-FACING STRINGS, EACH A LITERAL `.tr`.
  ///
  /// Written as switches over literals rather than as a `labelKey` field the screen calls `.tr`
  /// on, because `test/translations/every_tr_key_resolves_test.dart` can only resolve a `.tr` on a
  /// STRING LITERAL: a key held in a field is counted as unresolvable and needs a human to confirm
  /// every value it can take is in both maps. Eight such calls would have been eight keys no
  /// census could check -- which is how a key present in `en.dart` and forgotten in `ar.dart`
  /// ships the identifier itself to an Arabic merchant. `CodCollector.labelFor` is the same
  /// arrangement for the same reason.
  String get label {
    switch (key) {
      case 'cod':
        return 'gateway_cod'.tr;
      case 'bank_transfer':
        return 'gateway_bank_transfer'.tr;
      case 'stripe':
        return 'gateway_stripe'.tr;
      default:
        return key;
    }
  }

  /// The one line under the name, saying what the merchant is switching on.
  String get description {
    switch (key) {
      case 'cod':
        return 'gateway_cod_description'.tr;
      case 'bank_transfer':
        return 'gateway_bank_transfer_description'.tr;
      case 'stripe':
        return 'gateway_stripe_description'.tr;
      default:
        return '';
    }
  }

  /// The heading over the free-text block -- which is a different thing per gateway: payment
  /// instructions, bank account details, a note beside a card form.
  String get infoLabel {
    switch (key) {
      case 'cod':
        return 'gateway_cod_info_label'.tr;
      case 'bank_transfer':
        return 'gateway_bank_transfer_info_label'.tr;
      case 'stripe':
        return 'gateway_stripe_info_label'.tr;
      default:
        return '';
    }
  }

  String get infoHint {
    switch (key) {
      case 'cod':
        return 'gateway_cod_info_hint'.tr;
      case 'bank_transfer':
        return 'gateway_bank_transfer_info_hint'.tr;
      case 'stripe':
        return 'gateway_stripe_info_hint'.tr;
      default:
        return '';
    }
  }
}

/// One gateway's stored configuration, as the read handler reports it.
class PaymentGatewayConfig {
  const PaymentGatewayConfig({
    required this.enabled,
    required this.info,
    required this.currency,
    required this.currencyName,
    required this.imagePath,
    required this.publishableKey,
    required this.secretKey,
  });

  /// Nothing configured. What a store that has never opened a payment settings page looks like, and
  /// also what the screen shows when the read handler answers its own
  /// `COD Setting Data not found!` -- which is a legitimate "not configured yet" and NOT a fault,
  /// so it must not render as an error state.
  static const PaymentGatewayConfig empty = PaymentGatewayConfig(
    enabled: false,
    info: '',
    currency: '',
    currencyName: '',
    imagePath: '',
    publishableKey: '',
    secretKey: '',
  );

  final bool enabled;
  final String info;

  /// The currency SYMBOL (`$`), as the settings row stores it. Read-only here; see the file
  /// docblock.
  final String currency;

  /// The currency CODE (`USD`). The server's row is named `CURRENCY_NAME` and holds the ISO code,
  /// not a human name -- `PaymentService::processStripe` compares it against `['MGA', 'BIF', ...]`.
  final String currencyName;

  /// The stored badge path, relative to the image base url. Never a local file path.
  final String imagePath;

  /// Stripe only. Public by design -- it ships inside a checkout page.
  final String publishableKey;

  /// Stripe only. THE LIVE SECRET.
  ///
  /// It is held so that [toFields] can send it back unchanged, and that is not optional: the write
  /// handler does `$post['stripe_secret'] = !empty($request->stripe_secret) ? ... : ''`, so a save
  /// that omits it WIPES the stored credential and silently breaks the merchant's card checkout.
  /// The web panel's own writer was given exactly that defect and had to be repaired
  /// (`PaymentGatewaySecretPersistenceTest`); this client cannot rely on that repair because it
  /// posts to a different handler, so it re-sends the value instead.
  ///
  /// It is NEVER prefilled into a visible field. The web panel's recorded decision is that a
  /// gateway secret is masked even at the cost of being unreadable, because "failing to mask a
  /// secret discloses it to anyone who can see the page" -- and a phone screen in a shop is seen by
  /// more people than a desk. The form offers an empty box meaning "leave the stored key alone".
  final String secretKey;

  bool get hasStoredSecret => secretKey.trim().isNotEmpty;

  /// Whether the merchant has a usable Stripe credential pair, counting one that is already stored.
  /// Mirrors the server's own `required_fields` rule for Stripe, which bites only when a gateway is
  /// being turned ON and treats an already-stored secret as supplied.
  bool get hasStripeCredentials =>
      publishableKey.trim().isNotEmpty && secretKey.trim().isNotEmpty;

  /// Read one gateway's payload BY ITS OWN FIELD NAMES.
  ///
  /// Takes the [kind] rather than sniffing for whichever of `cod_info` / `bank_transfer` /
  /// `stripe_unfo` happens to be non-empty: the three read handlers answer with overlapping key
  /// sets (all three send `CURRENCY` and `CURRENCY_NAME`), and a first-non-empty scan would read
  /// another gateway's instructions into this one the moment a handler is widened. Every key is
  /// optional, so an older server answering with fewer reads as "not configured" rather than
  /// throwing.
  factory PaymentGatewayConfig.fromJson(
    Map<String, dynamic> json, {
    required PaymentGatewayKind kind,
  }) {
    return PaymentGatewayConfig(
      enabled: isOn(json[kind.enabledField]),
      info: _text(json[kind.infoField]),
      currency: _text(json['CURRENCY']),
      currencyName: _text(json['CURRENCY_NAME']),
      imagePath: _text(json[kind.imageField]),
      publishableKey:
          kind.carriesStripeKeys ? _text(json['publishable_key']) : '',
      secretKey: kind.carriesStripeKeys ? _text(json['stripe_secret']) : '',
    );
  }

  PaymentGatewayConfig copyWith({
    bool? enabled,
    String? info,
    String? currency,
    String? currencyName,
    String? imagePath,
    String? publishableKey,
    String? secretKey,
  }) {
    return PaymentGatewayConfig(
      enabled: enabled ?? this.enabled,
      info: info ?? this.info,
      currency: currency ?? this.currency,
      currencyName: currencyName ?? this.currencyName,
      imagePath: imagePath ?? this.imagePath,
      publishableKey: publishableKey ?? this.publishableKey,
      secretKey: secretKey ?? this.secretKey,
    );
  }

  /// Fill in the store's default currency ONLY where nothing is stored. Never overwrites: a store
  /// whose payment settings already say USD keeps USD even if its storefront default has since
  /// moved, because that pair is what the gateways are actually configured against.
  PaymentGatewayConfig withCurrencyFallback({
    required String currency,
    required String currencyName,
  }) {
    return copyWith(
      currency: this.currency.trim().isEmpty ? currency.trim() : this.currency,
      currencyName: this.currencyName.trim().isEmpty
          ? currencyName.trim()
          : this.currencyName,
    );
  }

  /// The multipart body for this gateway's write handler.
  ///
  /// MULTIPART AND NOT JSON, for every save, because the badge image rides on the same request and
  /// the handlers read their scalars the same way either side of that choice.
  ///
  /// `store_id` IS SENT. Unlike the order endpoints, these six take it: the handler resolves it
  /// through `resolveOwnedStore()` and then authorises the caller against the resolved store, so
  /// the id is a selector among the caller's OWN stores rather than a tenant predicate -- which is
  /// why sending it is not the "tenant check built from caller input" hazard. A merchant with two
  /// stores needs it to say which one they are configuring.
  Map<String, String> toFields({
    required PaymentGatewayKind kind,
    required String storeId,
  }) {
    final Map<String, String> fields = <String, String>{
      'store_id': storeId,
      'CURRENCY': currency,
      'CURRENCY_NAME': currencyName,
      kind.enabledField: enabled ? 'on' : 'off',
      kind.infoField: enabled ? info.trim() : '',
    };

    if (kind.carriesStripeKeys) {
      fields['publishable_key'] = enabled ? publishableKey.trim() : '';
      fields['stripe_secret'] = enabled ? secretKey.trim() : '';
    }

    return fields;
  }

  /// `'on'` is the only true, matching the server's literal comparison. `'1'` is accepted too
  /// because `getActivePaymentMethods` treats it as on, and a settings row written by an older
  /// panel can hold it.
  static bool isOn(dynamic value) {
    if (value is bool) return value;

    final String text = value?.toString().trim().toLowerCase() ?? '';

    return text == 'on' || text == '1';
  }

  static String _text(dynamic value) => value?.toString().trim() ?? '';
}

/// The store's default currency, used only as the fallback described in the file docblock.
class StoreDefaultCurrency {
  const StoreDefaultCurrency({required this.symbol, required this.code});

  static const StoreDefaultCurrency unknown =
      StoreDefaultCurrency(symbol: '', code: '');

  /// `$`
  final String symbol;

  /// `USD`
  final String code;

  bool get isUsable => symbol.isNotEmpty && code.isNotEmpty;

  /// Reads `data.current_currency` off `getCurrentLanguageAndCurrency`.
  factory StoreDefaultCurrency.fromResponse(dynamic body) {
    final Map<String, dynamic> data =
        jsonMap(body is Map ? body['data'] : null);
    final Map<String, dynamic> currency = jsonMap(data['current_currency']);

    return StoreDefaultCurrency(
      symbol: currency['symbol']?.toString().trim() ?? '',
      code: currency['code']?.toString().trim() ?? '',
    );
  }
}
