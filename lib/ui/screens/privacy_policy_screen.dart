import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../game/game_constants.dart';
import '../widgets/game_ui.dart';

/// Displays the Privacy Policy in a native WebView on iOS/mobile platforms.
/// Prioritizes the remote HTTPS URL and automatically falls back to the bundled
/// local HTML file (`assets/html/privacy-policy.html`) when the remote URL is
/// empty, offline, returns an HTTP error, or times out.
class PrivacyPolicyScreen extends StatefulWidget {
  final String remoteUrl;
  final String localAssetPath;
  final Duration remoteTimeout;

  const PrivacyPolicyScreen({
    super.key,
    this.remoteUrl = GameConstants.remotePrivacyUrl,
    this.localAssetPath = GameConstants.localPrivacyAsset,
    this.remoteTimeout = const Duration(seconds: 8),
  });

  @override
  State<PrivacyPolicyScreen> createState() => _PrivacyPolicyScreenState();
}

class _PrivacyPolicyScreenState extends State<PrivacyPolicyScreen> {
  WebViewController? _webController;
  Timer? _timeoutTimer;
  bool _loading = !kIsWeb;
  bool _remoteLoaded = false;
  bool _usingLocalFallback = kIsWeb;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _webController = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0xFF12071D))
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (url) {
              _timeoutTimer?.cancel();
              if (!_usingLocalFallback && url.startsWith('http')) {
                _remoteLoaded = true;
              }
              if (mounted) setState(() => _loading = false);
            },
            onWebResourceError: (error) {
              if (!_remoteLoaded && (error.isForMainFrame ?? true)) {
                _loadLocalFallback();
              }
            },
            onHttpError: (error) {
              if (!_remoteLoaded &&
                  (error.response?.statusCode ?? 200) >= 400) {
                _loadLocalFallback();
              }
            },
          ),
        );
      _loadRemoteFirst();
    }
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadRemoteFirst() async {
    _timeoutTimer?.cancel();
    final url = widget.remoteUrl.trim();
    final uri = Uri.tryParse(url);
    final hasValidRemote = url.isNotEmpty &&
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;

    if (!hasValidRemote) {
      await _loadLocalFallback();
      return;
    }

    if (mounted) {
      setState(() {
        _loading = true;
        _remoteLoaded = false;
        _usingLocalFallback = false;
      });
    }

    _timeoutTimer = Timer(widget.remoteTimeout, () {
      if (!_remoteLoaded && !_usingLocalFallback && mounted) {
        _loadLocalFallback();
      }
    });

    try {
      await _webController?.loadRequest(uri);
    } catch (_) {
      await _loadLocalFallback();
    }
  }

  Future<void> _loadLocalFallback() async {
    if (_usingLocalFallback) return;
    _timeoutTimer?.cancel();
    _usingLocalFallback = true;
    try {
      await _webController?.loadFlutterAsset(widget.localAssetPath);
    } catch (_) {
      try {
        final html = await rootBundle.loadString(widget.localAssetPath);
        await _webController?.loadHtmlString(html);
      } catch (_) {}
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF12071D),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2A103B),
        foregroundColor: GamePalette.textGold,
        elevation: 0,
        title: const Text(
          'Privacy Policy',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontWeight: FontWeight.w900,
            color: GamePalette.textGold,
          ),
        ),
        actions: [
          if (_usingLocalFallback)
            const Padding(
              padding: EdgeInsets.only(right: 6),
              child: Center(
                child: Text(
                  'Local HTML',
                  style: TextStyle(
                    color: GamePalette.textSubtle,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          if (!kIsWeb)
            IconButton(
              tooltip: 'Reload',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadRemoteFirst,
            ),
        ],
      ),
      body: kIsWeb
          ? _buildWebPrivacyFallback()
          : Stack(
              children: [
                if (_webController != null)
                  WebViewWidget(controller: _webController!),
                if (_loading)
                  const Center(
                    child: CircularProgressIndicator(
                      color: GamePalette.borderGold,
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildWebPrivacyFallback() {
    Widget block(String num, String heading, String body) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF371645), Color(0xFF1B0A29)],
            ),
            border: Border.all(color: GamePalette.borderCopper, width: 2),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF9E2736), Color(0xFF5C1326)],
                    ),
                    border: Border(
                      bottom: BorderSide(color: GamePalette.borderCopper, width: 1.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0x88140618),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: GamePalette.borderGold, width: 1.5),
                        ),
                        child: Text(
                          num,
                          style: const TextStyle(
                            color: GamePalette.textGold,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          heading,
                          style: const TextStyle(
                            fontFamily: 'Georgia',
                            color: Color(0xFFFFE89E),
                            fontSize: 16.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    body,
                    style: const TextStyle(
                      color: GamePalette.textCream,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            children: [
              block(
                '1',
                'Overview',
                'Devil Fire War is a single-player iOS defense game that requires no account registration, displays no third-party in-game ads, and saves your progress locally on your device.',
              ),
              block(
                '2',
                'Data Collection, Attribution SDK & IDFA',
                'The iOS app integrates the Meta (Facebook) SDK (FacebookCore) for optional install attribution and campaign measurement with automatic logging and IDFA collection disabled by default. IDFA is only accessed if attribution is active and you grant permission via Apple App Tracking Transparency (ATT). You can change this anytime in iOS Settings > Privacy & Security > Tracking.',
              ),
              block(
                '3',
                'Local Device Storage',
                'All game progress, weapons, wall level, coin balance, coin records, and preferences are stored locally on your device. Deleting the app removes all local data.',
              ),
              block(
                '4',
                'Hosted URL & Contact',
                'Remote Policy: ${widget.remoteUrl}\nSupport Email: ${GameConstants.supportEmail}',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
