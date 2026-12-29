import 'dart:async';

import 'package:flutter/material.dart';

import '../models/intervention.dart';
import '../models/planning.dart';
import '../models/saisie_cloture.dart';
import '../services/api_exception.dart';
import '../services/itineraire_service.dart';
import '../services/services.dart';
import '../theme/theme_gmao.dart';
import '../utils/format_date.dart';
import '../widgets/intervention_card.dart';
import '../widgets/message.dart';
import '../widgets/saisie_refusee.dart';
import 'intervention_details_screen.dart';
import 'profil_screen.dart';

/// Accueil du technicien : planning en trois onglets (Aujourd'hui, À venir,
/// Terminées), recherche, démarrage et itinéraire depuis la liste.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  /// Au retour dans l'application, la liste est rechargée si elle est plus
  /// ancienne (ex. : téléphone resté ouvert sur le planning de la veille).
  static const Duration _ageMaxListe = Duration(minutes: 5);

  final _rechercheController = TextEditingController();
  late final AppLifecycleListener _cycleDeVie;

  AppServices? _services;
  StreamSubscription<SaisieCloture>? _envoyees;

  /// Null tant que rien n'est chargé, ni du serveur ni du téléphone.
  List<Intervention>? _interventions;

  /// Date de la liste affichée (elle peut venir du téléphone).
  DateTime? _listeDu;

  /// Dernier chargement réussi depuis le serveur.
  DateTime? _dernierChargement;
  bool _enChargement = true;
  String? _erreur;

  /// Numéro du dernier chargement lancé : la réponse d'un chargement plus
  /// ancien est ignorée, elle pourrait annuler un démarrage à l'écran.
  int _numeroChargement = 0;

  /// Interventions dont le démarrage est en cours d'envoi.
  final Set<int> _demarrages = {};

  @override
  void initState() {
    super.initState();
    _cycleDeVie = AppLifecycleListener(onResume: _auRetourDansLApplication);
    // Après le premier build : ServicesScope.of(context) est alors disponible.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _charger();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_services != null) return;
    final services = _services = ServicesScope.of(context);
    services.saisies.addListener(_rafraichir);
    services.envois.addListener(_rafraichir);
    _envoyees = services.envois.envoyees.listen(_surClotureEnvoyee);
  }

  @override
  void dispose() {
    _services?.saisies.removeListener(_rafraichir);
    _services?.envois.removeListener(_rafraichir);
    _envoyees?.cancel();
    _cycleDeVie.dispose();
    _rechercheController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  void _rafraichir() {
    if (mounted) setState(() {});
  }

  /// Clôture reçue par le serveur, envoyée à l'instant depuis sa fiche ou plus
  /// tard en arrière-plan : annoncée ici dans tous les cas, une seule fois.
  void _surClotureEnvoyee(SaisieCloture saisie) {
    if (!mounted) return;
    _afficherMessage('Intervention clôturée avec succès : ${saisie.titre}');
    _charger();
  }

  void _auRetourDansLApplication() {
    if (_enChargement) return;
    final dernier = _dernierChargement;
    if (dernier == null || DateTime.now().difference(dernier) > _ageMaxListe) {
      _charger();
    }
  }

  Future<void> _charger() async {
    final services = ServicesScope.of(context);
    final utilisateur = services.session.utilisateur;
    if (utilisateur == null) return; // session fermée entre-temps

    final numero = ++_numeroChargement;
    setState(() {
      _enChargement = true;
      _erreur = null;
    });
    if (_interventions == null) unawaited(_afficherListeDuTelephone(utilisateur.id));

    List<Intervention>? recues;
    String? erreur;
    try {
      recues = await services.interventions.mesInterventions(utilisateur.id);
    } on SessionExpireeException {
      return; // retour automatique à l'écran de connexion (SessionManager)
    } catch (e) {
      erreur = messageErreur(e);
    }

    if (!mounted || numero != _numeroChargement) return;
    setState(() {
      _enChargement = false;
      _erreur = erreur;
      if (recues != null) {
        _interventions = recues;
        _listeDu = _dernierChargement = DateTime.now();
      }
      // En cas d'erreur, la liste déjà affichée reste consultable.
    });

    if (recues != null) {
      // Le serveur répond : bon moment pour envoyer ce qui attend, et pour
      // garder le stock du véhicule en vue d'une clôture sans réseau.
      if (services.saisies.enAttente.isNotEmpty) unawaited(services.envois.envoyerTout());
      unawaited(
        services.stock.stockVehicule(utilisateur.id).then((_) {}, onError: (_) {}),
      );
    }
  }

  /// Affiche la dernière liste reçue en attendant (ou à la place de) la réponse.
  Future<void> _afficherListeDuTelephone(int technicienId) async {
    final copie =
        await _services!.interventions.mesInterventionsHorsLigne(technicienId);
    if (copie == null || !mounted || _interventions != null) return;
    setState(() {
      _interventions = copie.interventions;
      _listeDu = copie.recueLe;
    });
  }

  Future<void> _demarrer(Intervention intervention) async {
    if (_demarrages.contains(intervention.id)) return;
    setState(() => _demarrages.add(intervention.id));

    var recharger = true;
    try {
      final misAJour =
          await ServicesScope.of(context).interventions.demarrer(intervention.id);
      if (!mounted) return;
      setState(() {
        _interventions = [
          for (final i in _interventions ?? const <Intervention>[])
            i.id == misAJour.id ? misAJour : i,
        ];
      });
      _afficherMessage('Intervention démarrée.');
    } on SessionExpireeException {
      return;
    } catch (e) {
      // Message du backend, ex. « Cette intervention est déjà en cours. » :
      // la liste est alors rechargée pour montrer le vrai statut.
      recharger = e is! ReseauException;
      _afficherMessage(messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _demarrages.remove(intervention.id));
    }
    if (mounted && recharger) await _charger();
  }

  Future<void> _ouvrirItineraire(Intervention intervention) async {
    final ouvert = await ServicesScope.of(context).itineraires.ouvrir(intervention);
    if (!ouvert) {
      _afficherMessage("Impossible d'ouvrir une application de cartes.", erreur: true);
    }
  }

  Future<void> _ouvrirFiche(Intervention intervention) async {
    FocusScope.of(context).unfocus();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => InterventionDetailsScreen(intervention: intervention),
      ),
    );
    // Au retour (après démarrage, clôture ou simple consultation).
    if (mounted) await _charger();
  }

  void _ouvrirProfil() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ProfilScreen()),
    );
  }

  /// Ouvre la fiche pour corriger ; si l'intervention n'est plus dans la liste
  /// (réassignée, supprimée), montre ce qui avait été écrit.
  void _voirRefus(SaisieCloture saisie) {
    for (final i in _interventions ?? const <Intervention>[]) {
      if (i.id == saisie.interventionId) {
        _ouvrirFiche(i);
        return;
      }
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(saisie.titre),
        contentPadding: const EdgeInsets.all(16),
        content: SingleChildScrollView(
          child: SaisieRefusee(
            saisie: saisie,
            corrigible: false,
            onSupprimer: () {
              Navigator.pop(context);
              _services!.saisies.supprimer(saisie);
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _afficherMessage(String texte, {bool erreur = false}) {
    if (mounted) afficherMessage(context, texte, erreur: erreur);
  }

  // ---------------------------------------------------------------------------
  // Affichage
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final maintenant = DateTime.now();
    final jour = maintenant.day.toString().padLeft(2, '0');
    final mois = maintenant.month.toString().padLeft(2, '0');
    final services = ServicesScope.of(context);
    final enAttente = services.saisies.enAttente.length;
    final refusees = services.saisies.refusees;
    final listeDu = _listeDu;

    final interventions = _interventions;
    final recherche = _rechercheController.text.trim();
    final planning = interventions == null
        ? null
        : Planning.repartir(interventions, maintenant: maintenant, recherche: recherche);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Mes interventions'),
              Text(
                "Aujourd'hui, $jour/$mois/${maintenant.year}",
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.normal),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Actualiser',
              onPressed: _enChargement ? null : _charger,
            ),
            IconButton(
              icon: const Icon(Icons.account_circle),
              tooltip: 'Mon profil',
              onPressed: _ouvrirProfil,
            ),
          ],
          bottom: TabBar(
            labelPadding: const EdgeInsets.symmetric(horizontal: 6),
            tabs: [
              _onglet(
                "Aujourd'hui",
                planning == null
                    ? null
                    : planning.enRetard.length + planning.aujourdhui.length,
              ),
              _onglet('À venir', planning?.aVenir.length),
              _onglet('Terminées', planning?.terminees.length),
            ],
          ),
        ),
        body: Column(
          children: [
            // Liste du téléphone affichée en attendant celle du serveur.
            if (planning != null && _enChargement && _dernierChargement == null)
              const LinearProgressIndicator(semanticsLabel: 'Mise à jour de la liste'),
            if (planning != null) _buildRecherche(recherche),
            if (refusees.isNotEmpty)
              _Bandeau(
                texte: 'Clôture refusée : ${refusees.first.titre}',
                couleur: context.couleurs.danger,
                action: 'Voir',
                onAction: () => _voirRefus(refusees.first),
              ),
            if (enAttente > 0)
              _Bandeau(
                texte: enAttente == 1
                    ? "1 clôture en attente d'envoi"
                    : "$enAttente clôtures en attente d'envoi",
                couleur: context.couleurs.enAttente,
                action: 'Envoyer',
                enCours: services.envois.enCours,
                onAction: services.envois.envoyerTout,
              ),
            if (planning != null && _erreur != null)
              _Bandeau(
                texte: listeDu == null
                    ? _erreur!
                    : '${_erreur!} Liste du ${formaterJourHeure(listeDu)}.',
                couleur: context.couleurs.enCours,
                action: 'Réessayer',
                onAction: _charger,
              ),
            Expanded(child: _buildCorps(planning, recherche, maintenant)),
          ],
        ),
      ),
    );
  }

  Widget _onglet(String titre, int? nombre) {
    return Tab(
      height: 48,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          nombre == null ? titre : '$titre ($nombre)',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildRecherche(String recherche) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: TextField(
        controller: _rechercheController,
        textInputAction: TextInputAction.search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: 'Rechercher (site, client, équipement…)',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: recherche.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Effacer la recherche',
                  onPressed: () => setState(_rechercheController.clear),
                ),
        ),
      ),
    );
  }

  Widget _buildCorps(Planning? planning, String recherche, DateTime maintenant) {
    if (planning == null) {
      final erreur = _erreur;
      if (erreur != null) return _buildErreur(erreur);
      return const Center(
        child: CircularProgressIndicator(
          semanticsLabel: 'Chargement des interventions',
        ),
      );
    }

    final retard = planning.enRetard;
    return TabBarView(
      children: [
        _buildListe(
          cle: 'aujourdhui',
          elements: [
            if (retard.isNotEmpty) ...[
              _Titre('En retard (${retard.length})', retard: true),
              ...retard,
              if (planning.aujourdhui.isNotEmpty || recherche.isEmpty)
                const _Titre("Aujourd'hui"),
              if (planning.aujourdhui.isEmpty && recherche.isEmpty)
                const _Message("Aucune intervention aujourd'hui"),
            ],
            ...planning.aujourdhui,
          ],
          vide: "Aucune intervention aujourd'hui",
          recherche: recherche,
          maintenant: maintenant,
          demarrable: true,
        ),
        _buildListe(
          cle: 'a-venir',
          elements: planning.aVenir,
          vide: 'Aucune intervention à venir',
          recherche: recherche,
          maintenant: maintenant,
        ),
        _buildListe(
          cle: 'terminees',
          elements: planning.terminees,
          vide: 'Aucune intervention terminée',
          recherche: recherche,
          maintenant: maintenant,
        ),
      ],
    );
  }

  /// [elements] : interventions, [_Titre] et [_Message], construits à la
  /// demande (la liste des terminées peut être longue).
  Widget _buildListe({
    required String cle,
    required List<Object> elements,
    required String vide,
    required String recherche,
    required DateTime maintenant,
    bool demarrable = false,
  }) {
    if (elements.isEmpty) {
      return _EtatPleinEcran(
        onRefresh: _charger,
        children: [
          Icon(
            recherche.isEmpty ? Icons.event_available : Icons.search_off,
            size: 64,
            color: context.schema.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            recherche.isEmpty ? vide : 'Aucun résultat pour « $recherche »',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: context.schema.onSurfaceVariant),
          ),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: _charger,
      child: ListView.builder(
        key: PageStorageKey(cle), // garde la position de défilement de l'onglet
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        itemCount: elements.length,
        itemBuilder: (context, index) {
          final element = elements[index];
          if (element is! Intervention) return element as Widget;
          final etatSaisie = _services!.saisies.etatDe(element.id);
          return InterventionCard(
            key: ValueKey(element.id),
            intervention: element,
            maintenant: maintenant,
            onTap: () => _ouvrirFiche(element),
            // Une intervention à venir se démarre depuis sa fiche : évite de
            // la lancer un autre jour par un appui involontaire.
            onDemarrer: demarrable &&
                    element.statut == InterventionStatus.aFaire &&
                    etatSaisie != EtatSaisie.enAttente
                ? () => _demarrer(element)
                : null,
            demarrageEnCours: _demarrages.contains(element.id),
            etatSaisie: etatSaisie,
            onItineraire:
                !element.estRealisee && ItineraireService.destination(element) != null
                    ? () => _ouvrirItineraire(element)
                    : null,
          );
        },
      ),
    );
  }

  Widget _buildErreur(String erreur) {
    return _EtatPleinEcran(
      onRefresh: _charger,
      children: [
        Icon(Icons.error_outline, size: 48, color: context.couleurs.danger),
        const SizedBox(height: 16),
        Text(erreur, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _charger,
          icon: const Icon(Icons.refresh),
          label: const Text('Réessayer'),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Petits widgets de l'écran
// -----------------------------------------------------------------------------

/// Titre d'une partie de la liste (« En retard », « Aujourd'hui »).
class _Titre extends StatelessWidget {
  const _Titre(this.texte, {this.retard = false});

  final String texte;
  final bool retard;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        header: true,
        child: Text(
          texte,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: retard ? context.couleurs.danger : context.schema.primary,
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Text(
        texte,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 16, color: context.schema.onSurfaceVariant),
      ),
    );
  }
}

/// Avertissement au-dessus de la liste, avec un bouton.
class _Bandeau extends StatelessWidget {
  const _Bandeau({
    required this.texte,
    required this.couleur,
    required this.action,
    required this.onAction,
    this.enCours = false,
  });

  final String texte;

  /// Couleur du trait ; le fond en est une teinte légère.
  final Color couleur;
  final String action;
  final VoidCallback onAction;

  /// Remplace le bouton par un indicateur.
  final bool enCours;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: CouleursGmao.teinte(couleur),
          border: Border(left: BorderSide(color: couleur, width: 4)),
        ),
        padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
        child: Row(
          children: [
            Expanded(child: Text(texte, style: const TextStyle(fontSize: 14))),
            if (enCours)
              const Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 3, semanticsLabel: 'Envoi'),
                ),
              )
            else
              TextButton(
                onPressed: onAction,
                child: Text(action),
              ),
          ],
        ),
      ),
    );
  }
}

/// Erreur ou liste vide : centré, et « tirer pour rafraîchir » reste possible.
class _EtatPleinEcran extends StatelessWidget {
  const _EtatPleinEcran({required this.onRefresh, required this.children});

  final Future<void> Function() onRefresh;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: LayoutBuilder(
        builder: (context, contraintes) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: contraintes.maxHeight,
              minWidth: contraintes.maxWidth,
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
