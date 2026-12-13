import 'dart:async';
import 'dart:io';

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nfc_spool/app_state.dart';
import 'package:nfc_spool/core/nfc/nfc_service.dart';
import 'package:nfc_spool/core/nfc/nfc_tag_transport.dart';
import 'package:nfc_spool/data/openspool/openspool_bin_codec.dart';
import 'package:nfc_spool/data/openspool/openspool_data.dart';
import 'package:nfc_spool/data/qidi/qidi_bin_codec.dart';
import 'package:nfc_spool/data/qidi/qidi_data.dart';
import 'package:nfc_spool/data/qidi/qidi_lists_store.dart';
import 'package:nfc_spool/data/records/record_repository.dart';
import 'package:nfc_spool/data/records/tag_record.dart';
import 'package:nfc_spool/data/snapmaker/snapmaker_models.dart';
import 'package:nfc_spool/data/snapmaker/snapmaker_settings.dart';
import 'package:nfc_spool/services/snapmaker_service.dart';
import 'package:nfc_spool/services/snapmaker_status_service.dart';
import 'package:nfc_spool/ui/widgets/vo_design.dart';

final fixtureQidi = QidiTagData.valveOil(
  filamentId: 'QFA00',
  filamentName: 'QIDI PLA Basic',
  colors: [0xF2B05A],
);
const fixtureLegacy = QidiTagData(materialId: 1, colorId: 1, manufacturerId: 1);
const fixtureOs = OpenSpoolTagData(
  brand: 'Polymaker',
  type: 'PETG',
  subtype: 'Basic',
  colorHex: '#F2B05A',
  minTemp: 230,
  maxTemp: 250,
  bedMinTemp: 70,
  bedMaxTemp: 80,
  weight: 1000,
  diameter: 1.75,
  alpha: 'FF',
  id: 'VO-FIXTURE',
);

TagRecord fixtureRecord(String id, {bool os = false, bool legacy = false}) =>
    TagRecord(
      id: id,
      name: os
          ? 'Polymaker PETG · Amber'
          : legacy
          ? 'QIDI legacy · PLA'
          : 'QIDI PLA Basic · Amber',
      type: os ? TagRecordType.openspool : TagRecordType.qidi,
      createdAt: DateTime(2026, 12, 1, 12),
      updatedAt: DateTime(2026, 12, 1, 12),
      qidiData: os
          ? null
          : legacy
          ? fixtureLegacy
          : fixtureQidi,
      qidiModel: os ? null : QidiPrinterModel.plus4,
      openspoolData: os ? fixtureOs : null,
      openspoolProfile: os ? OpenSpoolProfile.u1 : null,
      openspoolTier: os ? OpenSpoolTier.all : null,
    );

class MemoryRecords extends RecordRepository {
  final items = <TagRecord>[];
  @override
  bool get isLoaded => true;
  @override
  List<TagRecord> get records => List.unmodifiable(items);
  @override
  Future<void> ensureLoaded() async {}
  @override
  Future<void> rename(String id, String name) async {
    final i = items.indexWhere((r) => r.id == id);
    items[i] = items[i].copyWith(name: name);
    notifyListeners();
  }

  @override
  Future<void> delete(String id) async {
    items.removeWhere((r) => r.id == id);
    notifyListeners();
  }

  @override
  Future<TagRecord> saveQidi({
    required QidiPrinterModel model,
    required QidiTagData data,
    String? name,
  }) async {
    final r = fixtureRecord('saved');
    items.add(r);
    notifyListeners();
    return r;
  }
}

class FixtureStatus extends SnapmakerStatusService {
  bool fail = false;
  Completer<bool>? gate;
  @override
  List<SnapmakerToolHead> get toolHeads => const [
    SnapmakerToolHead(
      index: 0,
      material: 'PETG',
      subtype: 'Basic',
      colorHex: '#F2B05A',
      empty: false,
    ),
    SnapmakerToolHead(
      index: 1,
      material: '',
      subtype: '',
      colorHex: '',
      empty: true,
    ),
  ];
  @override
  String? get error => fail
      ? 'Не удалось связаться со Snapmaker. Проверьте настройки и сеть.'
      : null;
  @override
  bool get isBlocked => fail;
  @override
  Future<bool> check({required String host, required int port}) async {
    checkedHost = host;
    checkedPort = port;
    return gate != null ? gate!.future : !fail;
  }

  String? checkedHost;
  int? checkedPort;
}

class FixturePrinter extends SnapmakerService {
  FixturePrinter() : super(host: 'fixture.invalid', port: 7125);
  final sendGate = Completer<void>();
  @override
  Future<bool> getFilamentDetected(int toolHead) async => true;
  @override
  Future<void> sendTag(int toolHead, SnapmakerTagPayload payload) =>
      sendGate.future;
  @override
  void close() {}
}

