import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:signature/signature.dart';

import '../models/cloture_data.dart';
import '../models/ligne_stock.dart';
import '../models/saisie_cloture.dart';
import '../services/api_exception.dart';
import '../services/services.dart';
import '../theme/theme_gmao.dart';
import 'champs_cloture.dart';
import 'message.dart';
import 'section_fiche.dart';

/// Formulaire de clôture : checklist, compte rendu, photos, pièces, signature.
///
/// Vérifie la saisie et demande confirmation ; l'envoi au serveur est fait par
/// la fiche ([onValider], avec l'image de la signature). Tout est écrit au fur
/// et à mesure dans [saisie], et [onModification] la fait enregistrer sur le
/// téléphone : quitter la fiche ou l'application ne perd rien.
class FormulaireCloture extends StatefulWidget {
  const FormulaireCloture({
    super.key,
    required this.saisie,
    required this.onModification,
    required this.onValider,
  });

  final SaisieCloture saisie;
  final VoidCallback onModification;
  final Future<void> Function(Uint8List signaturePng) onValider;

  @override
  State<FormulaireCloture> createState() => _FormulaireClotureState();
}

class _FormulaireClotureState extends State<FormulaireCloture> {
  /// Côté le plus long des photos après compression (choix validé : ~1280 px).
  static const double _taillePhotoMax = 1280;
  static const int _qualitePhoto = 70;
  static const int _longueurCompteRenduMax = 10000;

  final _champCompteRendu = GlobalKey<FormFieldState<String>>();
  final ImagePicker _picker = ImagePicker();
  late final TextEditingController _compteRendu;
  late final SignatureController _signature;
  late final bool _saisieRestauree;

  /// Stock du véhicule, chargé au premier ajout de pièce.
  List<LigneStock>? _stock;
  bool _chargementStock = false;

  /// Vrai du premier appui sur « Clôturer » jusqu'à la fin de l'envoi : un
  /// second appui ne rouvre pas la confirmation.
  bool _soumissionEnCours = false;

  SaisieCloture get _saisie => widget.saisie;

  /// Modifie la saisie, l'affichage et la copie sur le téléphone.
  void _modifier(VoidCallback modification) {
    setState(modification);
    widget.onModification();
  }

  void _surSignature() {
    _saisie.signature = List.of(_signature.points);
    widget.onModification();
  }

  @override
  void initState() {
    super.initState();
    _saisieRestauree = _saisie.etat == EtatSaisie.brouillon && !_saisie.estVide;
    _compteRendu = TextEditingController(text: _saisie.compteRendu)
      ..addListener(() {
        // Appelé aussi quand seul le curseur bouge.
        if (_saisie.compteRendu == _compteRendu.text) return;
        _saisie.compteRendu = _compteRendu.text;
        widget.onModification();
      });
    // Fond blanc à l'export : le PNG est réutilisé tel quel dans le rapport PDF.
    _signature = SignatureController(
      points: List.of(_saisie.signature),
      penStrokeWidth: 3,
      penColor: Colors.black,
      exportBackgroundColor: Colors.white,
      onDrawEnd: _surSignature,
    );
  }

  @override
  void dispose() {
    _compteRendu.dispose();
    _signature.dispose();
    super.dispose();
  }

  void _afficherMessage(String texte, {bool erreur = false, SnackBarAction? action}) {
    if (mounted) afficherMessage(context, texte, erreur: erreur, action: action);
  }

  // ---------------------------------------------------------------------------
  // Photos
  // ---------------------------------------------------------------------------

  Future<void> _ajouterPhoto(ImageSource source) async {
    try {
      final image = await _picker.pickImage(
        source: source,
        maxWidth: _taillePhotoMax,
        maxHeight: _taillePhotoMax,
        imageQuality: _qualitePhoto,
      );
      if (image == null) return; // prise de vue annulée
      final octets = await image.readAsBytes();
      if (!mounted) return;
      // Deux appuis rapides peuvent ouvrir deux sélections.
      if (_saisie.photos.length >= ClotureData.photosMax) {
        _afficherMessage(
          '${ClotureData.photosMax} photos maximum par intervention.',
          erreur: true,
        );
        return;
      }
      _modifier(() => _saisie.photos.add(_saisie.nouvellePhoto(octets, image.name)));
    } catch (_) {
      _afficherMessage(
        "Impossible d'accéder à l'appareil photo ou à la galerie. "
        "Vérifie les autorisations de l'application.",
        erreur: true,
      );
    }
  }

