import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/validators.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth/auth_layout.dart';
import '../../widgets/auth/register_header.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import 'login_screen.dart';
import '../../utils/app_copy.dart';

/// Register screen. Collects Full Name, Email, Password and Confirm Password,
/// validates them, and calls AuthService.register(). (Registration logic is
/// unchanged; this file only redesigns the presentation.)
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _authService = AuthService();

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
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
      await _authService.register(
        fullName: _fullNameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(AppCopy.accountCreated),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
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
    return AuthLayout(
      statusBarStyle: SystemUiOverlayStyle.light, // plum header panel is dark
      content: Column(
        children: [
          const RegisterHeader(),
          // The form card overlaps the bottom of the plum header by 30px.
          Transform.translate(
            offset: const Offset(0, -30),
            child: Padding(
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
                          label: 'Full name',
                          hintText: 'Your full name',
                          controller: _fullNameController,
                          validator: Validators.fullName,
                          prefixIcon: Icons.person_outline_rounded,
                          textCapitalization: TextCapitalization.words,
                          autofillHints: const [AutofillHints.name],
                          enabled: !_isLoading,
                          onChanged: _clearError,
                        ),
                        const SizedBox(height: 18),
                        AppTextField(
                          label: 'Email address',
                          hintText: 'you@example.com',
                          controller: _emailController,
                          validator: Validators.email,
                          prefixIcon: Icons.mail_outline_rounded,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          enabled: !_isLoading,
                          onChanged: _clearError,
                        ),
                        const SizedBox(height: 18),
                        AppTextField(
                          label: 'Password',
                          hintText: 'Create a password',
                          helperText: 'At least 8 characters',
                          controller: _passwordController,
                          validator: Validators.password,
                          prefixIcon: Icons.lock_outline_rounded,
                          isPassword: true,
                          autofillHints: const [AutofillHints.newPassword],
                          enabled: !_isLoading,
                          onChanged: _clearError,
                        ),
                        const SizedBox(height: 18),
                        AppTextField(
                          label: 'Confirm password',
                          hintText: 'Re-enter your password',
                          controller: _confirmPasswordController,
                          validator: (value) =>
                              Validators.confirmPassword(value, _passwordController.text),
                          prefixIcon: Icons.verified_user_outlined,
                          isPassword: true,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.newPassword],
                          enabled: !_isLoading,
                          onChanged: _clearError,
                          onSubmitted: (_) => _submit(),
                        ),
                        AuthErrorBanner(message: _errorMessage),
                        const SizedBox(height: 22),
                        AppButton(
                          label: 'Create Account',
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
          ),
        ],
      ),
      footer: Transform.translate(
        offset: const Offset(0, -30), // matches the card's upward shift
        child: AuthFooterLink(
          prompt: 'Already have an account?',
          action: 'Log in',
          onTap: _isLoading
              ? null
              : () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  ),
        ),
      ),
    );
  }
}
