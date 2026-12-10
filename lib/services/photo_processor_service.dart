import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../models/gps_metadata.dart';

class _CompositeRequest {
  const _CompositeRequest({
    required this.sourceBytes,
    required this.overlayPngBytes,
    required this.arObjectLabels,
    required this.latitude,
    required this.longitude,
    required this.altitude,
    required this.accuracy,
    required this.gpsTimestampMs,
    required this.capturedAtMs,
    required this.sensorPitchDeg,
    required this.sensorRollDeg,
    required this.note,
    required this.jpegQuality,
  });

  final Uint8List sourceBytes;
  final Uint8List? overlayPngBytes;
  final List<String> arObjectLabels;
  final double? latitude;
  final double? longitude;
  final double? altitude;
  final double? accuracy;
  final int? gpsTimestampMs;
  final int capturedAtMs;
  final double? sensorPitchDeg;
  final double? sensorRollDeg;
  final String? note;
  final int jpegQuality;
}

class ImageDimensions {
  const ImageDimensions(this.width, this.height);

  final int width;
  final int height;
}

/// Composites rendered AR overlay layers onto captured photos and embeds/reads
/// EXIF 2.3 GPS & AR metadata inside JPEG headers.
class PhotoProcessorService {
  const PhotoProcessorService();

  static const String appSoftwareName = 'FotosAR Flutter';

  /// Returns the upright (EXIF orientation-aware) dimensions of [sourceBytes].
  ImageDimensions inspectUprightDimensions(Uint8List sourceBytes) {
    final decoded = img.decodeImage(sourceBytes);
    if (decoded == null) {
      return const ImageDimensions(1080, 1440);
    }
    final upright = img.bakeOrientation(decoded);
    return ImageDimensions(upright.width, upright.height);
  }

  /// Composites [overlayPngBytes] onto [sourceBytes] in a background isolate
  /// and writes EXIF 2.3 GPS + AR scene metadata into the resulting JPEG.
  Future<Uint8List> compositeAndEmbedMetadata({
    required Uint8List sourceBytes,
    Uint8List? overlayPngBytes,
    List<String> arObjectLabels = const [],
    GpsMetadata? gps,
    double? sensorPitchDeg,
    double? sensorRollDeg,
    String? note,
    DateTime? capturedAt,
    int jpegQuality = 92,
  }) {
    final request = _CompositeRequest(
      sourceBytes: sourceBytes,
      overlayPngBytes: overlayPngBytes,
      arObjectLabels: arObjectLabels,
      latitude: gps?.latitude,
      longitude: gps?.longitude,
      altitude: gps?.altitude,
      accuracy: gps?.accuracy,
      gpsTimestampMs: gps?.timestampUtc?.millisecondsSinceEpoch,
      capturedAtMs: (capturedAt ?? DateTime.now()).millisecondsSinceEpoch,
      sensorPitchDeg: sensorPitchDeg,
      sensorRollDeg: sensorRollDeg,
      note: note?.trim().isEmpty == true ? null : note?.trim(),
      jpegQuality: jpegQuality,
    );
    return compute(_compositeInIsolate, request);
  }

  /// Synchronous variant for unit testing.
  Uint8List compositeAndEmbedMetadataSync({
    required Uint8List sourceBytes,
    Uint8List? overlayPngBytes,
    List<String> arObjectLabels = const [],
    GpsMetadata? gps,
    double? sensorPitchDeg,
    double? sensorRollDeg,
    String? note,
    DateTime? capturedAt,
    int jpegQuality = 92,
  }) {
    final request = _CompositeRequest(
      sourceBytes: sourceBytes,
      overlayPngBytes: overlayPngBytes,
      arObjectLabels: arObjectLabels,
      latitude: gps?.latitude,
      longitude: gps?.longitude,
      altitude: gps?.altitude,
      accuracy: gps?.accuracy,
      gpsTimestampMs: gps?.timestampUtc?.millisecondsSinceEpoch,
      capturedAtMs: (capturedAt ?? DateTime.now()).millisecondsSinceEpoch,
      sensorPitchDeg: sensorPitchDeg,
      sensorRollDeg: sensorRollDeg,
      note: note?.trim().isEmpty == true ? null : note?.trim(),
      jpegQuality: jpegQuality,
    );
    return _compositeInIsolate(request);
  }

