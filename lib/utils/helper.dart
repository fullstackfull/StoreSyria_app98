import 'package:flutter/material.dart';
import 'package:html/parser.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

String parseHtmlString(String? htmlString) {
  var document = parse(htmlString);
  return parse(document.body!.text).documentElement!.text;
}

/// PARSES, OR ANSWERS `null` -- IT DOES NOT THROW.
///
/// This was `DateTime.parse(strDate)`, and `DateTime.parse('')` throws `FormatException: Invalid
/// date format`. Five of the eighteen `dateFormatted` call sites hand it `x ?? ''`, so every one
/// of them was a crash waiting for a row whose date the server did not send -- measured on
/// `ProductDetailScreen`, where a product with no `created_at` threw while BUILDING the basic-info
/// card and took the whole screen down (an error box where the product was, at every size).
/// The `?? ''` at those call sites says the authors expected an absent date; `''` was simply not
/// a value this function could accept.
DateTime? tryParseDateTime(String strDate) => DateTime.tryParse(strDate.trim());

/// THE ACTIVE LOCALE, OR ENGLISH. `Get.locale` is null before the app's locale is applied --
/// which is the case in a plain widget test -- so this falls back rather than throwing.
String _activeDateLocale() {
  final code = Get.locale?.languageCode;

  return (code == null || code.isEmpty) ? 'en' : code;
}

/// FORMATS IN THE MERCHANT'S LANGUAGE, not in en_US.
///
/// `DateFormat(format)` with no locale always resolves `MMM` to an English abbreviation, so an
/// Arabic screen printed `Nov` -- and a Latin date inside an RTL line reorders, which is how the
/// coupon redemption history came to read `Nov 2026 01`. The symbols are loaded once in `main()`
/// by `initializeDateFormatting()`; without that call this constructor throws for `ar`.
DateFormat formatDateTime(String format) => DateFormat(format, _activeDateLocale());

/// AN ABSENT OR UNREADABLE DATE FORMATS AS THE EMPTY STRING, not as an exception.
///
/// A row with no date prints nothing where its date would be. The alternative -- a thrown
/// `FormatException` inside `build` -- replaces the entire screen with an error box, which is a
/// strictly worse answer to "this field is empty" and is what shipped. Nothing here invents a
/// date: there is no `DateTime.now()` fallback, because a made-up date on an order or a product
/// is a lie a merchant would act on.
String dateFormatted({required String date, required String formatType}) {
  final parsed = tryParseDateTime(date);

  return parsed == null ? '' : formatDateTime(formatType).format(parsed);
}

enum FormatType {
  dateTime,
  dateTime2,
  date,
  time,
  ddMMMYYYY,
}


String formatForDateTime(FormatType formatType) {
  switch (formatType) {
    case FormatType.date:
      {
        return "dd MMM yyyy";
      }
    case FormatType.dateTime:
      {
        return "dd-MM-yyyy hh:mm a";
      }
    case FormatType.dateTime2:
      {
        return "dd MMM hh:mm a";
      }
    case FormatType.time:
      {
        return "hh:mm a";
      }
    case FormatType.ddMMMYYYY:
      {
        return "dd MMM,yyyy";
      }
  }
}

class HexColor extends Color {
  static int _getColor(String hex) {
    String formattedHex = "FF${hex.toUpperCase().replaceAll("#", "")}";
    return int.parse(formattedHex, radix: 16);
  }

  HexColor(final String hex) : super(_getColor(hex));
}

String getImageUrl(String? url) {
  if (url == null || url.trim().isEmpty) {
    return "";
  }
  if (url.startsWith("http://") || url.startsWith("https://")) {
    return url;
  }
  String cleanedPath = url;
  while (cleanedPath.startsWith('/')) {
    cleanedPath = cleanedPath.substring(1);
  }
  return "https://storesyria.com/$cleanedPath";
}

double parsePriceSafe(String? raw) {
  if (raw == null || raw.trim().isEmpty) return 0.0;

  String cleaned = raw.replaceAll(RegExp(r'[^\d.]'), '').trim();

  if (cleaned.isEmpty) return 0.0;


  final parts = cleaned.split('.');
  if (parts.length > 2) {
    final decimalPart = parts.removeLast();
    cleaned = parts.join('') + '.' + decimalPart;
  }

  return double.tryParse(cleaned) ?? 0.0;
}
String formatPriceRaw(dynamic raw) {
  if (raw == null) return '';
  final value = raw.toString().trim();
  return value;
}

