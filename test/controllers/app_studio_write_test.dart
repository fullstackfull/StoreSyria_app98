import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/app_studio_controller/app_studio_controller.dart';
import 'package:store_go_app/translations/ar.dart';
import 'package:store_go_app/translations/en.dart';

import '../support/screen_harness.dart';

/// `AB-04` (Phase 07 App Builder) — THE APP STUDIO WORKSPACE CLIENT, DRIVEN THROUGH THE REAL REPOSITORY.
/// =================================================================================================
///
/// The read and the two writes share the `app-studio` stem and differ by verb (`GET app-studio`,
/// `POST app-studio/project`, `POST app-studio/draft`), so the stub rules are keyed by method+path —
/// the trap `return_policy_write_test`/`backorder_policy_write_test` record. The properties that matter
/// and are invisible to a fake repository: the draft save sends `{form, row_version}` and NO store id;
/// a stale `row_version` is refused with `outcome: conflict` rather than overwriting; the client adopts
/// the envelope the write door reads back; and `lang` is always asked for (the admin API never runs
/// SetLocate).
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  Map<String, Object?> created({
    String state = 'active',
    String storeKey = 'st_0123456789abcdefghijklmno',
    bool configured = false,
    int rowVersion = 1,
    bool hasDraft = true,
    String? outcome,
    String? message,
  }) {
    final data = <String, Object?>{
      'state': state,
      'store_key': storeKey,
      'template_pin': null,
      'draft': hasDraft
          ? <String, Object?>{
              'form_schema_version': 1,
              'row_version': rowVersion,
              'has_configuration': configured,
              'updated_at': '2026-12-21T00:00:00+00:00',
              'form': configured
                  ? <String, Object?>{'app_name': 'Acme', 'primary_color': '#0a7'}
                  : <String, Object?>{},
            }
          : null,
    };
    if (outcome != null) data['outcome'] = outcome;

    return <String, Object?>{'status': 1, 'message': message ?? 'app_studio_project', 'data': data};
  }

  Map<String, Object?> notCreated() => <String, Object?>{
        'status': 1,
        'message': 'app_studio_project',
        'data': <String, Object?>{'state': 'not_created'},
      };

  Map<String, Object?> refusal(String outcome, String message) => <String, Object?>{
        'status': 0,
        'message': message,
        'data': <String, Object?>{'outcome': outcome},
      };

  ({AppStudioController controller, ApiStub api, List<({String path, String body})> writes}) open({
    Object? readBody,
    Object? draftBody,
    Object? projectBody,
  }) {
    final ApiStub api = ApiStub();
    final List<({String path, String body})> writes = <({String path, String body})>[];

    api
        .on('app-studio/draft', draftBody ?? created(configured: true, rowVersion: 2, outcome: 'saved'),
            method: 'POST')
        .on('app-studio/project', projectBody ?? created(), method: 'POST')
        .on('app-studio', readBody ?? notCreated(), method: 'GET');

    api.onRequest = (path, body) {
      if (path.contains('app-studio') && body.isNotEmpty && body != '{}') {
        writes.add((path: path, body: body));
      }
    };

    return (controller: AppStudioController(), api: api, writes: writes);
  }

  test('a not-created payload reads as no project', () async {
    final o = open();

    await runWithApi(o.api, () async => o.controller.load());

    expect(o.controller.project.value.created, isFalse);
    expect(o.controller.errorMessage.value, isEmpty);
    expect(o.api.calls.any((c) => c.contains('lang=')), isTrue,
        reason: 'the admin API never runs SetLocate, so the locale has to be asked for');
  });

  test('a created, configured payload reads back its state and draft version', () async {
    final o = open(readBody: created(configured: true, rowVersion: 3));

    await runWithApi(o.api, () async => o.controller.load());

    expect(o.controller.project.value.created, isTrue);
    expect(o.controller.project.value.hasConfiguration, isTrue);
    expect(o.controller.project.value.rowVersion, 3);
    expect(o.controller.project.value.storeKey, startsWith('st_'));
    // The saved secret-free config round-trips so the editor can prefill.
    expect(o.controller.project.value.draftForm['app_name'], 'Acme');
    expect(o.controller.project.value.draft!.field('primary_color'), '#0a7');
  });

  test('creating the project sends no store id and adopts the active state', () async {
    final o = open(projectBody: created(state: 'active'));

    final bool ok = await runWithApi(o.api, () async {
      await o.controller.load();
      return o.controller.createProject('save failed');
    });

    expect(ok, isTrue);
    expect(o.controller.project.value.created, isTrue);
    expect(o.api.calls.any((c) => c.contains('store_id=')), isFalse);
  });

  test('saving the draft posts the form and the row version, and no store id', () async {
    // Start from a created project at row_version 1, so the save carries version 1.
    final o = open(
      readBody: created(configured: false, rowVersion: 1),
      draftBody: created(configured: true, rowVersion: 2, outcome: 'saved'),
    );

    final bool ok = await runWithApi(o.api, () async {
      await o.controller.load();
      return o.controller.saveConfiguration(<String, dynamic>{'app_name': 'My Store'}, 'save failed');
    });

    expect(ok, isTrue);

    final write = o.writes.firstWhere((w) => w.path.contains('app-studio/draft'));
    final Map<String, dynamic> sent = jsonDecode(write.body) as Map<String, dynamic>;

    expect((sent['form'] as Map)['app_name'], 'My Store');
    expect(sent['row_version'], 1, reason: 'the save carries the version the read returned');
    expect(sent.containsKey('store_id'), isFalse);
    // The controller adopts the envelope the write read back (row_version 2, configured).
    expect(o.controller.project.value.rowVersion, 2);
    expect(o.controller.project.value.hasConfiguration, isTrue);
    expect(o.controller.writeSuccess.value, isTrue);
  });

  test('a stale row version is refused with a conflict, not an overwrite', () async {
    final o = open(
      readBody: created(configured: true, rowVersion: 1),
      draftBody: refusal('conflict', 'The draft changed since you loaded it; reload and try again.'),
    );

    final bool ok = await runWithApi(o.api, () async {
      await o.controller.load();
      return o.controller.saveConfiguration(<String, dynamic>{'app_name': 'Hijack'}, 'save failed');
    });

    expect(ok, isFalse);
    expect(o.controller.writeSuccess.value, isFalse);
    expect(o.controller.writeMessage.value, contains('reload'));
  });

  test('a not_authorised read is an error, not an empty project', () async {
    final o = open(readBody: refusal('not_authorised', 'This app builder is for store accounts.'));

    await runWithApi(o.api, () async => o.controller.load());

    expect(o.controller.errorMessage.value, isNotEmpty);
    expect(o.controller.project.value.created, isFalse);
    expect(o.controller.project.value.readable, isFalse);
  });

  // -----------------------------------------------------------------------------------------------
  //  AB-04 v3 — asset upload
  // -----------------------------------------------------------------------------------------------

  Map<String, Object?> assetsEnvelope(List<Map<String, Object?>> assets, {String? outcome}) {
    final data = <String, Object?>{'assets': assets};
    if (outcome != null) data['outcome'] = outcome;

    return <String, Object?>{'status': 1, 'message': 'app_studio_assets', 'data': data};
  }

  Map<String, Object?> imageAsset(int id, String name) => <String, Object?>{
        'id': id, 'kind': 'image', 'media_type': 'image/png', 'size_bytes': 12,
        'width': 1, 'height': 1, 'original_name': name, 'client_app_id': null,
        'meta': null, 'created_at': '2026-12-21T00:00:00+00:00',
      };

  test('loadAssets parses the asset list', () async {
    // A dedicated stub: the only GET loadAssets makes is to app-studio/assets.
    final api = ApiStub()..on('app-studio/assets', assetsEnvelope([imageAsset(1, 'logo.png')]), method: 'GET');
    final controller = AppStudioController();

    await runWithApi(api, () async => controller.loadAssets());

    expect(controller.assets.length, 1);
    expect(controller.assets.first.kind, 'image');
    expect(controller.assets.first.originalName, 'logo.png');
  });

  test('uploadAsset sends the kind and adopts the refreshed list on success', () async {
    final tmp = File('${Directory.systemTemp.path}/appstudio_upload_${DateTime.now().microsecondsSinceEpoch}.png')
      ..writeAsBytesSync(<int>[1, 2, 3]);
    addTearDown(() {
      if (tmp.existsSync()) tmp.deleteSync();
    });

    final o = open();
    final List<({String path, String body})> uploads = <({String path, String body})>[];
    o.api
      ..on('app-studio/assets', assetsEnvelope([imageAsset(9, 'icon.png')], outcome: 'saved'), method: 'POST')
      ..onRequest = (path, body) {
        if (path.contains('app-studio/assets')) uploads.add((path: path, body: body));
      };

    final bool ok = await runWithApi(o.api, () => o.controller.uploadAsset('image', tmp.path, 'upload failed'));

    expect(ok, isTrue);
    expect(o.controller.uploadSuccess.value, isTrue);
    expect(o.controller.assets.length, 1);
    expect(o.controller.assets.first.id, 9);
    // The multipart body carried the kind and no store id.
    expect(uploads.single.body, contains('image'));
    expect(uploads.single.body.contains('store_id'), isFalse);
  });

  test('uploadAsset surfaces a server refusal without adopting anything', () async {
    final tmp = File('${Directory.systemTemp.path}/appstudio_upload_bad_${DateTime.now().microsecondsSinceEpoch}.json')
      ..writeAsStringSync('{"type":"service_account"}');
    addTearDown(() {
      if (tmp.existsSync()) tmp.deleteSync();
    });

    final o = open();
    o.api.on('app-studio/assets', <String, Object?>{
      'status': 0,
      'message': 'firebase_admin_credentials_present',
      'data': <String, Object?>{'outcome': 'upload_rejected', 'code': 'firebase_admin_credentials_present'},
    }, method: 'POST');

    final bool ok = await runWithApi(o.api, () => o.controller.uploadAsset('firebase_android', tmp.path, 'upload failed'));

    expect(ok, isFalse);
    expect(o.controller.uploadSuccess.value, isFalse);
    expect(o.controller.uploadMessage.value, contains('firebase_admin_credentials_present'));
    expect(o.controller.assets, isEmpty);

    // The sentence is the merchant's language, and a reason this version does not know keeps the server's own.
    Get.addTranslations({'en': en, 'ar': ar});
    Get.locale = const Locale('ar');
    addTearDown(() => Get.locale = null);
    await runWithApi(o.api, () => o.controller.uploadAsset('firebase_android', tmp.path, 'upload failed'));
    expect(o.controller.uploadMessage.value, ar['app_studio_refused_firebase_admin_credentials_present']);

    final later = ApiStub()
      ..on('app-studio/assets', <String, Object?>{
        'status': 0,
        'message': 'A reason from a later server.',
        'data': <String, Object?>{'outcome': 'upload_rejected', 'code': 'something_new'},
      }, method: 'POST');
    await runWithApi(later, () => o.controller.uploadAsset('firebase_android', tmp.path, 'upload failed'));
    expect(o.controller.uploadMessage.value, 'A reason from a later server.');
  });

  // -----------------------------------------------------------------------------------------------
  //  AB-04 v4 — simulated validation preview
  // -----------------------------------------------------------------------------------------------
  //
  // `validate` shares the `app-studio` stem, so each test uses a DEDICATED stub rather than the `open`
  // helper's broad `GET app-studio` rule, which would shadow `app-studio/validate` (the stub matches a
  // path fragment in insertion order). The properties that matter: the result carries `simulated:true`
  // and `ok`; issues carry only code/field/severity; a refusal is surfaced without replacing the last
  // good result; and `lang` is always asked for.

  Map<String, Object?> validation(bool ok, List<Map<String, Object?>> issues) => <String, Object?>{
        'status': 1,
        'message': 'app_studio_validation',
        'data': <String, Object?>{'simulated': true, 'ok': ok, 'issues': issues},
      };

  test('a passing preview reads ok with no issues and is labelled simulated', () async {
    final api = ApiStub()..on('app-studio/validate', validation(true, const []), method: 'GET');
    final controller = AppStudioController();

    await runWithApi(api, () async => controller.validateDraft('preview failed'));

    expect(controller.hasValidated.value, isTrue);
    expect(controller.validation.value.simulated, isTrue);
    expect(controller.validation.value.ok, isTrue);
    expect(controller.validation.value.hasIssues, isFalse);
    expect(controller.validationMessage.value, isEmpty);
    expect(api.calls.any((c) => c.contains('lang=')), isTrue,
        reason: 'the admin API never runs SetLocate, so the locale has to be asked for');
  });

  test('a blocking preview reads not-ok and carries the error issue, code/field/severity only', () async {
    final api = ApiStub()
      ..on(
          'app-studio/validate',
          validation(false, const [
            <String, Object?>{'code': 'app_name_required', 'field': 'app_name', 'severity': 'error'},
            <String, Object?>{'code': 'no_app_icon', 'field': 'assets', 'severity': 'warning'},
          ]),
          method: 'GET');
    final controller = AppStudioController();

    await runWithApi(api, () async => controller.validateDraft('preview failed'));

    expect(controller.validation.value.ok, isFalse);
    expect(controller.validation.value.issues.length, 2);
    final first = controller.validation.value.issues.first;
    expect(first.code, 'app_name_required');
    expect(first.severity, 'error');
    expect(first.isError, isTrue);
    expect(controller.validation.value.issues[1].isWarning, isTrue);
  });

  test('a refused preview surfaces the message and does not replace the last good result', () async {
    final controller = AppStudioController();

    // First a good run, then a refusal: the good result must survive.
    final good = ApiStub()..on('app-studio/validate', validation(true, const []), method: 'GET');
    await runWithApi(good, () async => controller.validateDraft('preview failed'));
    expect(controller.validation.value.ok, isTrue);

    final refused = ApiStub()
      ..on('app-studio/validate', refusal('not_authorised', 'This app builder is for store accounts.'),
          method: 'GET');
    await runWithApi(refused, () async => controller.validateDraft('preview failed'));

    expect(controller.validationMessage.value, contains('store accounts'));
    expect(controller.validation.value.ok, isTrue, reason: 'the last good result is kept on a refusal');
  });

  // -----------------------------------------------------------------------------------------------
  //  AB-04 v5 — capability menu
  // -----------------------------------------------------------------------------------------------
  //
  // `capabilities` shares the `app-studio` stem, so a DEDICATED stub is used. The properties that
  // matter: the menu + the merchant's merged `selected` are read; a locked capability cannot be
  // toggled locally; and a save MERGES the choices onto the existing draft form (preserving identity
  // fields) and posts them through the ordinary draft-save door under `form.capabilities`.

  Map<String, Object?> capabilityMenu() => <String, Object?>{
        'status': 1,
        'message': 'app_studio_capabilities',
        'data': <String, Object?>{
          'template_version': '1.0.0',
          'capabilities': <Object?>[
            <String, Object?>{'key': 'push', 'default': true, 'locked': false, 'label_en': 'Push', 'label_ar': 'الإشعارات', 'selected': true},
            <String, Object?>{'key': 'wishlist', 'default': false, 'locked': false, 'label_en': 'Wishlist', 'label_ar': 'المفضلة', 'selected': false},
            <String, Object?>{'key': 'catalogue', 'default': true, 'locked': true, 'label_en': 'Catalogue', 'label_ar': 'الكتالوج', 'selected': true},
          ],
        },
      };

  test('loadCapabilities reads the menu, the template version and the merged selections', () async {
    final api = ApiStub()..on('app-studio/capabilities', capabilityMenu(), method: 'GET');
    final controller = AppStudioController();

    await runWithApi(api, () async => controller.loadCapabilities());

    expect(controller.capabilitiesLoaded.value, isTrue);
    expect(controller.templateVersion.value, '1.0.0');
    expect(controller.capabilities.length, 3);
    expect(controller.capabilities.firstWhere((c) => c.key == 'push').selected, isTrue);
    expect(controller.capabilities.firstWhere((c) => c.key == 'wishlist').selected, isFalse);
    // Bilingual labels travel; pick by language.
    expect(controller.capabilities.firstWhere((c) => c.key == 'wishlist').label(true), 'المفضلة');
    expect(api.calls.any((c) => c.contains('lang=')), isTrue);
  });

  test('toggleCapability flips an unlocked capability and ignores a locked one', () async {
    final api = ApiStub()..on('app-studio/capabilities', capabilityMenu(), method: 'GET');
    final controller = AppStudioController();
    await runWithApi(api, () async => controller.loadCapabilities());

    controller.toggleCapability('wishlist', true);
    expect(controller.capabilities.firstWhere((c) => c.key == 'wishlist').selected, isTrue);

    controller.toggleCapability('catalogue', false);
    expect(controller.capabilities.firstWhere((c) => c.key == 'catalogue').selected, isTrue,
        reason: 'a locked capability cannot be toggled off locally');
  });

  test('saveCapabilities merges the choices onto the draft form and posts them, no store id', () async {
    // Start from a created project carrying an app_name, so the merge must preserve it.
    final List<({String path, String body})> writes = <({String path, String body})>[];
    final api = ApiStub()
      ..on('app-studio/draft', created(configured: true, rowVersion: 3, outcome: 'saved'), method: 'POST')
      ..on('app-studio/capabilities', capabilityMenu(), method: 'GET')
      ..on('app-studio', created(configured: true, rowVersion: 2), method: 'GET')
      ..onRequest = (path, body) {
        if (path.contains('app-studio/draft')) writes.add((path: path, body: body));
      };
    final controller = AppStudioController();

    final bool ok = await runWithApi(api, () async {
      await controller.load();
      await controller.loadCapabilities();
      controller.toggleCapability('wishlist', true);
      return controller.saveCapabilities('capabilities failed');
    });

    expect(ok, isTrue);
    final write = writes.firstWhere((w) => w.path.contains('app-studio/draft'));
    final sent = jsonDecode(write.body) as Map<String, dynamic>;
    final form = sent['form'] as Map<String, dynamic>;
    expect(form['app_name'], 'Acme', reason: 'the identity field is preserved by the merge');
    expect((form['capabilities'] as Map)['wishlist'], true, reason: 'the chosen capability is sent');
    expect(sent.containsKey('store_id'), isFalse);
  });

  test('saving some fields keeps the rest of the saved form, and null removes one', () async {
    final o = open(readBody: created(configured: true, rowVersion: 3));
    await runWithApi(o.api, () async {
      await o.controller.load();
      return o.controller.saveConfiguration(
          <String, dynamic>{'android_application_id': 'test.acme.shop', 'primary_color': null}, 'save failed');
    });

    final Map<String, dynamic> body =
        jsonDecode(o.writes.lastWhere((w) => w.path.contains('app-studio/draft')).body) as Map<String, dynamic>;
    expect(body['form'], <String, dynamic>{'app_name': 'Acme', 'android_application_id': 'test.acme.shop'});
  });

  Map<String, Object?> builds(List<Map<String, Object?>> rows) => <String, Object?>{
        'status': 1,
        'message': 'app_studio_exports',
        'data': <String, Object?>{'exports': rows},
      };

  test('a build is requested without a store id and the history is read back', () async {
    final ApiStub api = ApiStub()
      ..on('app-studio/generate',
          <String, Object?>{'status': 1, 'message': 'ok', 'data': <String, Object?>{'outcome': 'queued', 'id': 7}},
          method: 'POST')
      ..on('app-studio/exports', builds(<Map<String, Object?>>[
        <String, Object?>{'id': 7, 'state': 'queued', 'created_at': '2026-12-22T08:00:00+00:00'},
      ]), method: 'GET');
    final AppStudioController controller = AppStudioController();

    expect(await runWithApi(api, () => controller.generate('failed')), isTrue);
    expect(controller.exports.single.id, 7);
    expect(controller.exports.single.isLive, isTrue);
    expect(api.calls.any((c) => c.contains('store_id=')), isFalse);
  });

  test('a build refused for an incomplete form shows the reasons in the check panel', () async {
    final ApiStub api = ApiStub()
      ..on('app-studio/generate', <String, Object?>{
        'status': 0,
        'message': 'Some app details are missing.',
        'data': <String, Object?>{
          'outcome': 'generate_rejected',
          'code': 'configuration_incomplete',
          'issues': <Object?>[
            <String, Object?>{'code': 'firebase_ios_required', 'field': 'firebase_ios', 'severity': 'error'},
          ],
        },
      }, method: 'POST');
    final AppStudioController controller = AppStudioController();

    expect(await runWithApi(api, () => controller.generate('failed')), isFalse);
    expect(controller.generateMessage.value, 'Some app details are missing.');
    expect(controller.hasValidated.value, isTrue);
    expect(controller.validation.value.ok, isFalse);
    expect(controller.validation.value.issues.single.code, 'firebase_ios_required');
  });

  test('an unreadable history says so, and never empties a list already shown', () async {
    final AppStudioController controller = AppStudioController();
    final ApiStub down = ApiStub()..on('app-studio/exports', refusal('no_store', 'no'), method: 'GET');
    await runWithApi(down, () => controller.loadExports());
    expect(controller.exportsFailed.value, isTrue);

    final ApiStub up = ApiStub()
      ..on('app-studio/exports', builds(<Map<String, Object?>>[
        <String, Object?>{'id': 1, 'state': 'succeeded'},
      ]), method: 'GET');
    await runWithApi(up, () => controller.loadExports());
    expect(controller.exportsFailed.value, isFalse);

    await runWithApi(down, () => controller.loadExports());
    expect(controller.exports.length, 1);
    expect(controller.exportsFailed.value, isFalse);
  });

  /// Every code `AppStudioDraftValidator`, `AppStudioManifestCompiler` and `AppStudioArtworkBuilder`
  /// can send. A code missing here reaches the merchant as `ios_team_id_invalid`.
  test('every reason the server can give has a sentence in both languages', () {
    for (final String code in <String>[
      'app_name_required', 'app_name_long', 'slogan_long', 'short_description_long',
      'short_description_too_long', 'version_invalid', 'build_number_invalid',
      'android_application_id_required', 'android_application_id_invalid', 'ios_bundle_id_invalid',
      'url_scheme_invalid', 'primary_color_invalid', 'secondary_color_invalid', 'upload_key_alias_required',
      'upload_key_alias_invalid', 'upload_certificate_invalid', 'ios_team_id_required', 'ios_team_id_invalid',
      'provisioning_profile_required', 'provisioning_profile_invalid', 'asset_unavailable', 'no_app_icon',
      'firebase_one_platform', 'firebase_android_required', 'firebase_ios_required', 'firebase_app_mismatch',
      'platform_api_url_invalid', 'store_unavailable', 'not_created', 'image_too_large', 'image_too_small',
      'image_unreadable', 'icon_not_square', 'icon_too_small', 'icon_small', 'logo_needs_transparency',
      'logo_no_shape', 'app_name_invalid', 'slogan_invalid', 'short_description_invalid',
      'firebase_app_already_registered',
    ]) {
      expect(en, contains('app_studio_issue_$code'));
      expect(ar, contains('app_studio_issue_$code'));
    }
    for (final String code in <String>[
      'not_authorised', 'no_store', 'conflict', 'busy', 'no_template', 'empty_draft', 'configuration_incomplete',
      'form_too_long', 'save_rejected', 'unknown_kind', 'no_file', 'file_empty', 'image_file_too_big',
      'image_type_unsupported', 'firebase_file_too_big', 'firebase_file_unreadable',
      'firebase_admin_credentials_present', 'firebase_app_already_registered', 'storage_full', 'storage_unavailable',
    ]) {
      expect(en, contains('app_studio_refused_$code'));
      expect(ar, contains('app_studio_refused_$code'));
    }
  });
}
