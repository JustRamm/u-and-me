import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as webrtc;
import 'package:permission_handler/permission_handler.dart';

/// Coordinates Android/iOS call audio routing across Speaker, Earpiece,
/// and Bluetooth/Wired headsets.
class AudioRoutingService {
  AudioRoutingService._();

  static const MethodChannel _channel =
      MethodChannel('com.mindempowered.uandme/audio_routing');

  /// Requests Bluetooth Connect permission on Android 12+ (safe no-op elsewhere).
  static Future<void> requestBluetoothPermissionIfNeeded() async {
    if (!Platform.isAndroid) return;
    try {
      await Permission.bluetoothConnect.request();
    } catch (_) {}
  }

  /// Routes call audio to Speaker when [speakerOn] is true; otherwise routes
  /// to connected Bluetooth/Wired headset first, or Earpiece if none is connected.
  static Future<void> setCallAudioRoute({
    required bool speakerOn,
    bool preferBluetooth = true,
  }) async {
    if (!Platform.isAndroid) {
      try {
        await webrtc.Helper.setSpeakerphoneOn(speakerOn);
      } catch (_) {}
      return;
    }

    try {
      await _channel.invokeMethod('setCallAudioRoute', {
        'speakerOn': speakerOn,
        'preferBluetooth': preferBluetooth,
      });
    } catch (e) {
      debugPrint('[AudioRoutingService] Native route fallback: $e');
    }

    try {
      await webrtc.Helper.setSpeakerphoneOn(speakerOn);
    } catch (_) {}
  }

  /// Restores normal audio mode and releases Bluetooth SCO / communication device.
  static Future<void> clearCallAudioRoute() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('clearCallAudioRoute');
    } catch (_) {}
  }
}
