import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/intervention.dart';
import '../models/intervention_detail.dart';
import '../models/saisie_cloture.dart';
import '../services/api_exception.dart';
import '../services/envoi_clotures.dart';
import '../services/services.dart';
import '../theme/theme_gmao.dart';
import '../utils/format_date.dart';
import '../widgets/cloture_en_attente.dart';
import '../widgets/cloture_enregistree.dart';
import '../widgets/formulaire_cloture.dart';
import '../widgets/historique_equipement.dart';
import '../widgets/message.dart';
import '../widgets/pastille.dart';
import '../widgets/saisie_refusee.dart';
import '../widgets/section_fiche.dart';

/// Fiche d'une intervention : informations, historique de l'équipement, puis
/// le formulaire de clôture, la clôture en attente d'envoi ou, si elle est
/// réalisée, ce qui a été enregistré.
///
/// S'affiche tout de suite avec les données de la liste ; la fiche complète
/// arrive ensuite. Si elle ne charge pas (pas de réseau), le formulaire reste
/// utilisable.
class InterventionDetailsScreen extends StatefulWidget {
  const InterventionDetailsScreen({super.key, required this.intervention});

  final Intervention intervention;

  @override
  State<InterventionDetailsScreen> createState() => _InterventionDetailsScreenState();
}

class _InterventionDetailsScreenState extends State<InterventionDetailsScreen> {
  final ScrollController _defilement = ScrollController();

  AppServices? _servicesOuNull;
  AppServices get _services => _servicesOuNull!;

  /// null pendant sa lecture sur le téléphone.
  SaisieCloture? _saisie;

  late Intervention _intervention = widget.intervention;
  InterventionDetail? _detail;
  String? _erreurDetail;

  /// Numéro du dernier chargement : une réponse plus ancienne est ignorée.
  int _numeroChargement = 0;

  bool _demarrageEnCours = false;

