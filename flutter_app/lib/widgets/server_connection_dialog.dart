import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/config/server_config.dart';
import '../providers/transit_provider.dart';

/// Shows the pre-authentication Route Riot Server Connection Dialog
Future<void> showServerConnectionDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (context) => const ServerConnectionDialog(),
  );
}

/// Polished Server Connection Dialog supporting English and Kannada
class ServerConnectionDialog extends ConsumerStatefulWidget {
  const ServerConnectionDialog({super.key});

  @override
  ConsumerState<ServerConnectionDialog> createState() => _ServerConnectionDialogState();
}

class _ServerConnectionDialogState extends ConsumerState<ServerConnectionDialog> {
  late final TextEditingController _urlController;
  bool _showTroubleshooting = false;

  @override
  void initState() {
    super.initState();
    final currentUrl = ref.read(serverConfigProvider).baseUrl;
    _urlController = TextEditingController(text: currentUrl);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _handleTest() async {
    final text = _urlController.text.trim();
    if (text.isEmpty) return;
    await ref.read(serverConfigProvider.notifier).probeHealth(text);
  }

  Future<void> _handleSave() async {
    final rawUrl = _urlController.text.trim();
    if (rawUrl.isEmpty) return;

    final configNotifier = ref.read(serverConfigProvider.notifier);
    final isKn = ref.read(kannadaModeProvider);

    final success = await configNotifier.setBaseUrl(rawUrl);
    if (!success) {
      final err = ref.read(serverConfigProvider).validationError ?? 'Invalid URL';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xffef4444),
            content: Text(err),
          ),
        );
      }
      return;
    }

    // Also sync legacy baseUrlConfigProvider
    await ref.read(baseUrlConfigProvider.notifier).setUrl(rawUrl);

    // Refresh health and fleet providers
    ref.invalidate(backendHealthProvider);
    ref.invalidate(fleetStatusProvider);

    if (mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xff0F766E),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isKn
                      ? 'ಸರ್ವರ್ ಕಾನ್ಫಿಗರೇಶನ್ ಯಶಸ್ವಿಯಾಗಿ ನವೀಕರಿಸಲಾಗಿದೆ: $rawUrl'
                      : 'Backend server updated: $rawUrl',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final configState = ref.watch(serverConfigProvider);
    final isKn = ref.watch(kannadaModeProvider);

    final isConnected = configState.isHealthy == true;
    final isTesting = configState.isCheckingHealth;
    final hasFailed = configState.isHealthy == false;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                color: Color(0xff132C3B),
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xff0F766E),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.dns_rounded, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isKn ? 'ಸರ್ವರ್ ಸಂಪರ್ಕ ಸಂಯೋಜನೆ' : 'Server Connection Settings',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          isKn ? 'ರೂಟ್ ರಯಟ್ ಲೈವ್ ಬ್ಯಾಕೆಂಡ್ ಗೇಟ್‌ವೇ' : 'Active Route Riot FastAPI Gateway',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xff94a3b8),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                    onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
                  ),
                ],
              ),
            ),

            // Content
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Connection Status Pill & Environment Tag
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isConnected
                            ? const Color(0xffecfdf5)
                            : (hasFailed ? const Color(0xfffef2f2) : const Color(0xfff8fafc)),
                        border: Border.all(
                          color: isConnected
                              ? const Color(0xffa7f3d0)
                              : (hasFailed ? const Color(0xfffecaca) : const Color(0xffe2e8f0)),
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isTesting
                                  ? const Color(0xfff59e0b)
                                  : (isConnected ? const Color(0xff10b981) : const Color(0xffef4444)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isTesting
                                      ? (isKn ? 'ಸಂಪರ್ಕ ಪರೀಕ್ಷಿಸಲಾಗುತ್ತಿದೆ...' : 'Testing connection...')
                                      : (isConnected
                                          ? (isKn ? 'ಸಂಪರ್ಕ ಸಕ್ರಿಯವಾಗಿದೆ (ಆನ್‌ಲೈನ್)' : 'Server Online & Operational')
                                          : (isKn ? 'ಸಂಪರ್ಕ ಕಡಿತಗೊಂಡಿದೆ' : 'Server Disconnected / Unreachable')),
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: isConnected ? const Color(0xff065f46) : (hasFailed ? const Color(0xff991b1b) : const Color(0xff334155)),
                                  ),
                                ),
                                if (configState.healthMessage != null) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    configState.healthMessage!,
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: isConnected ? const Color(0xff047857) : const Color(0xffb91c1c),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Protocol classification badge
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: configState.isLocalDevelopment ? const Color(0xffeff6ff) : const Color(0xfff0fdf4),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: configState.isLocalDevelopment ? const Color(0xffbfdbfe) : const Color(0xffbbf7d0),
                            ),
                          ),
                          child: Text(
                            configState.isLocalDevelopment
                                ? 'Local Development (HTTP)'
                                : 'Secure Production (HTTPS)',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: configState.isLocalDevelopment ? const Color(0xff1e40af) : const Color(0xff15803d),
                            ),
                          ),
                        ),
                        if (configState.latencyMs != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xfff1f5f9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Latency: ${configState.latencyMs}ms',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xff475569),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: 14),

                    // Backend URL Input
                    Text(
                      isKn ? 'ಬ್ಯಾಕೆಂಡ್ ಸರ್ವರ್ URL (IP ಮತ್ತು ಪೋರ್ಟ್)' : 'Backend Server URL (IP & Port)',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xff334155),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _urlController,
                      style: GoogleFonts.spaceGrotesk(fontSize: 13.5, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xfff8fafc),
                        hintText: 'http://10.99.158.191:8000',
                        prefixIcon: const Icon(Icons.link, size: 18, color: Color(0xff64748b)),
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.content_paste, size: 16, color: Color(0xff64748b)),
                              tooltip: 'Paste from clipboard',
                              onPressed: () async {
                                final data = await Clipboard.getData('text/plain');
                                if (data?.text != null && data!.text!.isNotEmpty) {
                                  _urlController.text = data.text!.trim();
                                }
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.clear, size: 16, color: Color(0xff64748b)),
                              onPressed: () => _urlController.clear(),
                            ),
                          ],
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xffcbd5e1)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xffcbd5e1)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xff0F766E), width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Quick Presets
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _buildPresetChip('10.99.158.191 (Current Wi-Fi)', 'http://10.99.158.191:8000'),
                        _buildPresetChip('10.0.2.2 (Emulator)', 'http://10.0.2.2:8000'),
                        _buildPresetChip('127.0.0.1 (Localhost)', 'http://127.0.0.1:8000'),
                      ],
                    ),

                    const SizedBox(height: 14),

                    // Action Buttons Row: Test Connection & Save and Connect
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xff132C3B),
                              side: const BorderSide(color: Color(0xff132C3B)),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: isTesting
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xff132C3B)),
                                  )
                                : const Icon(Icons.network_check_rounded, size: 17),
                            label: Text(
                              isKn ? 'ಪರೀಕ್ಷಿಸಿ' : 'Test Connection',
                              style: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w700, fontSize: 12.5),
                            ),
                            onPressed: isTesting ? null : _handleTest,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xff0F766E),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.save_rounded, size: 17),
                            label: Text(
                              isKn ? 'ಉಳಿಸಿ & ಸಂಪರ್ಕಿಸಿ' : 'Save & Connect',
                              style: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w700, fontSize: 12.5),
                            ),
                            onPressed: _handleSave,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    // Expandable Troubleshooting Section
                    InkWell(
                      onTap: () => setState(() => _showTroubleshooting = !_showTroubleshooting),
                      child: Row(
                        children: [
                          Icon(
                            _showTroubleshooting ? Icons.expand_less : Icons.expand_more,
                            size: 18,
                            color: const Color(0xff64748b),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isKn ? 'ಸಂಪರ್ಕ ಪರಿಹಾರ ಮಾರ್ಗದರ್ಶಿ' : 'Connection Troubleshooting Tips',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xff64748b),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (_showTroubleshooting) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xfff8fafc),
                          border: Border.all(color: const Color(0xffe2e8f0)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isKn
                              ? '1. ಮೊಬೈಲ್ ಮತ್ತು ಲ್ಯಾಪ್‌ಟಾಪ್ ಒಂದೇ ವೈ-ಫೈ ನೆಟ್‌ವರ್ಕ್‌ನಲ್ಲಿರಬೇಕು.\n2. ವಿಂಡೋಸ್ ಫೈರ್‌ವಾಲ್ ಪೋರ್ಟ್ 8000 ಅನ್ನು ಅನುಮತಿಸಬೇಕು.\n3. uvicorn --host 0.0.0.0 --port 8000 ನೊಂದಿಗೆ ಬ್ಯಾಕೆಂಡ್ ಪ್ರಾರಂಭಿಸಿ.\n4. ಸರ್ವರ್ IP ಬದಲಾದಾಗ ಈ ಸ್ಕ್ರೀನ್‌ನಲ್ಲಿ ಹೊಸ IP ನಮೂದಿಸಿ ಉಳಿಸಿ.'
                              : '1. Phone & PC must be connected to the exact same Wi-Fi router / hotspot.\n2. Windows Firewall must allow incoming connections on port 8000.\n3. Start FastAPI with: python -m uvicorn backend.app.main:app --host 0.0.0.0 --port 8000\n4. If PC Wi-Fi reconnects and obtains a new IP, enter the updated IP above.',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xff475569),
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPresetChip(String label, String url) {
    return ActionChip(
      label: Text(label, style: GoogleFonts.spaceGrotesk(fontSize: 11, fontWeight: FontWeight.w600)),
      backgroundColor: const Color(0xfff1f5f9),
      side: const BorderSide(color: Color(0xffcbd5e1), width: 0.8),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      onPressed: () {
        _urlController.text = url;
        _handleTest();
      },
    );
  }
}
