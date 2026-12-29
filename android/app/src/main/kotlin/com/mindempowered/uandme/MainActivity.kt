package com.mindempowered.uandme

import android.content.Context
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val audioChannel = "com.mindempowered.uandme/audio_routing"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, audioChannel)
            .setMethodCallHandler { call, result ->
                val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                when (call.method) {
                    "setCallAudioRoute" -> {
                        val speakerOn = call.argument<Boolean>("speakerOn") ?: false
                        val preferBluetooth = call.argument<Boolean>("preferBluetooth") ?: true
                        try {
                            applyCallAudioRoute(audioManager, speakerOn, preferBluetooth)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("AUDIO_ROUTE_ERROR", e.message, null)
                        }
                    }
                    "clearCallAudioRoute" -> {
                        try {
                            clearCallAudioRoute(audioManager)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("AUDIO_ROUTE_ERROR", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun applyCallAudioRoute(
        audioManager: AudioManager,
        speakerOn: Boolean,
        preferBluetooth: Boolean
    ) {
        audioManager.mode = AudioManager.MODE_IN_COMMUNICATION

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val devices = audioManager.availableCommunicationDevices
            if (speakerOn) {
                val speaker = devices.firstOrNull {
                    it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER
                }
                if (speaker != null) {
                    audioManager.setCommunicationDevice(speaker)
                }
                @Suppress("DEPRECATION")
                audioManager.isSpeakerphoneOn = true
                return
            }

            if (preferBluetooth) {
                val btOrHeadset = devices.firstOrNull {
                    it.type == AudioDeviceInfo.TYPE_BLE_HEADSET ||
                        it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
                        it.type == AudioDeviceInfo.TYPE_HEARING_AID ||
                        it.type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
                        it.type == AudioDeviceInfo.TYPE_USB_HEADSET
                }
                if (btOrHeadset != null) {
                    audioManager.setCommunicationDevice(btOrHeadset)
                    @Suppress("DEPRECATION")
                    audioManager.isSpeakerphoneOn = false
                    return
                }
            }

            val earpiece = devices.firstOrNull {
                it.type == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE
            }
            if (earpiece != null) {
                audioManager.setCommunicationDevice(earpiece)
            }
            @Suppress("DEPRECATION")
            audioManager.isSpeakerphoneOn = false
        } else {
            @Suppress("DEPRECATION")
            if (speakerOn) {
                audioManager.stopBluetoothSco()
                audioManager.isBluetoothScoOn = false
                audioManager.isSpeakerphoneOn = true
            } else if (preferBluetooth && hasBluetoothOrWiredHeadsetLegacy(audioManager)) {
                audioManager.isSpeakerphoneOn = false
                audioManager.startBluetoothSco()
                audioManager.isBluetoothScoOn = true
            } else {
                audioManager.stopBluetoothSco()
                audioManager.isBluetoothScoOn = false
                audioManager.isSpeakerphoneOn = false
            }
        }
    }

    private fun hasBluetoothOrWiredHeadsetLegacy(audioManager: AudioManager): Boolean {
        val outputs = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        return outputs.any {
            it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
                it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                it.type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
                it.type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
                it.type == AudioDeviceInfo.TYPE_USB_HEADSET
        }
    }

    private fun clearCallAudioRoute(audioManager: AudioManager) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            audioManager.clearCommunicationDevice()
        } else {
            @Suppress("DEPRECATION")
            audioManager.stopBluetoothSco()
            @Suppress("DEPRECATION")
            audioManager.isBluetoothScoOn = false
        }
        @Suppress("DEPRECATION")
        audioManager.isSpeakerphoneOn = false
        audioManager.mode = AudioManager.MODE_NORMAL
    }
}