  /// Reads EXIF GPS and AR scene metadata directly from JPEG bytes.
  PhotoExifMetadata readMetadataFromBytes(Uint8List jpegBytes) {
    final exif = img.decodeJpgExif(jpegBytes);
    final info = img.JpegDecoder().startDecode(jpegBytes);

    if (exif == null) {
      return PhotoExifMetadata(
        width: info?.width,
        height: info?.height,
      );
    }

    final gpsIfd = exif.gpsIfd;
    final imageIfd = exif.imageIfd;
    final exifIfd = exif.exifIfd;

    final latitude = _parseGpsCoordinate(
      gpsIfd[0x0002],
      gpsIfd[0x0001]?.toString(),
      negativeRef: 'S',
    );
    final longitude = _parseGpsCoordinate(
      gpsIfd[0x0004],
      gpsIfd[0x0003]?.toString(),
      negativeRef: 'W',
    );

    double? altitude;
    final altVal = gpsIfd[0x0006];
    if (altVal != null) {
      final rawAlt = altVal.toDouble();
      final altRef = gpsIfd[0x0005]?.toInt() ?? 0;
      altitude = altRef == 1 ? -rawAlt : rawAlt;
    }

    final gpsTimestampUtc = _parseGpsDateTimeUtc(
      gpsIfd[0x001D]?.toString(),
      gpsIfd[0x0007],
    );

    var arObjects = <String>[];
    String? note;
    double? accuracyMeters;
    double? sensorPitchDeg;
    double? sensorRollDeg;

    final userCommentRaw = exifIfd[0x9286]?.toData();
    if (userCommentRaw != null && userCommentRaw.isNotEmpty) {
      final decodedComment = utf8.decode(userCommentRaw, allowMalformed: true);
      try {
        final parsed = jsonDecode(decodedComment);
        if (parsed is Map<String, dynamic>) {
          final rawList = parsed['arObjects'];
          if (rawList is List) {
            arObjects = rawList.whereType<String>().toList();
          }
          note = parsed['note'] as String?;
          final acc = parsed['accuracyMeters'];
          if (acc is num) accuracyMeters = acc.toDouble();
          final pitch = parsed['sensorPitchDeg'];
          if (pitch is num) sensorPitchDeg = pitch.toDouble();
          final roll = parsed['sensorRollDeg'];
          if (roll is num) sensorRollDeg = roll.toDouble();
        }
      } catch (_) {}
    }

    final gps = (latitude != null && longitude != null)
        ? GpsMetadata(
            latitude: latitude,
            longitude: longitude,
            altitude: altitude,
            accuracy: accuracyMeters,
            timestampUtc: gpsTimestampUtc,
          )
        : null;

    return PhotoExifMetadata(
      gps: gps,
      dateTimeOriginal:
          exifIfd[0x9003]?.toString() ?? imageIfd[0x0132]?.toString(),
      software: imageIfd.software,
      arObjects: arObjects,
      note: note,
      accuracyMeters: accuracyMeters,
      sensorPitchDeg: sensorPitchDeg,
      sensorRollDeg: sensorRollDeg,
      width: info?.width,
      height: info?.height,
    );
  }
}

