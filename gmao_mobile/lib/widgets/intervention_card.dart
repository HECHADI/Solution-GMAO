import 'package:flutter/material.dart';

import '../models/intervention.dart';
import '../models/saisie_cloture.dart';
import '../theme/theme_gmao.dart';
import 'pastille.dart';

/// Carte d'une intervention dans la liste : heure, statut, type, client, site,
/// adresse, équipement, et les boutons « Itinéraire » et « Démarrer ».
class InterventionCard extends StatelessWidget {
  const InterventionCard({
    super.key,
    required this.intervention,
    required this.maintenant,
    required this.onTap,
    this.onDemarrer,
    this.demarrageEnCours = false,
    this.onItineraire,
    this.etatSaisie = EtatSaisie.brouillon,
  });

  final Intervention intervention;

  /// Sert à n'afficher la date que si l'intervention n'est pas prévue aujourd'hui.
  final DateTime maintenant;

  final VoidCallback onTap;

  /// Null : pas de bouton « Démarrer ».
  final VoidCallback? onDemarrer;
  final bool demarrageEnCours;

  /// Null : pas de bouton « Itinéraire ».
  final VoidCallback? onItineraire;

  /// État de la clôture faite sur ce téléphone.
  final EtatSaisie etatSaisie;

  static const List<String> _jours = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];

  static String _deuxChiffres(int n) => n.toString().padLeft(2, '0');

  /// « 14:00 » aujourd'hui, « mer. 23/12 à 09:00 » un autre jour, avec
  /// l'année si elle est différente.
  static String formaterDate(DateTime? date, DateTime maintenant) {
    if (date == null) return 'Date à définir';
    final heure = '${_deuxChiffres(date.hour)}:${_deuxChiffres(date.minute)}';
    if (date.year == maintenant.year &&
        date.month == maintenant.month &&
        date.day == maintenant.day) {
      return heure;
    }
    final annee = date.year == maintenant.year ? '' : '/${date.year}';
    return '${_jours[date.weekday - 1]} ${_deuxChiffres(date.day)}/'
        '${_deuxChiffres(date.month)}$annee à $heure';
  }

  bool get _enRetard {
    final debut = intervention.dateDebut;
    return !intervention.estRealisee &&
        debut != null &&
        debut.isBefore(DateTime(maintenant.year, maintenant.month, maintenant.day));
  }

  @override
  Widget build(BuildContext context) {
    final i = intervention;
    final couleurDate = _enRetard ? context.couleurs.danger : context.schema.onSurface;
    final adresse = i.siteAdresse;
    final equipement = i.equipementNom;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Date et durée
              Row(
                children: [
                  Icon(Icons.access_time, size: 18, color: couleurDate),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: formaterDate(i.dateDebut, maintenant),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: couleurDate,
                        ),
                        children: [
                          if (i.dureeEstimee != null)
                            TextSpan(
                              text: '  (${i.dureeEstimee} min)',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.normal,
                                color: context.schema.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Pastille.statut(i.statut),
                  Pastille.type(i.type),
                  ?Pastille.saisie(etatSaisie),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                i.titre,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              _Ligne(icone: Icons.business, texte: i.clientNom),
              _Ligne(
                icone: Icons.location_on,
                texte: i.siteNom,
                detail: adresse,
              ),
              if (equipement != null)
                _Ligne(icone: Icons.precision_manufacturing, texte: equipement),
              if (onItineraire != null || onDemarrer != null) ...[
                const SizedBox(height: 14),
                // Retient les appuis sur la rangée de boutons : un second appui
                // sur « Démarrer » pendant l'envoi ne doit pas ouvrir la fiche.
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: () {},
                  child: Row(
                    children: [
                      if (onItineraire != null) Expanded(child: _boutonItineraire()),
                      if (onItineraire != null && onDemarrer != null) const SizedBox(width: 12),
                      if (onDemarrer != null) Expanded(child: _boutonDemarrer()),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _boutonItineraire() {
    return OutlinedButton.icon(
      onPressed: onItineraire,
      icon: const Icon(Icons.directions),
      label: const _TexteBouton('Itinéraire'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
    );
  }

  Widget _boutonDemarrer() {
    return ElevatedButton.icon(
      onPressed: demarrageEnCours ? null : onDemarrer,
      icon: demarrageEnCours
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                semanticsLabel: 'Démarrage en cours',
              ),
            )
          : const Icon(Icons.play_arrow),
      label: const _TexteBouton('Démarrer'),
      style: ElevatedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        backgroundColor: CouleursGmao.boutonDemarrer,
      ),
    );
  }
}

/// Texte de bouton qui rétrécit au lieu de déborder (petit écran, gros caractères).
class _TexteBouton extends StatelessWidget {
  const _TexteBouton(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(texte),
    );
  }
}

class _Ligne extends StatelessWidget {
  const _Ligne({
    required this.icone,
    required this.texte,
    this.detail,
  });

  final IconData icone;
  final String texte;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icone, size: 18, color: context.schema.primary),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(texte, style: const TextStyle(fontSize: 15)),
                if (detail != null)
                  Text(detail!, style: TextStyle(fontSize: 14, color: context.schema.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
