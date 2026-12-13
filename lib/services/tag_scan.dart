import '../core/nfc/nfc_service.dart';
import '../core/nfc/nfc_tag_transport.dart';
import '../data/openspool/openspool_data.dart';
import '../data/qidi/qidi_data.dart';
import 'openspool_tag_service.dart';
import 'qidi_tag_service.dart';

sealed class TagScan {
  const TagScan(this.uid);
  final String? uid;

  static Future<TagScan> read(
    NfcTagTransport transport,
    NfcOperation operation,
  ) => transport.withTag(operation, (tag) => readDetected(transport, tag));

  static Future<TagScan> readDetected(
    NfcTagTransport transport,
    NfcTagInfo tag,
  ) async {
    final uid = tag.spoolUid;
    try {
      switch (tag.kind) {
        case NfcTagKind.mifareClassic:
          final data = await QidiTagService(transport).readDetected(tag);
          if (data.isValveOil || isQidiLegacyBlock(data.rawBlock!)) {
            return ClassicScan(uid, data);
          }
          return UnreadableTag(uid, 'На метке нет данных Valve Oil или QIDI.');
        case NfcTagKind.ntag:
          return NtagScan(
            uid,
            await OpenSpoolTagService(transport).readDetected(tag),
          );
        case NfcTagKind.unknown:
          return UnreadableTag(uid, 'Этот тип метки не поддерживается.');
      }
    } on OpenSpoolFormatException {
      return UnreadableTag(
        uid,
        'На метке нет данных OpenSpool или Snapmaker U1.',
      );
    } on OpenSpoolTagException catch (error) {
      return UnreadableTag(uid, error.message);
    } catch (_) {
      return UnreadableTag(
        uid,
        'Не удалось прочитать данные. Держите метку у телефона до окончания чтения.',
      );
    }
  }
}

final class ClassicScan extends TagScan {
  const ClassicScan(super.uid, this.data);
  final QidiTagData data;
}

final class NtagScan extends TagScan {
  const NtagScan(super.uid, this.data);
  final OpenSpoolTagData data;
}

final class UnreadableTag extends TagScan {
  const UnreadableTag(super.uid, this.message);
  final String message;
}