Uint8List _compositeInIsolate(_CompositeRequest request) {
  final decoded = img.decodeImage(request.sourceBytes);
  if (decoded == null) {
    throw const FormatException('No se pudo decodificar la fotografía.');
  }

  final baseImage = img.bakeOrientation(decoded);

  if (request.overlayPngBytes != null && request.overlayPngBytes!.isNotEmpty) {
    var overlay = img.decodePng(request.overlayPngBytes!);
    if (overlay != null) {
      if (overlay.width != baseImage.width ||
          overlay.height != baseImage.height) {
        overlay = img.copyResize(
          overlay,
          width: baseImage.width,
          height: baseImage.height,
          interpolation: img.Interpolation.linear,
        );
      }
      img.compositeImage(baseImage, overlay, blend: img.BlendMode.alpha);
    }
  }

  final exif = img.ExifData();
  final capturedAt = DateTime.fromMillisecondsSinceEpoch(request.capturedAtMs);
  final formattedLocalDate = _formatExifDateTime(capturedAt);

  exif.imageIfd.software = PhotoProcessorService.appSoftwareName;
  exif.imageIfd[0x0132] = img.IfdValueAscii(formattedLocalDate);
  exif.exifIfd[0x9003] = img.IfdValueAscii(formattedLocalDate);
  exif.exifIfd[0x9004] = img.IfdValueAscii(formattedLocalDate);

  final descParts = <String>[
    if (request.arObjectLabels.isNotEmpty)
      'AR: ${request.arObjectLabels.join(', ')}',
    if (request.note != null) request.note!,
  ];
  if (descParts.isNotEmpty) {
    exif.imageIfd.imageDescription = _toAsciiSafe(descParts.join(' | '));
  }

  final metadataPayload = <String, Object?>{
    'app': PhotoProcessorService.appSoftwareName,
    'arObjects': request.arObjectLabels,
    if (request.note != null) 'note': request.note,
    if (request.accuracy != null)
      'accuracyMeters': double.parse(request.accuracy!.toStringAsFixed(2)),
    if (request.sensorPitchDeg != null)
      'sensorPitchDeg': double.parse(request.sensorPitchDeg!.toStringAsFixed(1)),
    if (request.sensorRollDeg != null)
      'sensorRollDeg': double.parse(request.sensorRollDeg!.toStringAsFixed(1)),
  };
  exif.exifIfd[0x9286] = img.IfdValueUndefined.list(
    utf8.encode(jsonEncode(metadataPayload)),
  );

  if (request.latitude != null && request.longitude != null) {
    final lat = request.latitude!;
    final lng = request.longitude!;
    final gpsIfd = exif.gpsIfd;

    gpsIfd[0x0000] = img.IfdByteValue.list(Uint8List.fromList([2, 3, 0, 0]));
    gpsIfd[0x0001] = img.IfdValueAscii(lat < 0 ? 'S' : 'N');
    gpsIfd[0x0002] = _decimalToDmsRational(lat.abs());
    gpsIfd[0x0003] = img.IfdValueAscii(lng < 0 ? 'W' : 'E');
    gpsIfd[0x0004] = _decimalToDmsRational(lng.abs());

    if (request.altitude != null && request.altitude!.isFinite) {
      final alt = request.altitude!;
      gpsIfd[0x0005] = img.IfdByteValue(alt < 0 ? 1 : 0);
      gpsIfd[0x0006] = img.IfdValueRational((alt.abs() * 100).round(), 100);
    }

    final utc = request.gpsTimestampMs != null
        ? DateTime.fromMillisecondsSinceEpoch(
            request.gpsTimestampMs!,
            isUtc: true,
          )
        : capturedAt.toUtc();

    gpsIfd[0x0007] = img.IfdValueRational.list([
      img.Rational(utc.hour, 1),
      img.Rational(utc.minute, 1),
      img.Rational(utc.second, 1),
    ]);
    gpsIfd[0x0012] = img.IfdValueAscii('WGS-84');
    gpsIfd[0x001D] = img.IfdValueAscii(
      '${utc.year}:${_pad2(utc.month)}:${_pad2(utc.day)}',
    );
  }

  baseImage.exif = exif;
  return Uint8List.fromList(img.encodeJpg(baseImage, quality: request.jpegQuality));
}

img.IfdValueRational _decimalToDmsRational(double absDecimal) {
  final degrees = absDecimal.floor();
  final minutesFull = (absDecimal - degrees) * 60.0;
  final minutes = minutesFull.floor();
  final seconds = (minutesFull - minutes) * 60.0;
  final secondsScaled = (seconds * 10000).round();

  return img.IfdValueRational.list([
    img.Rational(degrees, 1),
    img.Rational(minutes, 1),
    img.Rational(secondsScaled, 10000),
  ]);
}

double? _parseGpsCoordinate(
  img.IfdValue? value,
  String? ref, {
  required String negativeRef,
}) {
  if (value == null) return null;

  double? decimal;
  if (value.length >= 3) {
    final deg = value.toDouble(0);
    final min = value.toDouble(1);
    final sec = value.toDouble(2);
    decimal = deg + (min / 60.0) + (sec / 3600.0);
  } else if (value.length == 1) {
    decimal = value.toDouble(0);
  }

  if (decimal == null || !decimal.isFinite) return null;
  final cleanRef = ref?.trim().toUpperCase();
  if (cleanRef == negativeRef) {
    return -decimal.abs();
  }
  return decimal.abs();
}

DateTime? _parseGpsDateTimeUtc(String? dateStr, img.IfdValue? timeVal) {
  if (dateStr == null || dateStr.trim().isEmpty) return null;
  final cleanDate = dateStr.replaceAll('\x00', '').trim();
  final parts = cleanDate.split(':');
  if (parts.length != 3) return null;

  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;

  var hour = 0;
  var minute = 0;
  var second = 0;
  if (timeVal != null && timeVal.length >= 3) {
    hour = timeVal.toDouble(0).round().clamp(0, 23);
    minute = timeVal.toDouble(1).round().clamp(0, 59);
    second = timeVal.toDouble(2).round().clamp(0, 59);
  }

  return DateTime.utc(year, month, day, hour, minute, second);
}

String _formatExifDateTime(DateTime dt) {
  return '${dt.year}:${_pad2(dt.month)}:${_pad2(dt.day)} '
      '${_pad2(dt.hour)}:${_pad2(dt.minute)}:${_pad2(dt.second)}';
}

String _pad2(int value) => value.toString().padLeft(2, '0');

String _toAsciiSafe(String input) => input.replaceAll(RegExp(r'[^\x20-\x7E]'), '?');
