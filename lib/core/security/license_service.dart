import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'edition.dart';
import 'hardware_fingerprint_service.dart';
import 'license_public_key.dart';

enum LicenseStatus {
  valid,
  missingLicenseFile,
  fingerprintMismatch,
  corruptLicenseFile,
  fingerprintUnavailable,
}

class LicenseCheckResult {
  final LicenseStatus status;
  final String currentDeviceFingerprint;

  /// النسخة المرخّصة (1/2/3). لا معنى لها إلا عندما يكون الترخيص صالحًا.
  final LicenseTier tier;

  const LicenseCheckResult({
    required this.status,
    required this.currentDeviceFingerprint,
    this.tier = LicenseTier.basic,
  });

  bool get isValid => status == LicenseStatus.valid;
}

/// ترخيص مقفول على جهاز واحد. الملف موقَّع بمفتاح خاص (Ed25519) لا يوجد في
/// التطبيق، والتطبيق يحمل المفتاح العام فقط: فحتى لو فُكّ التطبيق بالكامل لا
/// يمكن توليد ترخيص صالح لجهاز آخر.
class LicenseService {
  LicenseService._();

  static const String _licenseFileName = 'license.lic';

  /// الرسالة التي يوقّعها المطوّر: يجب أن تطابق tool/license_tool.dart.
  /// الإصدار 1 (تراخيص قديمة بلا رقم نسخة) = نسخة كاملة.
  static String signedMessage(String fingerprint) => 'GL1:$fingerprint';

  /// الإصدار 2: رقم النسخة داخل الرسالة الموقَّعة، فلا يمكن تعديله في الملف.
  static String signedMessageV2(String fingerprint, LicenseTier tier) =>
      'GL2:${tier.level}:$fingerprint';

  static Future<LicenseCheckResult> validate({File? candidate}) async {
    final String fingerprint;
    try {
      fingerprint = await HardwareFingerprintService.computeFingerprint();
    } catch (_) {
      return const LicenseCheckResult(
        status: LicenseStatus.fingerprintUnavailable,
        currentDeviceFingerprint: '—',
      );
    }

    LicenseCheckResult result(LicenseStatus s, [LicenseTier? tier]) =>
        LicenseCheckResult(
          status: s,
          currentDeviceFingerprint: fingerprint,
          tier: tier ?? LicenseTier.basic,
        );

    final file = candidate ?? await _licenseFile();
    if (!await file.exists()) return result(LicenseStatus.missingLicenseFile);

    String storedFingerprint;
    List<int> signatureBytes;
    LicenseTier tier;
    int version;
    try {
      final data = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      storedFingerprint = (data['fingerprint'] as String).trim();
      signatureBytes = base64.decode(data['signature'] as String);
      version = (data['v'] as num?)?.toInt() ?? 1;
      if (version == 1) {
        tier = LicenseTier.full;
      } else if (version == 2) {
        final parsed = LicenseTier.fromLevel((data['tier'] as num).toInt());
        if (parsed == null) return result(LicenseStatus.corruptLicenseFile);
        tier = parsed;
      } else {
        return result(LicenseStatus.corruptLicenseFile);
      }
    } catch (_) {
      return result(LicenseStatus.corruptLicenseFile);
    }

    final bool authentic;
    try {
      final publicKey = SimplePublicKey(
        base64.decode(LicensePublicKey.base64Value),
        type: KeyPairType.ed25519,
      );
      final message = version == 1
          ? signedMessage(storedFingerprint)
          : signedMessageV2(storedFingerprint, tier);
      authentic = await Ed25519().verify(
        utf8.encode(message),
        signature: Signature(signatureBytes, publicKey: publicKey),
      );
    } catch (_) {
      return result(LicenseStatus.corruptLicenseFile);
    }

    if (!authentic) return result(LicenseStatus.corruptLicenseFile);
    if (storedFingerprint != fingerprint) {
      return result(LicenseStatus.fingerprintMismatch);
    }
    return result(LicenseStatus.valid, tier);
  }

  /// استيراد ترخيص جديد (ترقية/تخفيض) والتطبيق يعمل: يتحقق من الملف المختار
  /// أولًا (توقيع + نفس الجهاز)، ولا يستبدل الترخيص الحالي إلا إذا كان صالحًا.
  /// النسخة الجديدة تُطبَّق بعد إغلاق التطبيق وفتحه من جديد.
  static Future<LicenseCheckResult> importNew(String sourcePath) async {
    final check = await validate(candidate: File(sourcePath));
    if (!check.isValid) return check;
    final target = await _licenseFile();
    await Directory(p.dirname(target.path)).create(recursive: true);
    await File(sourcePath).copy(target.path);
    return check;
  }

  /// ينسخ ملف ترخيص اختاره المستخدم إلى مكانه الصحيح ثم يتحقق منه.
  static Future<LicenseCheckResult> installFrom(String sourcePath) async {
    final target = await _licenseFile();
    await Directory(p.dirname(target.path)).create(recursive: true);
    await File(sourcePath).copy(target.path);
    return validate();
  }

  static Future<File> _licenseFile() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, _licenseFileName));
  }

  static Future<String> licenseFilePath() async => (await _licenseFile()).path;
}
