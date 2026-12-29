import 'package:flutter/material.dart';

import '../models/utilisateur.dart';
import '../services/services.dart';
import '../theme/theme_gmao.dart';
import '../widgets/section_fiche.dart';

/// Profil du technicien : nom, rôle, email, thème et déconnexion.
class ProfilScreen extends StatefulWidget {
  const ProfilScreen({super.key});

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  /// Gardé pour l'animation de fermeture : la session est alors déjà vide.
  Utilisateur? _utilisateur;

  bool _deconnexionEnCours = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _utilisateur ??= ServicesScope.of(context).session.utilisateur;
  }

  Future<void> _seDeconnecter() async {
    if (_deconnexionEnCours) return;
    final services = ServicesScope.of(context);
    final enAttente = services.saisies.enAttente.length;
    if (enAttente > 0 && await _confirmer(enAttente) != true) return;
    if (!mounted) return;
    setState(() => _deconnexionEnCours = true);
    // GmaoApp referme cet écran et affiche la connexion.
    await services.session.deconnecter();
  }

  Future<bool?> _confirmer(int enAttente) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(enAttente == 1
            ? 'Une clôture n’est pas envoyée'
            : '$enAttente clôtures ne sont pas envoyées'),
        content: const Text(
          'Elles restent sur ce téléphone et partiront quand tu te '
          'reconnecteras ici avec ton compte.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
  }

  /// « Bob Dupont » → « BD »
  static String _initiales(String nom) => nom
      .trim()
      .split(RegExp(r'\s+'))
      .where((mot) => mot.isNotEmpty)
      .take(2)
      .map((mot) => mot.characters.first.toUpperCase())
      .join();

  @override
  Widget build(BuildContext context) {
    final services = ServicesScope.of(context);
    final utilisateur = _utilisateur;
    return Scaffold(
      appBar: AppBar(title: const Text('Mon profil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (utilisateur != null) _buildIdentite(utilisateur),
          const SizedBox(height: 24),
          const TitreSection('Apparence'),
          ListenableBuilder(
            listenable: services.preferences,
            builder: (context, _) => _buildTheme(services),
          ),
          const SizedBox(height: 32),
          OutlinedButton.icon(
            onPressed: _deconnexionEnCours ? null : _seDeconnecter,
            icon: const Icon(Icons.logout),
            label: const Text('Se déconnecter'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              foregroundColor: context.couleurs.danger,
              side: BorderSide(color: context.couleurs.danger),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIdentite(Utilisateur utilisateur) {
    return CarteFiche(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            ExcludeSemantics(
              child: CircleAvatar(
                radius: 36,
                backgroundColor: CouleursGmao.teinte(context.schema.primary),
                child: Text(
                  _initiales(utilisateur.nom),
                  textScaler: TextScaler.noScaling, // reste dans le cercle
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: context.schema.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              utilisateur.nom,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(utilisateur.libelleRole, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 4),
            Text(
              utilisateur.email,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: context.schema.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTheme(AppServices services) {
    return CarteFiche(
      // Fond pour l'effet d'appui des lignes.
      child: Material(
        type: MaterialType.transparency,
        child: RadioGroup<ThemeMode>(
          groupValue: services.preferences.theme,
          onChanged: (theme) {
            if (theme != null) services.preferences.choisirTheme(theme);
          },
          child: const Column(
            children: [
              RadioListTile(
                value: ThemeMode.system,
                title: Text('Comme le téléphone'),
                secondary: Icon(Icons.brightness_auto),
              ),
              RadioListTile(
                value: ThemeMode.light,
                title: Text('Clair'),
                subtitle: Text('Le plus lisible en plein soleil'),
                secondary: Icon(Icons.light_mode),
              ),
              RadioListTile(
                value: ThemeMode.dark,
                title: Text('Sombre'),
                secondary: Icon(Icons.dark_mode),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
