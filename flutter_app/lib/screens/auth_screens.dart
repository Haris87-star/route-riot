import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/auth/auth_provider.dart';
import '../core/config/server_config.dart';
import '../providers/transit_provider.dart';
import '../widgets/server_connection_dialog.dart';

// ============================================================================
// AUTHENTICATION SCAFFOLD WRAPPER
// ============================================================================
class AuthScaffold extends ConsumerWidget {
  final Widget child;
  final String title;
  final bool showLanguageToggle;

  const AuthScaffold({
    super.key,
    required this.child,
    required this.title,
    this.showLanguageToggle = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isKn = ref.watch(kannadaModeProvider);

    return Scaffold(
      backgroundColor: const Color(0xfff8fafc),
      appBar: AppBar(
        backgroundColor: const Color(0xff132C3B),
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xff0F766E),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.directions_bus, size: 20, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isKn ? 'ರೂಟ್ ರಯಟ್' : 'ROUTE RIOT',
                  style: GoogleFonts.spaceGrotesk(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    letterSpacing: 1.1,
                    color: Colors.white,
                  ),
                ),
                Text(
                  isKn ? 'ಕೇಂದ್ರೀಕೃತ ದೃಢೀಕರಣ' : 'Centralized Transit Identity',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    color: const Color(0xff94a3b8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isKn ? 'ಸರ್ವರ್ ಸಂಪರ್ಕ ಸಂಯೋಜನೆ' : 'Server Connection Settings',
            icon: const Icon(Icons.dns_rounded, color: Colors.white, size: 20),
            onPressed: () => showServerConnectionDialog(context),
          ),
          if (showLanguageToggle)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                ),
                icon: const Icon(Icons.language, size: 16),
                label: Text(
                  isKn ? 'EN' : 'ಕನ್ನಡ',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
                onPressed: () {
                  ref.read(kannadaModeProvider.notifier).toggle();
                },
              ),
            ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: child,
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 1. LOGIN SCREEN
// ============================================================================
class LoginScreen extends ConsumerStatefulWidget {
  final VoidCallback? onRegisterSelected;
  final VoidCallback? onForgotPasswordSelected;
  final VoidCallback? onLoginSuccess;
  final bool isAdminMode;

  const LoginScreen({
    super.key,
    this.onRegisterSelected,
    this.onForgotPasswordSelected,
    this.onLoginSuccess,
    this.isAdminMode = false,
  });

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _adminKeyController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureAdminKey = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _adminKeyController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final isKn = ref.read(kannadaModeProvider);

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isKn ? 'ದಯವಿಟ್ಟು ಇಮೇಲ್ ಮತ್ತು ಪಾಸ್‌ವರ್ಡ್ ನಮೂದಿಸಿ' : 'Please enter email and password.'),
          backgroundColor: const Color(0xffef4444),
        ),
      );
      return;
    }

    bool success = false;
    if (widget.isAdminMode) {
      final key = _adminKeyController.text.trim();
      if (key.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isKn ? 'ದಯವಿಟ್ಟು ರಹಸ್ಯ ನಿರ್ವಾಹಕ ಕೀಲಿಯನ್ನು ನಮೂದಿಸಿ' : 'Please enter the Secret Administrator Access Key.'),
            backgroundColor: const Color(0xffef4444),
          ),
        );
        return;
      }
      success = await ref.read(authProvider.notifier).adminLogin(
            email: email,
            password: password,
            adminAccessKey: key,
          );
    } else {
      success = await ref.read(authProvider.notifier).login(
            email: email,
            password: password,
            appType: 'commuter',
          );
    }

    if (success && mounted) {
      widget.onLoginSuccess?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final isKn = ref.watch(kannadaModeProvider);
    final isLoading = authState.status == AuthStatus.loading;

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Mode Header Badge
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: widget.isAdminMode ? const Color(0xff0F766E).withValues(alpha: 0.15) : const Color(0xff132C3B).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    widget.isAdminMode ? (isKn ? 'ನಿರ್ವಾಹಕ ಪ್ರವೇಶ (3-ಅಂಶ)' : 'ADMIN ACCESS (3-FACTOR)') : (isKn ? 'ಪ್ರಯಾಣಿಕರ ಲಾಗಿನ್' : 'COMMUTER ACCESS'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: widget.isAdminMode ? const Color(0xff0F766E) : const Color(0xff132C3B),
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              widget.isAdminMode
                  ? (isKn ? 'ನಿರ್ವಾಹಕರ ಪೋರ್ಟಲ್‌ಗೆ ಪ್ರವೇಶಿಸಿ' : 'Operator Portal Sign In')
                  : (isKn ? 'ನಿಮ್ಮ ಖಾತೆಗೆ ಸೈನ್ ಇನ್ ಮಾಡಿ' : 'Sign In to Route Riot'),
              style: GoogleFonts.spaceGrotesk(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: const Color(0xff0f172a),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.isAdminMode
                  ? (isKn ? 'ಪೂರ್ಣ ಅಧಿಕಾರ ಪರಿಶೀಲನೆಗೆ ರಹಸ್ಯ ಕೀಲಿ ಅಗತ್ಯವಿದೆ' : 'Requires registered admin email, password and authorized access key.')
                  : (isKn ? 'ಲೈವ್ ದಟ್ಟಣೆ ಮತ್ತು ಮರುನಿರ್ದೇಶನಕ್ಕಾಗಿ ಅಧಿಕೃತ ಖಾತೆ' : 'Access live occupancy, route forecasting, and intelligent redirection.'),
              style: GoogleFonts.inter(fontSize: 13, color: const Color(0xff64748b)),
            ),
            const SizedBox(height: 24),

            // Error Message Banner
            if (authState.errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xfffef2f2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xfff87171)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Color(0xffdc2626), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        authState.errorMessage!,
                        style: const TextStyle(color: Color(0xffb91c1c), fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Email Input
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: isKn ? 'ಇಮೇಲ್ ವಿಳಾಸ' : 'Email Address',
                hintText: 'name@example.com',
                prefixIcon: const Icon(Icons.email_outlined, size: 20),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 16),

            // Password Input
            TextField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: isKn ? 'ಪಾಸ್‌ವರ್ಡ್' : 'Password',
                prefixIcon: const Icon(Icons.lock_outline, size: 20),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                suffixIcon: IconButton(
                  icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, size: 20),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Admin Key Input (if Admin mode)
            if (widget.isAdminMode) ...[
              TextField(
                controller: _adminKeyController,
                obscureText: _obscureAdminKey,
                decoration: InputDecoration(
                  labelText: isKn ? 'ರಹಸ್ಯ ನಿರ್ವಾಹಕ ಕೀಲಿ (Admin Key)' : 'Secret Admin Access Key',
                  hintText: 'RR-ADMIN-KEY-XXXXX',
                  prefixIcon: const Icon(Icons.vpn_key_outlined, size: 20, color: Color(0xff0F766E)),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  suffixIcon: IconButton(
                    icon: Icon(_obscureAdminKey ? Icons.visibility_off : Icons.visibility, size: 20),
                    onPressed: () => setState(() => _obscureAdminKey = !_obscureAdminKey),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Forgot Password (commuter mode)
            if (!widget.isAdminMode)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: widget.onForgotPasswordSelected,
                  child: Text(
                    isKn ? 'ಪಾಸ್‌ವರ್ಡ್ ಮರೆತಿರುವಿರಾ?' : 'Forgot password?',
                    style: const TextStyle(color: Color(0xff0F766E), fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ),

            const SizedBox(height: 8),

            // Submit Button
            ElevatedButton(
              onPressed: isLoading ? null : _handleLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff132C3B),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                    )
                  : Text(
                      widget.isAdminMode ? (isKn ? 'ನಿರ್ವಾಹಕ ಪ್ರವೇಶ ಪರಿಶೀಲಿಸಿ' : 'Verify & Enter Admin Console') : (isKn ? 'ಸೈನ್ ಇನ್ ಮಾಡಿ' : 'Sign In'),
                      style: GoogleFonts.spaceGrotesk(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
            ),

            // Register Link
            if (!widget.isAdminMode && widget.onRegisterSelected != null) ...[
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                runSpacing: 4,
                children: [
                  Text(
                    isKn ? 'ಖಾತೆ ಇಲ್ಲವೇ? ' : "Don't have an account? ",
                    style: const TextStyle(color: Color(0xff64748b), fontSize: 13),
                  ),
                  GestureDetector(
                    onTap: widget.onRegisterSelected,
                    child: Text(
                      isKn ? 'ಖಾತೆ ರಚಿಸಿ' : 'Register Now',
                      style: const TextStyle(
                        color: Color(0xff0F766E),
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 20),
            const Divider(color: Color(0xfff1f5f9), height: 1),
            const SizedBox(height: 12),
            const ServerStatusFooterLink(),
          ],
        ),
      ),
    ),
  );
  }
}

// ============================================================================
// 2. REGISTRATION SCREEN
// ============================================================================
class RegisterScreen extends ConsumerStatefulWidget {
  final VoidCallback? onLoginSelected;
  final VoidCallback? onRegistrationSuccess;

  const RegisterScreen({
    super.key,
    this.onLoginSelected,
    this.onRegistrationSuccess,
  });

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final pwd = _passwordController.text;
    final confirm = _confirmController.text;
    final isKn = ref.read(kannadaModeProvider);

    if (name.isEmpty || email.isEmpty || pwd.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isKn ? 'ದಯವಿಟ್ಟು ಎಲ್ಲಾ ಕ್ಷೇತ್ರಗಳನ್ನು ಭರ್ತಿ ಮಾಡಿ' : 'Please fill all fields.'),
          backgroundColor: const Color(0xffef4444),
        ),
      );
      return;
    }

    if (pwd != confirm) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isKn ? 'ಪಾಸ್‌ವರ್ಡ್‌ಗಳು ಹೊಂದಿಕೆಯಾಗುತ್ತಿಲ್ಲ' : 'Passwords do not match.'),
          backgroundColor: const Color(0xffef4444),
        ),
      );
      return;
    }

    final success = await ref.read(authProvider.notifier).register(
          fullName: name,
          email: email,
          password: pwd,
        );

    if (success && mounted) {
      widget.onRegistrationSuccess?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final isKn = ref.watch(kannadaModeProvider);
    final isLoading = authState.status == AuthStatus.loading;

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isKn ? 'ಹೊಸ ಖಾತೆ ರಚಿಸಿ' : 'Create Commuter Account',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xff0f172a),
                ),
              ),
            const SizedBox(height: 6),
            Text(
              isKn
                  ? 'ನಿಜವಾದ ಇಮೇಲ್ ವಿಳಾಸವನ್ನು ನಮೂದಿಸಿ. ದೃಢೀಕರಣ ಕೋಡ್ ಕಳುಹಿಸಲಾಗುತ್ತದೆ.'
                  : 'Enter your genuine email. A verification code will be dispatched.',
              style: GoogleFonts.inter(fontSize: 13, color: const Color(0xff64748b)),
            ),
            const SizedBox(height: 24),

            if (authState.errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xfffef2f2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xfff87171)),
                ),
                child: Text(
                  authState.errorMessage!,
                  style: const TextStyle(color: Color(0xffb91c1c), fontSize: 13),
                ),
              ),
              const SizedBox(height: 16),
            ],

            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: isKn ? 'ಪೂರ್ಣ ಹೆಸರು' : 'Full Name',
                prefixIcon: const Icon(Icons.person_outline, size: 20),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: isKn ? 'ಇಮೇಲ್ ವಿಳಾಸ' : 'Email Address',
                prefixIcon: const Icon(Icons.email_outlined, size: 20),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: isKn ? 'ಪಾಸ್‌ವರ್ಡ್ (ಕನಿಷ್ಠ 8 ಅಕ್ಷರ)' : 'Password (min. 8 chars, mixed case, numbers)',
                prefixIcon: const Icon(Icons.lock_outline, size: 20),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                suffixIcon: IconButton(
                  icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, size: 20),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _confirmController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: isKn ? 'ಪಾಸ್‌ವರ್ಡ್ ದೃಢೀಕರಿಸಿ' : 'Confirm Password',
                prefixIcon: const Icon(Icons.lock_clock_outlined, size: 20),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: isLoading ? null : _handleRegister,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff0F766E),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                    )
                  : Text(
                      isKn ? 'ಖಾತೆ ತೆರೆಯಿರಿ' : 'Register Account',
                      style: GoogleFonts.spaceGrotesk(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
            ),
            const SizedBox(height: 20),

            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              runSpacing: 4,
              children: [
                Text(
                  isKn ? 'ಈಗಾಗಲೇ ಖಾತೆ ಹೊಂದಿರುವಿರಾ? ' : 'Already have an account? ',
                  style: const TextStyle(color: Color(0xff64748b), fontSize: 13),
                ),
                GestureDetector(
                  onTap: widget.onLoginSelected,
                  child: Text(
                    isKn ? 'ಸೈನ್ ಇನ್ ಮಾಡಿ' : 'Sign In',
                    style: const TextStyle(
                      color: Color(0xff132C3B),
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),
            const Divider(color: Color(0xfff1f5f9), height: 1),
            const SizedBox(height: 12),
            const ServerStatusFooterLink(),
          ],
        ),
      ),
    ),
  );
  }
}

