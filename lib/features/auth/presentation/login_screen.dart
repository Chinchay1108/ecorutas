import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/config/api_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_styles.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/eco_button.dart';
import '../../../core/widgets/eco_header_wave.dart';
import '../../../core/widgets/eco_pill_selector.dart';
import '../../../core/widgets/eco_role_card.dart';
import '../../../data/services/auth_service.dart';
import '../../citizen/presentation/citizen_shell_screen.dart';
import '../../worker/presentation/worker_shell_screen.dart';
import 'register_citizen_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identificadorController = TextEditingController();
  final _passwordController = TextEditingController();

  String _selectedRole = 'ciudadano'; // 'ciudadano' | 'trabajador'
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _identificadorController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authResp = await AuthService.login(
        identificador: _identificadorController.text,
        password: _passwordController.text,
      );

      if (!mounted) return;

      if (authResp.accountType == 'trabajador') {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const WorkerShellScreen()),
        );
      } else {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const CitizenShellScreen()),
        );
      }
    } on ApiException catch (e) {
      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
      setState(() {
        _errorMessage = 'No se pudo iniciar sesión. Compruebe su conexión de red.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: AppStyles.borderLarge),
        title: Row(
          children: [
            const Icon(Icons.info_outline, color: AppColors.primary),
            const SizedBox(width: 8),
            Text('Acerca de EcoRutas', style: AppTypography.h3),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${AppConstants.appName} v${AppConstants.appVersion}',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 6),
            Text(
              'Servicio de Recojo de Residuos, control de rutas en vivo y gestión de personal operativo.',
              style: AppTypography.bodyMedium,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: AppStyles.borderSmall,
              ),
              child: Row(
                children: [
                  const Icon(Icons.cloud_done_outlined, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Servidor: ${ApiConfig.hostUrl}',
                      style: GoogleFonts.poppins(fontSize: 11, color: AppColors.primaryDark),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cerrar',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // 1. Cabecera Curva con Logo EcoRutas (Figma)
            const EcoHeaderWave(height: 240),

            // 2. Contenido del Formulario
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Selector tipo píldora (Iniciar sesión / Crear cuenta)
                    EcoPillSelector(
                      options: const ['Iniciar sesión', 'Crear cuenta'],
                      selectedIndex: 0,
                      onSelect: (index) {
                        if (index == 1) {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RegisterCitizenScreen(),
                            ),
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 22),

                    // Selector de Rol ("SOY UN/A")
                    Text(
                      'SOY UN/A',
                      style: AppTypography.labelUppercase,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: EcoRoleCard(
                            icon: Icons.person_outline,
                            title: 'Ciudadano',
                            subtitle: 'Seguimiento y alertas',
                            isSelected: _selectedRole == 'ciudadano',
                            onTap: () {
                              setState(() {
                                _selectedRole = 'ciudadano';
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: EcoRoleCard(
                            icon: Icons.engineering_outlined,
                            title: 'Trabajador',
                            subtitle: 'Gestión de rutas',
                            isSelected: _selectedRole == 'trabajador',
                            onTap: () {
                              setState(() {
                                _selectedRole = 'trabajador';
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // Mensaje de Error si ocurre
                    if (_errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.errorLight,
                          borderRadius: AppStyles.borderMedium,
                          border: Border.all(color: AppColors.errorBorder),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: GoogleFonts.poppins(
                                  color: AppColors.error,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Campo: Correo Electrónico o DNI
                    Text(
                      'CORREO ELECTRÓNICO O DNI',
                      style: AppTypography.labelUppercase,
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _identificadorController,
                      style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                      decoration: AppStyles.inputDecoration(
                        hintText: _selectedRole == 'ciudadano'
                            ? 'nombre@correo.com o DNI'
                            : 'DNI o correo de colaborador',
                        prefixIcon: const Icon(
                          Icons.mail_outline,
                          color: AppColors.textMuted,
                          size: 20,
                        ),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Ingrese su DNI o correo'
                          : null,
                    ),
                    const SizedBox(height: 16),

                    // Campo: Contraseña
                    Text(
                      'CONTRASEÑA',
                      style: AppTypography.labelUppercase,
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _passwordController,
                      style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                      decoration: AppStyles.inputDecoration(
                        hintText: '••••••••',
                        prefixIcon: const Icon(
                          Icons.lock_outline,
                          color: AppColors.textMuted,
                          size: 20,
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            color: AppColors.textMuted,
                            size: 20,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                      ),
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _handleLogin(),
                      validator: (v) => (v == null || v.isEmpty)
                          ? 'Ingrese su contraseña'
                          : null,
                    ),
                    const SizedBox(height: 24),

                    // Botón Principal Ingresar
                    EcoButton(
                      text: 'Ingresar',
                      isLoading: _isLoading,
                      onPressed: _handleLogin,
                    ),
                    const SizedBox(height: 20),

                    // Nota informativa sobre cuentas operativas
                    Text(
                      'Las cuentas de personal operativo se asignan desde el panel administrativo de EcoRutas.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySmall,
                    ),
                    const SizedBox(height: 24),

                    // Botón Flotante/Inferior de Configuración / Información (Figma)
                    Center(
                      child: GestureDetector(
                        onTap: _showInfoDialog,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.settings_outlined,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