  /// Vrai pendant l'envoi lancé depuis cette fiche.
  bool _validationEnCours = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_servicesOuNull != null) return;
    _servicesOuNull = ServicesScope.of(context);
    _services.saisies.addListener(_surSaisies);
    _services.envois.addListener(_surSaisies);
    _ouvrirSaisie();
    _chargerDetail();
  }

  Future<void> _ouvrirSaisie() async {
    final saisie = await _services.saisies.ouvrir(_intervention);
    if (!mounted) return;
    setState(() => _saisie = saisie);
    _classerSaisieDepassee();
  }

  @override
  void dispose() {
    _services.saisies.removeListener(_surSaisies);
    _services.envois.removeListener(_surSaisies);
    _defilement.dispose();
    super.dispose();
  }

  void _afficherMessage(String texte, {bool erreur = false}) {
    if (mounted) afficherMessage(context, texte, erreur: erreur);
  }

  /// Intervention clôturée ailleurs alors qu'un brouillon existe ici : il ne
  /// peut plus être envoyé, mais on ne l'efface pas sans prévenir.
  void _classerSaisieDepassee() {
    final saisie = _saisie;
    if (saisie == null || saisie.etat != EtatSaisie.brouillon) return;
    if (!_intervention.estRealisee || saisie.estVide || saisie.supprimee) return;
    _services.saisies.passer(
      saisie,
      EtatSaisie.refusee,
      message: 'Cette intervention était déjà clôturée avec un autre contenu.',
    );
  }

  // ---------------------------------------------------------------------------
  // Chargement et démarrage
  // ---------------------------------------------------------------------------

  Future<void> _chargerDetail() async {
    final numero = ++_numeroChargement;
    try {
      final detail = await _services.interventions.detail(_intervention.id);
      if (mounted && numero == _numeroChargement) _appliquerDetail(detail);
    } on SessionExpireeException {
      // Retour automatique à l'écran de connexion.
    } catch (e) {
      if (mounted && numero == _numeroChargement) {
        setState(() => _erreurDetail = messageErreur(e));
      }
    }
  }

  void _appliquerDetail(InterventionDetail detail) {
    _numeroChargement++; // un chargement encore en cours serait plus ancien
    setState(() {
      _detail = detail;
      _intervention = detail.intervention;
      _erreurDetail = null;
    });
    _classerSaisieDepassee();
  }

  void _reessayerDetail() {
    setState(() => _erreurDetail = null);
    _chargerDetail();
  }

  Future<void> _demarrer() async {
    if (_demarrageEnCours) return;
    setState(() => _demarrageEnCours = true);
    try {
      final misAJour = await _services.interventions.demarrer(_intervention.id);
      if (!mounted) return;
      setState(() => _intervention = misAJour);
      _afficherMessage('Intervention démarrée.');
      _chargerDetail();
    } on SessionExpireeException {
      // Retour automatique à l'écran de connexion.
    } catch (e) {
      _afficherMessage(messageErreur(e), erreur: true);
      if (mounted) _chargerDetail(); // déjà démarrée ou clôturée ailleurs ?
    } finally {
      if (mounted) setState(() => _demarrageEnCours = false);
    }
  }

  // ---------------------------------------------------------------------------
  // Clôture
  // ---------------------------------------------------------------------------

  /// Une clôture peut partir (ou être refusée) en arrière-plan pendant que sa
  /// fiche est ouverte.
  void _surSaisies() {
    if (!mounted) return;
    setState(() {});
    if (_saisie?.supprimee == true && !_validationEnCours && !_intervention.estRealisee) {
      _chargerDetail();
    }
  }

  Future<void> _valider(Uint8List signaturePng) async {
    final saisie = _saisie!;
    _validationEnCours = true;
    if (_defilement.hasClients) _defilement.jumpTo(0);
    final ResultatEnvoi resultat;
    try {
      resultat = await _services.envois.validerEtEnvoyer(saisie, signaturePng);
    } finally {
      _validationEnCours = false;
    }
    // Le technicien a pu revenir à la liste sans attendre.
    if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
    switch (resultat) {
      case ResultatEnvoi.envoyee:
        Navigator.pop(context); // la liste annonce le succès et se recharge
      case ResultatEnvoi.enAttente:
        // Pas gardée sur le téléphone : on reste, l'avertissement est affiché.
        if (!saisie.surTelephone) return;
        afficherMessage(
          context,
          'Clôture enregistrée sur ton téléphone. Elle partira dès que le '
          'serveur répondra.',
          attention: true,
        );
        Navigator.pop(context);
      case ResultatEnvoi.refusee:
        _afficherMessage(saisie.message ?? 'Clôture refusée.', erreur: true);
        _chargerDetail();
    }
  }

  // ---------------------------------------------------------------------------
  // Affichage
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final enAttente = _saisie?.etat == EtatSaisie.enAttente;
    return Scaffold(
      appBar: AppBar(title: const Text("Détails de l'intervention")),
      body: SingleChildScrollView(
        controller: _defilement,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInformations(),
            const SizedBox(height: 16),
            if (_intervention.statut == InterventionStatus.aFaire && !enAttente) ...[
              _buildBoutonDemarrer(),
              const SizedBox(height: 16),
            ],
            HistoriqueEquipement(
              lignes: _detail?.historique,
              erreur: _erreurDetail,
              onReessayer: _reessayerDetail,
            ),
            const SizedBox(height: 20),
            ..._buildCloture(),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildCloture() {
    final saisie = _saisie;
    final refusee = saisie != null && saisie.etat == EtatSaisie.refusee && !saisie.supprimee;

    if (_intervention.estRealisee) {
      return [
        if (refusee) ...[_buildRefus(saisie, corrigible: false), const SizedBox(height: 20)],
        ClotureEnregistree(
          dateFin: _intervention.dateFin,
          detail: _detail,
          erreur: _erreurDetail,
          onReessayer: _reessayerDetail,
        ),
      ];
    }
    // Saisie en cours de lecture, ou clôture envoyée et fiche pas encore à jour.
    if (saisie == null || saisie.supprimee) {
      return [EtatSection(erreur: _erreurDetail, onReessayer: _reessayerDetail)];
    }
    if (saisie.etat == EtatSaisie.enAttente) {
      return [
        ClotureEnAttente(
          saisie: saisie,
          envoiEnCours: _services.envois.envoiEnCours(saisie.interventionId),
          onEnvoyer: _services.envois.envoyerTout,
        ),
      ];
    }
    return [
      if (refusee) ...[_buildRefus(saisie, corrigible: true), const SizedBox(height: 20)],
      FormulaireCloture(
        saisie: saisie,
        onModification: () => _services.saisies.modifiee(saisie),
        onValider: _valider,
      ),
    ];
  }

  Widget _buildRefus(SaisieCloture saisie, {required bool corrigible}) => SaisieRefusee(
        saisie: saisie,
        corrigible: corrigible,
        onSupprimer: () => _services.saisies.supprimer(saisie),
      );

  Widget _buildInformations() {
    final i = _intervention;
    return CarteFiche(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              i.titre,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                Pastille.statut(i.statut),
                Pastille.type(i.type),
              ],
            ),
            const Divider(height: 20),
            if (i.dateDebut != null)
              LigneInfo(
                icone: Icons.schedule,
                texte: 'Le ${formaterJourHeure(i.dateDebut!)}',
                detail: i.dureeEstimee != null ? 'Durée estimée : ${i.dureeEstimee} min' : null,
              ),
            LigneInfo(
              icone: Icons.business,
              texte: i.clientNom,
              detail: i.clientTelephone,
            ),
            LigneInfo(
              icone: Icons.location_on,
              texte: i.siteNom,
              detail: i.siteAdresse,
            ),
            if (i.equipementNom != null)
              LigneInfo(
                icone: Icons.precision_manufacturing,
                texte: i.equipementNom!,
                detail: i.equipementNumeroSerie != null
                    ? 'N° de série : ${i.equipementNumeroSerie}'
                    : null,
              ),
            if (i.description != null) ...[
              const Divider(height: 24),
              Text(i.description!, style: const TextStyle(fontSize: 15)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBoutonDemarrer() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _demarrageEnCours ? null : _demarrer,
        icon: _demarrageEnCours
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  semanticsLabel: 'Démarrage en cours',
                ),
              )
            : const Icon(Icons.play_arrow),
        label: const Text("Démarrer l'intervention"),
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          backgroundColor: CouleursGmao.boutonDemarrer,
        ),
      ),
    );
  }
}