// ============================================================================
// 3. EMAIL VERIFICATION SCREEN
// ============================================================================
class VerifyEmailScreen extends ConsumerStatefulWidget {
  final String? initialEmail;
  final VoidCallback? onVerified;
  final VoidCallback? onBackToLogin;

  const VerifyEmailScreen({
    super.key,
    this.initialEmail,
    this.onVerified,
    this.onBackToLogin,
  });

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  bool _resending = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialEmail ?? ref.read(authProvider).pendingVerificationEmail ?? '';
    _emailController.text = initial;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _handleVerify() async {
    final email = _emailController.text.trim();
    final otp = _otpController.text.trim();
    final isKn = ref.read(kannadaModeProvider);

    if (otp.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isKn ? 'ದಯವಿಟ್ಟು 6-ಅಂಕಿಯ ಕೋಡ್ ನಮೂದಿಸಿ' : 'Please enter the 6-digit OTP code.'),
          backgroundColor: const Color(0xffef4444),
        ),
      );
      return;
    }

    final success = await ref.read(authProvider.notifier).verifyEmail(
          email: email,
          otpCode: otp,
        );

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isKn ? 'ಇಮೇಲ್ ಯಶಸ್ವಿಯಾಗಿ ದೃಢೀಕರಿಸಲಾಗಿದೆ! ದಯವಿಟ್ಟು ಲಾಗಿನ್ ಮಾಡಿ.' : 'Email verified successfully! Please sign in.'),
          backgroundColor: const Color(0xff0F766E),
        ),
      );
      widget.onVerified?.call();
    }
  }

  Future<void> _handleResend() async {
    setState(() => _resending = true);
    final email = _emailController.text.trim();
    final isKn = ref.read(kannadaModeProvider);
    final ok = await ref.read(authProvider.notifier).resendVerification(email);
    if (mounted) {
      setState(() => _resending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok
              ? (isKn ? 'ಹೊಸ ಕೋಡ್ ರವಾನಿಸಲಾಗಿದೆ.' : 'New verification code dispatched.')
              : (isKn ? 'ಕೋಡ್ ರವಾನೆ ವಿಫಲವಾಗಿದೆ.' : 'Could not resend code.')),
          backgroundColor: ok ? const Color(0xff0F766E) : const Color(0xffef4444),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final isKn = ref.watch(kannadaModeProvider);
    final isLoading = authState.status == AuthStatus.loading;

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xff0F766E).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.mark_email_read_outlined, size: 36, color: Color(0xff0F766E)),
            ),
            const SizedBox(height: 16),
            Text(
              isKn ? 'ಇಮೇಲ್ ಪರಿಶೀಲನೆ' : 'Verify Email Ownership',
              textAlign: TextAlign.center,
              style: GoogleFonts.spaceGrotesk(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              isKn
                  ? 'ನಿಮ್ಮ ಇಮೇಲ್ ವಿಳಾಸಕ್ಕೆ ಕಳುಹಿಸಲಾದ 6-ಅಂಕಿಯ ಕೋಡ್ ಅನ್ನು ನಮೂದಿಸಿ.'
                  : 'Enter the single-use 6-digit code dispatched to your email address.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 13, color: const Color(0xff64748b)),
            ),
            const SizedBox(height: 24),

            if (authState.errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xfffef2f2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xfff87171)),
                ),
                child: Text(
                  authState.errorMessage!,
                  style: const TextStyle(color: Color(0xffb91c1c), fontSize: 13),
                ),
              ),
              const SizedBox(height: 16),
            ],

            TextField(
              controller: _emailController,
              decoration: InputDecoration(
                labelText: isKn ? 'ಇಮೇಲ್ ವಿಳಾಸ' : 'Email Address',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _otpController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: GoogleFonts.spaceGrotesk(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: 8),
              decoration: InputDecoration(
                labelText: isKn ? '6-ಅಂಕಿಯ ಪರಿಶೀಲನಾ ಕೋಡ್' : '6-Digit OTP Code',
                hintText: '123456',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                counterText: '',
              ),
            ),
            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: isLoading ? null : _handleVerify,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff0F766E),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                    )
                  : Text(
                      isKn ? 'ಖಾತೆ ದೃಢೀಕರಿಸಿ' : 'Verify & Activate Account',
                      style: GoogleFonts.spaceGrotesk(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
            ),
            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: _resending ? null : _handleResend,
                  child: Text(
                    isKn ? 'ಕೋಡ್ ಮರುಕಳುಹಿಸಿ' : 'Resend Code',
                    style: const TextStyle(color: Color(0xff0F766E), fontSize: 13),
                  ),
                ),
                TextButton(
                  onPressed: widget.onBackToLogin,
                  child: Text(
                    isKn ? 'ಸೈನ್ ಇನ್‌ಗೆ ಹಿಂತಿರುಗಿ' : 'Back to Sign In',
                    style: const TextStyle(color: Color(0xff64748b), fontSize: 13),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),
            const Divider(color: Color(0xfff1f5f9), height: 1),
            const SizedBox(height: 12),
            const ServerStatusFooterLink(),
          ],
        ),
      ),
    ),
  );
  }
}

