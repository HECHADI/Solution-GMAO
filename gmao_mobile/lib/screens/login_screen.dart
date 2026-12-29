import 'package:flutter/material.dart';

import '../services/api_exception.dart';
import '../services/services.dart';
import '../theme/theme_gmao.dart';

/// Écran de connexion. La navigation vers la liste est faite par l'AuthGate
/// (main.dart) dès que la session passe à « connecté ».
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.message});

  /// Motif d'une déconnexion forcée (« Session expirée… », « Application
  /// réservée aux techniciens »), affiché au-dessus du formulaire.
  final String? message;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _motDePasseController = TextEditingController();

  bool _isLoading = false;
  String? _erreur;
  bool _motDePasseVisible = false;

  @override
  void dispose() {
    _emailController.dispose();
    _motDePasseController.dispose();
    super.dispose();
  }

  Future<void> _seConnecter() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _erreur = null;
    });

    try {
      await ServicesScope.of(context).session.connecter(
            _emailController.text.trim(),
            _motDePasseController.text,
          );
      // Succès : l'AuthGate remplace cet écran par la liste.
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final messageSession = _erreur == null ? widget.message : null;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: AutofillGroup(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ExcludeSemantics(
                      child: Icon(Icons.build_circle, size: 64, color: context.schema.primary),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'GMAO Technicien',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: context.schema.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Connecte-toi pour voir tes interventions',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, color: context.schema.onSurfaceVariant),
                    ),
                    const SizedBox(height: 32),

                    if (messageSession != null) ...[
                      _Bandeau(
                        message: messageSession,
                        icone: Icons.info_outline,
                        couleur: context.couleurs.enCours,
                      ),
                      const SizedBox(height: 16),
                    ],

                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          children: [
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Email requis';
                                }
                                if (!value.contains('@')) return 'Email invalide';
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _motDePasseController,
                              obscureText: !_motDePasseVisible,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.password],
                              decoration: InputDecoration(
                                labelText: 'Mot de passe',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  tooltip: _motDePasseVisible
                                      ? 'Masquer le mot de passe'
                                      : 'Afficher le mot de passe',
                                  icon: Icon(
                                    _motDePasseVisible
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                  ),
                                  onPressed: () => setState(
                                    () => _motDePasseVisible = !_motDePasseVisible,
                                  ),
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Mot de passe requis';
                                }
                                return null;
                              },
                              onFieldSubmitted: (_) => _seConnecter(),
                            ),

                            if (_erreur != null) ...[
                              const SizedBox(height: 16),
                              _Bandeau(
                                message: _erreur!,
                                icone: Icons.error_outline,
                                couleur: context.couleurs.danger,
                              ),
                            ],

                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _seConnecter,
                                child: _isLoading
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          semanticsLabel: 'Connexion en cours',
                                        ),
                                      )
                                    : const Text('Se connecter'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Bandeau extends StatelessWidget {
  const _Bandeau({
    required this.message,
    required this.icone,
    required this.couleur,
  });

  final String message;
  final IconData icone;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: CouleursGmao.teinte(couleur),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: couleur.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            Icon(icone, color: couleur, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message, style: TextStyle(color: couleur, fontSize: 14)),
            ),
          ],
        ),
      ),
    );
  }
}