  void _supprimerPhoto(int index) {
    final photo = _saisie.photos[index];
    _modifier(() => _saisie.photos.removeAt(index));
    _afficherMessage(
      'Photo supprimée.',
      action: SnackBarAction(
        label: 'Annuler',
        onPressed: () {
          if (!mounted || _saisie.photos.length >= ClotureData.photosMax) return;
          _modifier(() {
            _saisie.photos.insert(index.clamp(0, _saisie.photos.length), photo);
          });
        },
      ),
    );
  }

  void _agrandirPhoto(int index) {
    final octets = _saisie.photos[index].octets;
    if (octets == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ApercuPhoto(octets: octets, numero: index + 1),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Pièces
  // ---------------------------------------------------------------------------

  Future<void> _ajouterPiece() async {
    final services = ServicesScope.of(context);
    final technicien = services.session.utilisateur;
    if (technicien == null) return;

    if (_stock == null) {
      setState(() => _chargementStock = true);
      try {
        _stock = await services.stock.stockVehicule(technicien.id);
      } on SessionExpireeException {
        return;
      } catch (e) {
        _afficherMessage(messageErreur(e), erreur: true);
        return;
      } finally {
        if (mounted) setState(() => _chargementStock = false);
      }
    }
    if (!mounted) return;

    final dejaChoisies = _saisie.pieces.map((p) => p.pieceId).toSet();
    // Le serveur ne connaît pas encore les pièces des clôtures en attente.
    final aDeduire = <int, int>{};
    for (final attente in services.saisies.enAttente) {
      for (final p in attente.pieces) {
        aDeduire[p.pieceId] = (aDeduire[p.pieceId] ?? 0) + p.quantite;
      }
    }
    final disponibles = [
      for (final l in _stock!)
        if (!dejaChoisies.contains(l.pieceId) && l.quantite > (aDeduire[l.pieceId] ?? 0))
          l.moins(aDeduire[l.pieceId] ?? 0),
    ];
    if (disponibles.isEmpty) {
      _afficherMessage(
        _stock!.isEmpty
            ? 'Aucune pièce dans le stock de ton véhicule.'
            : 'Toutes les pièces disponibles sont déjà dans la liste.',
        erreur: true,
      );
      return;
    }

    final choix = await showModalBottomSheet<LigneStock>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => ChoixPiece(lignes: disponibles),
    );
    if (choix == null || !mounted) return;
    _modifier(() {
      _saisie.pieces.add(PieceConsommee(
        pieceId: choix.pieceId,
        nom: choix.nom,
        reference: choix.reference,
        stockDisponible: choix.quantite,
      ));
    });
  }

  // ---------------------------------------------------------------------------
  // Validation et confirmation
  // ---------------------------------------------------------------------------

  Future<void> _soumettre() async {
    if (_soumissionEnCours) return;
    setState(() => _soumissionEnCours = true);
    try {
      final signature = await _verifierEtConfirmer();
      if (signature != null) await widget.onValider(signature);
    } finally {
      if (mounted) setState(() => _soumissionEnCours = false);
    }
  }

  /// Image de la signature ; null si la saisie est incomplète ou si le
  /// technicien annule.
  Future<Uint8List?> _verifierEtConfirmer() async {
    FocusScope.of(context).unfocus();

    if (!_champCompteRendu.currentState!.validate()) {
      _afficherMessage(_champCompteRendu.currentState!.errorText!, erreur: true);
      // Le champ est loin au-dessus du bouton : on y ramène le technicien.
      await Scrollable.ensureVisible(
        _champCompteRendu.currentContext!,
        alignment: 0.2,
        duration: const Duration(milliseconds: 300),
      );
      return null;
    }
    if (_signature.isEmpty) {
      _afficherMessage('Veuillez faire signer le client pour clôturer.', erreur: true);
      return null;
    }
    final signature = await _signature.toPngBytes();
    if (!mounted) return null;
    if (signature == null || signature.isEmpty) {
      _afficherMessage(
        "Impossible d'enregistrer la signature. Fais signer à nouveau.",
        erreur: true,
      );
      return null;
    }

    if (await _confirmer() != true || !mounted) return null;

    return signature;
  }

  Future<bool?> _confirmer() {
    final faits = _saisie.checklist.where((c) => c.fait).length;
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Clôturer l'intervention ?"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Checklist : $faits / ${_saisie.checklist.length} points faits'),
              Text('Photos : ${_saisie.photos.length}'),
              Text(_saisie.pieces.isEmpty
                  ? 'Pièces consommées : aucune'
                  : 'Pièces consommées :'),
              for (final p in _saisie.pieces) Text('  • ${p.quantite} × ${p.nom}'),
              const SizedBox(height: 12),
              const Text(
                "L'intervention passera au statut « Réalisé » et les pièces "
                'seront retirées du stock de ton véhicule. '
                'Cette action est définitive.',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: CouleursGmao.boutonValider,
            ),
            child: const Text('Clôturer'),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Affichage
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_saisieRestauree) ...[
          const LigneInfo(
            icone: Icons.restore,
            texte: 'Ta saisie précédente a été conservée.',
          ),
          const SizedBox(height: 20),
        ],
        _buildChecklist(),
        const SizedBox(height: 20),
        _buildCompteRendu(),
        const SizedBox(height: 20),
        _buildPhotos(),
        const SizedBox(height: 20),
        _buildPieces(),
        const SizedBox(height: 20),
        _buildSignature(),
        const SizedBox(height: 32),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _soumissionEnCours ? null : _soumettre,
            icon: const Icon(Icons.check_circle),
            label: const Text("Clôturer l'intervention"),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              backgroundColor: CouleursGmao.boutonValider,
            ),
          ),
        ),
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildChecklist() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TitreSection('Tâches à accomplir'),
        CarteFiche(
          child: Column(
            children: [
              for (final item in _saisie.checklist)
                CheckboxListTile(
                  title: Text(
                    item.libelle,
                    style: TextStyle(
                      decoration: item.fait ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  value: item.fait,
                  onChanged: (val) => _modifier(() => item.fait = val ?? false),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompteRendu() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TitreSection('Compte rendu *'),
        TextFormField(
          key: _champCompteRendu,
          controller: _compteRendu,
          // Revalide à chaque frappe : le message d'erreur disparaît dès
          // que le technicien commence à écrire.
          autovalidateMode: AutovalidateMode.onUserInteraction,
          maxLines: 5,
          minLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: "Décris l'intervention, le diagnostic, ce qui a été fait…",
          ),
          validator: (valeur) {
            final texte = valeur?.trim() ?? '';
            if (texte.isEmpty) return 'Le compte rendu est obligatoire.';
            if (texte.length > _longueurCompteRenduMax) {
              return 'Compte rendu trop long (10 000 caractères maximum).';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildPhotos() {
    final photos = _saisie.photos;
    final complet = photos.length >= ClotureData.photosMax;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TitreSection('Photos (${photos.length} / ${ClotureData.photosMax})'),
        Row(
          children: [
            Expanded(
              child: BoutonSecondaire(
                icone: Icons.camera_alt,
                texte: 'Prendre une photo',
                onPressed: complet ? null : () => _ajouterPhoto(ImageSource.camera),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: BoutonSecondaire(
                icone: Icons.photo_library,
                texte: 'Galerie',
                onPressed: complet ? null : () => _ajouterPhoto(ImageSource.gallery),
              ),
            ),
          ],
        ),
        if (photos.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) => VignettePhoto(
                octets: photos[index].octets,
                numero: index + 1,
                onOuvrir: () => _agrandirPhoto(index),
                onSupprimer: () => _supprimerPhoto(index),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPieces() {
    final pieces = _saisie.pieces;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TitreSection('Pièces consommées'),
        if (pieces.isNotEmpty) ...[
          CarteFiche(
            child: Column(
              children: [
                for (final piece in pieces)
                  LignePiece(
                    piece: piece,
                    onMoins: piece.quantite > 1
                        ? () => _modifier(() => piece.quantite--)
                        : null,
                    onPlus: piece.quantite < piece.stockDisponible
                        ? () => _modifier(() => piece.quantite++)
                        : null,
                    onSupprimer: () => _modifier(() => pieces.remove(piece)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        SizedBox(
          width: double.infinity,
          child: BoutonSecondaire(
            icone: Icons.add_shopping_cart,
            texte: 'Ajouter une pièce du véhicule',
            enCours: _chargementStock,
            onPressed: _chargementStock ? null : _ajouterPiece,
          ),
        ),
      ],
    );
  }

  Widget _buildSignature() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: TitreSection('Signature du client *')),
            TextButton.icon(
              onPressed: () {
                _signature.clear();
                _surSignature();
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Effacer'),
              style: TextButton.styleFrom(foregroundColor: context.couleurs.danger),
            ),
          ],
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: context.schema.outline),
              borderRadius: BorderRadius.circular(12),
            ),
            // Toujours noir sur blanc, même en thème sombre : comme dans le PDF.
            child: Semantics(
              label: 'Zone de signature du client',
              child: Signature(
                controller: _signature,
                height: 180,
                backgroundColor: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