class FixtureTransport implements NfcTagTransport {
  FixtureTransport.qidi(QidiTagData data)
    : isQidi = true,
      memory = QidiBinCodec.encode(data);
  FixtureTransport.os({OpenSpoolProfile profile = OpenSpoolProfile.standard})
    : isQidi = false,
      memory = OpenSpoolBinCodec.encode(
        fixtureOs,
        profile: profile,
        tier: OpenSpoolTier.standard,
      );
  final bool isQidi;
  final Uint8List memory;
  bool fail = false;
  Completer<void>? gate;
  int opens = 0;
  @override
  Future<NfcTagInfo> open({
    Duration timeout = const Duration(seconds: 20),
  }) async {
    opens++;
    if (gate != null) await gate!.future;
    if (fail) throw NfcTagException('NFC недоступен.');
    return NfcTagInfo(
      kind: isQidi ? NfcTagKind.mifareClassic : NfcTagKind.ntag,
      uid: Uint8List.fromList([4, 17, 34, 51, 68, 85, 102]),
      rawType: 'fixture',
    );
  }

  @override
  Future<void> close() async {}
  @override
  Future<Uint8List> readMifareBlock(int block, Uint8List keyA) async =>
      Uint8List.sublistView(memory, block * 16, block * 16 + 16);
  @override
  Future<void> writeMifareBlock(
    int block,
    Uint8List data,
    Uint8List keyA,
  ) async {
    memory.setRange(block * 16, block * 16 + 16, data);
  }

  @override
  Future<Uint8List> transceive(Uint8List command) async {
    final offset = command[1] * 4;
    if (command[0] == 0x30) {
      return Uint8List.sublistView(memory, offset, offset + 16);
    }
    if (command[0] == 0xA2) {
      memory.setRange(offset, offset + 4, command.sublist(2, 6));
      return Uint8List.fromList([0x0A]);
    }
    return Uint8List(0);
  }
}

class DesignHarness {
  DesignHarness(
    this.tester, {
    this.language = AppLanguage.ru,
    this.width = 390,
    this.scale = 1,
  });
  final WidgetTester tester;
  final AppLanguage language;
  final double width;
  final double scale;
  final boundary = GlobalKey();
  late AppState app;
  late NfcService nfc;
  late QidiListsStore lists;
  late SnapmakerSettingsStore settings;
  final records = MemoryRecords();
  final status = FixtureStatus();
  final manifest = <Map<String, Object>>[];
  String get suffix => '${language.name}-${width.toInt()}-text$scale';
  String get evidence => const String.fromEnvironment('VO_EVIDENCE');

  Future<void> init({
    NFCAvailability availability = NFCAvailability.available,
    bool probeError = false,
  }) async {
    SharedPreferences.setMockInitialValues({'app_language': language.name});
    app = AppState();
    lists = QidiListsStore();
    settings = SnapmakerSettingsStore();
    nfc = NfcService(
      probe: () async {
        if (probeError) throw StateError('fixture probe');
        return availability;
      },
    );
    await Future.wait([
      app.ensureLoaded(),
      lists.ensureLoaded(),
      settings.ensureLoaded(),
      nfc.ensureLoaded(),
    ]);
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> show(Widget page, {bool scaffold = true}) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: app),
          ChangeNotifierProvider.value(value: nfc),
          ChangeNotifierProvider.value(value: lists),
          ChangeNotifierProvider<RecordRepository>.value(value: records),
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider<SnapmakerStatusService>.value(value: status),
        ],
        child: MaterialApp(
          theme: VoDesign.theme,
          debugShowCheckedModeBanner: false,
          builder: (context, child) => RepaintBoundary(
            key: boundary,
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
          ),
          home: scaffold ? Scaffold(body: SafeArea(child: page)) : page,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.takeException(), isNull);
  }

  Future<void> capture(String state) async {
    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.takeException(), isNull, reason: '$state $suffix');
    if (evidence.isEmpty) return;
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final filename = '$state-$suffix.png';
    await tester.runAsync(() async {
      final image = await render.toImage(pixelRatio: 1);
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await Directory(evidence).create(recursive: true);
      await File('$evidence/$filename')
          .writeAsBytes(bytes.buffer.asUint8List());
      image.dispose();
    });
    manifest.add({
      'file': filename,
      'screen_state': state,
      'language': language.name,
      'width': width,
      'height': 844,
      'text_scale': scale,
      'theme': 'dark',
      'kind': 'Flutter widget render, fixture data',
    });
  }

  Future<void> tapText(String ru, String en) async {
    final finder = find.text(language == AppLanguage.ru ? ru : en);
    if (finder.evaluate().isEmpty) {
      final scroll = find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first;
      tester.state<ScrollableState>(scroll).position.jumpTo(0);
      await tester.pump();
      await tester.scrollUntilVisible(finder, 250, scrollable: scroll);
    }
    await tester.ensureVisible(finder.last);
    await tester.pump();
    await tester.ensureVisible(finder.last);
    await tester.pump();
    await tester.tap(finder.last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  Future<void> bottom(String name) async {
    final scroll = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .first;
    final state = tester.state<ScrollableState>(scroll);
    state.position.jumpTo(state.position.maxScrollExtent);
    await capture(name);
  }
}

Future<void> loadDesignFonts() async {
  final mono = FontLoader('monospace')
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono.ttf'));
  await mono.load();
  final font = FontLoader('Montserrat')
    ..addFont(rootBundle.load('assets/fonts/Montserrat.ttf'));
  await font.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

void mockPackageInfo() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/package_info'),
        (call) async => {
          'appName': 'VO Spool',
          'packageName': 'io.github.krolbot.vospool',
          'version': '0.3.4',
          'buildNumber': '10',
          'buildSignature': '',
        },
      );
}
