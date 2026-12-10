import 'dart:async';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

import '../models/ar_object.dart';

/// Streams smooth 3D device orientation (pitch, yaw, roll) using accelerometer
/// and gyroscope sensors. Gracefully falls back to neutral orientation if sensors
/// are unavailable (e.g. desktop browsers or simulators).
class ArSensorService {
  const ArSensorService();

  Stream<ArOrientation> orientationStream() {
    late StreamController<ArOrientation> controller;
    StreamSubscription<AccelerometerEvent>? accelSub;
    StreamSubscription<GyroscopeEvent>? gyroSub;

    var smoothPitch = 0.0;
    var smoothRoll = 0.0;
    var smoothYaw = 0.0;
    var lastGyroTime = DateTime.now();

    void emit() {
      if (!controller.isClosed) {
        controller.add(
          ArOrientation(
            pitch: smoothPitch,
            yaw: smoothYaw,
            roll: smoothRoll,
          ),
        );
      }
    }

    controller = StreamController<ArOrientation>(
      onListen: () {
        try {
          accelSub = accelerometerEventStream(
            samplingPeriod: const Duration(milliseconds: 32),
          ).listen(
            (event) {
              // Convert gravity vector to phone pitch & roll while held upright.
              final targetPitch = math.atan2(
                event.z,
                math.sqrt(event.x * event.x + event.y * event.y),
              );
              final targetRoll = math.atan2(event.x, event.y);

              const alpha = 0.16;
              smoothPitch =
                  smoothPitch + (targetPitch.clamp(-1.0, 1.0) - smoothPitch) * alpha;
              smoothRoll =
                  smoothRoll + (targetRoll.clamp(-1.0, 1.0) - smoothRoll) * alpha;
              emit();
            },
            onError: (_) {
              // Ignore unsupported sensor errors on desktop/web.
            },
          );
        } catch (_) {}

        try {
          gyroSub = gyroscopeEventStream(
            samplingPeriod: const Duration(milliseconds: 32),
          ).listen(
            (event) {
              final now = DateTime.now();
              final dt = now.difference(lastGyroTime).inMicroseconds / 1e6;
              lastGyroTime = now;
              if (dt > 0 && dt < 0.25) {
                // Gently integrate horizontal yaw with mild drift centering.
                smoothYaw = (smoothYaw + event.y * dt * 0.9) * 0.992;
                smoothYaw = smoothYaw.clamp(-1.2, 1.2);
                emit();
              }
            },
            onError: (_) {},
          );
        } catch (_) {}
      },
      onCancel: () async {
        await accelSub?.cancel();
        await gyroSub?.cancel();
      },
    );

    return controller.stream;
  }
}
