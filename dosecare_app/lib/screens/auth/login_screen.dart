import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/validators.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth/auth_art.dart';
import '../../widgets/auth/auth_layout.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../dashboard/dashboard_screen.dart';
import 'register_screen.dart';
import '../../utils/app_copy.dart';

/// Login screen. Collects Email + Password, calls AuthService.login(), and
/// opens the Dashboard on success. (Authentication logic is unchanged; this
/// file only redesigns the presentation.)
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _clearError(String _) {
    if (_errorMessage != null) setState(() => _errorMessage = null);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final user = await _authService.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => DashboardScreen(user: user)),
        (route) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = AppCopy.requestFailed);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;

    return AuthLayout(
      content: Column(
        children: [
          Stack(
            children: [
              Positioned(top: topInset + 4, right: -8, child: const LoginHeroArt()),
              Padding(
                padding: EdgeInsets.fromLTRB(24, topInset + 20, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AuthBrand(),
                    const SizedBox(height: 108),
                    Text(
                      'Welcome back to DoseCare',
                      style: AppTextStyles.jakarta(
                        size: 33,
                        weight: FontWeight.w800,
                        color: AppColors.plum,
                        letterSpacing: -0.7,
                        height: 1.12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Your health routine, thoughtfully organized.',
                      style: AppTextStyles.interText(size: 15.5, color: AppColors.mutedText, height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 26),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: DashboardCard(
              radius: 32,
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppTextField(
                        label: 'Email address',
                        hintText: 'you@example.com',
                        controller: _emailController,
                        validator: Validators.email,
                        prefixIcon: Icons.mail_outline_rounded,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        enabled: !_isLoading,
                        onChanged: _clearError,
                      ),
                      const SizedBox(height: 18),
                      AppTextField(
                        label: 'Password',
                        hintText: 'Enter your password',
                        controller: _passwordController,
                        validator: (value) => Validators.required(value, fieldName: 'Password'),
                        prefixIcon: Icons.lock_outline_rounded,
                        isPassword: true,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        enabled: !_isLoading,
                        onChanged: _clearError,
                        onSubmitted: (_) => _submit(),
                      ),
                      AuthErrorBanner(message: _errorMessage),
                      const SizedBox(height: 22),
                      AppButton(
                        label: 'Log In',
                        trailingIcon: Icons.arrow_forward_rounded,
                        isLoading: _isLoading,
                        onPressed: _submit,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      footer: AuthFooterLink(
        prompt: "Don't have an account?",
        action: 'Create one',
        onTap: _isLoading
            ? null
            : () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const RegisterScreen()),
                ),
      ),
    );
  }
}