// ============================================================================
// 4. USER PROFILE DIALOG
// ============================================================================
class UserProfileDialog extends ConsumerWidget {
  final VoidCallback? onLogoutCompleted;

  const UserProfileDialog({super.key, this.onLogoutCompleted});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final isKn = ref.watch(kannadaModeProvider);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: const Color(0xff132C3B),
                  radius: 24,
                  child: Text(
                    (user?.fullName.isNotEmpty ?? false) ? user!.fullName[0].toUpperCase() : 'U',
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.fullName ?? (isKn ? 'ಬಳಕೆದಾರ' : 'Transit Commuter'),
                        style: GoogleFonts.spaceGrotesk(fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        user?.email ?? '',
                        style: const TextStyle(color: Color(0xff64748b), fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),

            // Role Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(isKn ? 'ಪಾತ್ರ:' : 'Role:', style: const TextStyle(color: Color(0xff64748b), fontSize: 13)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: user?.isAdmin ?? false ? const Color(0xff0F766E).withValues(alpha: 0.15) : const Color(0xffe2e8f0),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    user?.isAdmin ?? false ? 'ADMINISTRATOR' : 'COMMUTER',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: user?.isAdmin ?? false ? const Color(0xff0F766E) : const Color(0xff475569),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Verification status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(isKn ? 'ಸ್ಥಿತಿ:' : 'Email Status:', style: const TextStyle(color: Color(0xff64748b), fontSize: 13)),
                Row(
                  children: [
                    Icon(
                      (user?.isVerified ?? false) ? Icons.check_circle : Icons.warning_amber,
                      size: 16,
                      color: (user?.isVerified ?? false) ? const Color(0xff0F766E) : const Color(0xfff59e0b),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      (user?.isVerified ?? false) ? (isKn ? 'ದೃಢೀಕರಿಸಲಾಗಿದೆ' : 'VERIFIED') : (isKn ? 'ದೃಢೀಕರಿಸಲಾಗಿಲ್ಲ' : 'UNVERIFIED'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: (user?.isVerified ?? false) ? const Color(0xff0F766E) : const Color(0xfff59e0b),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Logout Button with confirmation
            OutlinedButton.icon(
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text(isKn ? 'ಲಾಗ್ ಔಟ್ ದೃಢೀಕರಿಸಿ' : 'Confirm Logout'),
                    content: Text(
                      isKn
                          ? 'ನೀವು ಖಚಿತವಾಗಿ ರೂಟ್ ರಯಟ್‌ನಿಂದ ಲಾಗ್ ಔಟ್ ಮಾಡಲು ಬಯಸುವಿರಾ?'
                          : 'Are you sure you want to log out of Route Riot? Your active session token will be revoked.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(isKn ? 'ರದ್ದುಮಾಡಿ' : 'Cancel'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xffdc2626)),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(isKn ? 'ಲಾಗ್ ಔಟ್' : 'Log Out', style: const TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                );

                if (confirm == true) {
                  await ref.read(authProvider.notifier).logout();
                  if (context.mounted) {
                    Navigator.pop(context);
                    onLogoutCompleted?.call();
                  }
                }
              },
              icon: const Icon(Icons.logout, color: Color(0xffdc2626), size: 18),
              label: Text(
                isKn ? 'ಖಾತೆಯಿಂದ ಲಾಗ್ ಔಟ್ ಮಾಡಿ' : 'Sign Out of Account',
                style: const TextStyle(color: Color(0xffdc2626), fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xfffca5a5)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: 8),

            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(isKn ? 'ಮುಚ್ಚಿ' : 'Close'),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 5. SERVER STATUS FOOTER LINK (PRE-AUTH CONNECTIVITY ACCESS)
// ============================================================================
class ServerStatusFooterLink extends ConsumerWidget {
  const ServerStatusFooterLink({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isKn = ref.watch(kannadaModeProvider);
    final config = ref.watch(serverConfigProvider);
    final isOnline = config.isHealthy == true;

    return Center(
      child: InkWell(
        onTap: () => showServerConnectionDialog(context),
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isOnline ? const Color(0xff10b981) : const Color(0xfff59e0b),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '${isKn ? "ಸರ್ವರ್ ಗೇಟ್‌ವೇ" : "Server"}: ${config.baseUrl}',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xff0F766E),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.edit, size: 12, color: Color(0xff0F766E)),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 6. PASSWORD RECOVERY SCREEN (FORGOT PASSWORD / OTP RESET)
// ============================================================================
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  final VoidCallback? onBackToLogin;

  const ForgotPasswordScreen({super.key, this.onBackToLogin});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _newPasswordController = TextEditingController();
  bool _codeSent = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleSendResetCode() async {
    final email = _emailController.text.trim();
    final isKn = ref.read(kannadaModeProvider);
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isKn ? 'ದಯವಿಟ್ಟು ನಿಮ್ಮ ಇಮೇಲ್ ನಮೂದಿಸಿ' : 'Please enter your email address.'),
          backgroundColor: const Color(0xffef4444),
        ),
      );
      return;
    }

    final success = await ref.read(authProvider.notifier).forgotPassword(email);
    if (success && mounted) {
      setState(() => _codeSent = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isKn ? 'ಮರುಹೊಂದಿಸುವ ಕೋಡ್ ಅನ್ನು ಇಮೇಲ್‌ಗೆ ಕಳುಹಿಸಲಾಗಿದೆ' : 'Password reset code sent to your email.'),
          backgroundColor: const Color(0xff0F766E),
        ),
      );
    }
  }

  Future<void> _handleResetPassword() async {
    final email = _emailController.text.trim();
    final otp = _otpController.text.trim();
    final newPass = _newPasswordController.text;
    final isKn = ref.read(kannadaModeProvider);

    if (otp.isEmpty || newPass.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isKn ? 'ದಯವಿಟ್ಟು ಕೋಡ್ ಮತ್ತು ಹೊಸ ಪಾಸ್‌ವರ್ಡ್ ನಮೂದಿಸಿ' : 'Please enter code and new password.'),
          backgroundColor: const Color(0xffef4444),
        ),
      );
      return;
    }

    final success = await ref.read(authProvider.notifier).resetPassword(
      email: email,
      otpCode: otp,
      newPassword: newPass,
    );

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isKn ? 'ಪಾಸ್‌ವರ್ಡ್ ಯಶಸ್ವಿಯಾಗಿ ನವೀಕರಿಸಲಾಗಿದೆ. ಲಾಗಿನ್ ಮಾಡಿ.' : 'Password reset successfully. Please sign in.'),
          backgroundColor: const Color(0xff0F766E),
        ),
      );
      widget.onBackToLogin?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isKn = ref.watch(kannadaModeProvider);
    final authState = ref.watch(authProvider);
    final isLoading = authState.status == AuthStatus.loading;

    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xff132C3B).withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.lock_reset_rounded, size: 36, color: Color(0xff132C3B)),
          ),
          const SizedBox(height: 16),
          Text(
            isKn ? 'ಪಾಸ್‌ವರ್ಡ್ ಮರುಹೊಂದಿಸಿ' : 'Password Recovery',
            textAlign: TextAlign.center,
            style: GoogleFonts.spaceGrotesk(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            !_codeSent
                ? (isKn
                    ? 'ನಿಮ್ಮ ಖಾತೆಯ ಇಮೇಲ್ ನಮೂದಿಸಿ. ಮರುಹೊಂದಿಸುವ ಕೋಡ್ ಕಳುಹಿಸಲಾಗುವುದು.'
                    : 'Enter your registered commuter email to receive a password reset code.')
                : (isKn
                    ? 'ನಿಮ್ಮ ಇಮೇಲ್‌ನಲ್ಲಿರುವ 6-ಅಂಕಿಯ ಕೋಡ್ ಮತ್ತು ಹೊಸ ಪಾಸ್‌ವರ್ಡ್ ನಮೂದಿಸಿ.'
                    : 'Enter the 6-digit code received and choose a strong new password.'),
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 13, color: const Color(0xff64748b)),
          ),
          const SizedBox(height: 24),

          if (authState.errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xfffef2f2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xfff87171)),
              ),
              child: Text(
                authState.errorMessage!,
                style: const TextStyle(color: Color(0xffb91c1c), fontSize: 13),
              ),
            ),
            const SizedBox(height: 16),
          ],

          TextField(
            controller: _emailController,
            enabled: !_codeSent && !isLoading,
            decoration: InputDecoration(
              labelText: isKn ? 'ಇಮೇಲ್ ವಿಳಾಸ' : 'Email Address',
              prefixIcon: const Icon(Icons.email_outlined, size: 20),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),

          if (_codeSent) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _otpController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: InputDecoration(
                labelText: isKn ? '6-ಅಂಕಿಯ ಕೋಡ್' : '6-Digit Reset Code',
                prefixIcon: const Icon(Icons.vpn_key_outlined, size: 20),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                counterText: '',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _newPasswordController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: isKn ? 'ಹೊಸ ಪಾಸ್‌ವರ್ಡ್' : 'New Password',
                prefixIcon: const Icon(Icons.lock_outline, size: 20),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                suffixIcon: IconButton(
                  icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, size: 20),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
            ),
          ],

          const SizedBox(height: 20),

          ElevatedButton(
            onPressed: isLoading ? null : (!_codeSent ? _handleSendResetCode : _handleResetPassword),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff132C3B),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                  )
                : Text(
                    !_codeSent
                        ? (isKn ? 'ಕೋಡ್ ಕಳುಹಿಸಿ' : 'Send Reset Code')
                        : (isKn ? 'ಪಾಸ್‌ವರ್ಡ್ ಬದಲಾಯಿಸಿ' : 'Update Password'),
                    style: GoogleFonts.spaceGrotesk(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
          ),

          const SizedBox(height: 12),

          TextButton(
            onPressed: widget.onBackToLogin,
            child: Text(
              isKn ? 'ಸೈನ್ ಇನ್‌ಗೆ ಹಿಂತಿರುಗಿ' : 'Back to Sign In',
              style: const TextStyle(color: Color(0xff64748b), fontSize: 13),
            ),
          ),

          const SizedBox(height: 16),
          const Divider(color: Color(0xfff1f5f9), height: 1),
          const SizedBox(height: 12),
          const ServerStatusFooterLink(),
        ],
      ),
    );
  }
}
