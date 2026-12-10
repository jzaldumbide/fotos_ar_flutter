import 'dart:math' as math;
import 'dart:ui';

/// Lightweight 3D vector for real-time AR perspective projection.
class Vec3 {
  const Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  Vec3 operator +(Vec3 other) => Vec3(x + other.x, y + other.y, z + other.z);
  Vec3 operator -(Vec3 other) => Vec3(x - other.x, y - other.y, z - other.z);
  Vec3 operator *(double scalar) => Vec3(x * scalar, y * scalar, z * scalar);

  double get length => math.sqrt(x * x + y * y + z * z);

  Vec3 normalized() {
    final len = length;
    if (len < 1e-6) return const Vec3(0, 0, 1);
    return Vec3(x / len, y / len, z / len);
  }

  double dot(Vec3 other) => x * other.x + y * other.y + z * other.z;

  Vec3 cross(Vec3 other) => Vec3(
    y * other.z - z * other.y,
    z * other.x - x * other.z,
    x * other.y - y * other.x,
  );
}

/// 3D Euler rotation & perspective projection utilities for AR meshes.
abstract final class Ar3dMath {
  static Vec3 rotateEuler(
    Vec3 v, {
    required double pitch,
    required double yaw,
    required double roll,
  }) {
    // Rotate around X (pitch)
    final cosX = math.cos(pitch);
    final sinX = math.sin(pitch);
    final y1 = v.y * cosX - v.z * sinX;
    final z1 = v.y * sinX + v.z * cosX;
    final x1 = v.x;

    // Rotate around Y (yaw)
    final cosY = math.cos(yaw);
    final sinY = math.sin(yaw);
    final x2 = x1 * cosY + z1 * sinY;
    final z2 = -x1 * sinY + z1 * cosY;
    final y2 = y1;

    // Rotate around Z (roll)
    final cosZ = math.cos(roll);
    final sinZ = math.sin(roll);
    final x3 = x2 * cosZ - y2 * sinZ;
    final y3 = x2 * sinZ + y2 * cosZ;

    return Vec3(x3, y3, z2);
  }

  /// Projects a 3D point onto 2D canvas coordinates centered at [origin].
  static Offset projectPerspective(
    Vec3 point, {
    required Offset origin,
    required double scale,
    double cameraDistance = 4.2,
  }) {
    final denom = (cameraDistance - point.z).clamp(0.8, 20.0);
    final factor = (cameraDistance / denom) * scale;
    return Offset(
      origin.dx + point.x * factor,
      origin.dy + point.y * factor,
    );
  }
}
