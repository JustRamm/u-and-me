import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../theme/app_theme.dart';

class AppUpdateScreen extends StatefulWidget {
  final String? updateUrl;
  final String? latestVersion;

  const AppUpdateScreen({
    super.key,
    this.updateUrl,
    this.latestVersion,
  });

  @override
  State<AppUpdateScreen> createState() => _AppUpdateScreenState();
}

class _AppUpdateScreenState extends State<AppUpdateScreen> {
  static const String _defaultPlayStoreUrl =
      'https://play.google.com/store/apps/details?id=com.mindempowered.uandme';

  bool _isDownloading = false;
  double _progress = 0.0;
  bool _isComplete = false;
  String? _errorMessage;
  String? _downloadedApkPath;

  Future<void> _startUpdateDownload() async {
    final targetUrl = (widget.updateUrl != null && widget.updateUrl!.trim().isNotEmpty)
        ? widget.updateUrl!.trim()
        : _defaultPlayStoreUrl;

    setState(() {
      _errorMessage = null;
    });

    final uri = Uri.tryParse(targetUrl);
    if (uri == null) {
      setState(() => _errorMessage = 'Invalid update URL.');
      return;
    }

    // Direct APK download with real byte progress
    if (targetUrl.toLowerCase().endsWith('.apk')) {
      setState(() {
        _isDownloading = true;
        _progress = 0.0;
        _isComplete = false;
      });

      final client = http.Client();
      try {
        final request = http.Request('GET', uri);
        final response = await client.send(request);
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw HttpException('Server returned HTTP ${response.statusCode}');
        }

        final totalBytes = response.contentLength ?? 0;
        int receivedBytes = 0;

        final tempDir = await getTemporaryDirectory();
        final filePath =
            '${tempDir.path}${Platform.pathSeparator}u_and_me_update.apk';
        final file = File(filePath);
        final sink = file.openWrite();

        await for (final chunk in response.stream) {
          sink.add(chunk);
          receivedBytes += chunk.length;
          if (mounted && totalBytes > 0) {
            setState(() {
              _progress = (receivedBytes / totalBytes).clamp(0.0, 1.0);
            });
          }
        }
        await sink.close();

        if (!mounted) return;
        setState(() {
          _progress = 1.0;
          _isComplete = true;
          _downloadedApkPath = filePath;
        });

        final apkUri = Uri.file(filePath);
        await launchUrl(apkUri, mode: LaunchMode.externalApplication);
      } catch (e) {
        if (mounted) {
          setState(() {
            _isDownloading = false;
            _errorMessage = 'Update download failed: $e';
          });
        }
      } finally {
        client.close();
      }
      return;
    }

    // Store or web release page launch
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        setState(() {
          _errorMessage = 'Could not open the update page on this device.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Could not launch update link: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8FF),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 30),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),

              // Upgrading Rocket Icon
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3EE),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.primaryRust.withValues(alpha: 0.25),
                    width: 2,
                  ),
                ),
                child: const Icon(
                  Icons.rocket_launch_rounded,
                  color: AppTheme.primaryRust,
                  size: 64,
                ),
              ),
              const SizedBox(height: 28),

              // Title
              Text(
                'Critical Update Required',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.titleDark,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),

              // Description
              Text(
                'To maintain database sync stability, real-time message delivery, and branch geo-fencing accuracy, please download the latest version of U & ME.',
                style: GoogleFonts.beVietnamPro(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),

              // Download widget
              if (_isDownloading) ...[
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFFE4E7FE)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _isComplete ? 'Download Complete!' : 'Downloading Update...',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.titleDark,
                            ),
                          ),
                          Text(
                            '${(_progress * 100).toInt()}%',
                            style: GoogleFonts.shareTechMono(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primaryRust,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: _progress,
                          minHeight: 10,
                          backgroundColor: const Color(0xFFF1EEFA),
                          color: AppTheme.primaryRust,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _isComplete
                            ? (_downloadedApkPath != null
                                ? 'Saved to $_downloadedApkPath'
                                : 'Opening installer...')
                            : 'Downloading update package...',
                        style: GoogleFonts.beVietnamPro(
                          fontSize: 11,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.beVietnamPro(
                    fontSize: 12.5,
                    color: const Color(0xFFDC2626),
                  ),
                ),
              ],

              const Spacer(),

              // Primary CTA
              if (!_isDownloading)
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _startUpdateDownload,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryRust,
                      foregroundColor: Colors.white,
                      elevation: 3,
                      shadowColor: AppTheme.primaryRust.withValues(alpha: 0.3),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(26),
                      ),
                    ),
                    icon: const Icon(Icons.download_rounded, size: 20),
                    label: Text(
                      'Download & Install Update',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
