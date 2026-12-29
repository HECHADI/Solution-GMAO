import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/cloture_data.dart';
import '../models/ligne_stock.dart';
import '../theme/theme_gmao.dart';

class BoutonSecondaire extends StatelessWidget {
  const BoutonSecondaire({
    super.key,
    required this.icone,
    required this.texte,
    required this.onPressed,
    this.enCours = false,
  });

  final IconData icone;
  final String texte;
  final VoidCallback? onPressed;
  final bool enCours;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: enCours
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(icone),
      label: Text(texte, textAlign: TextAlign.center),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class VignettePhoto extends StatelessWidget {
  const VignettePhoto({
    super.key,
    required this.octets,
    required this.numero,
    required this.onOuvrir,
    required this.onSupprimer,
  });

  /// null si la photo n'a pas pu être relue du téléphone.
  final Uint8List? octets;
  final int numero;
  final VoidCallback onOuvrir;
  final VoidCallback onSupprimer;

  @override
  Widget build(BuildContext context) {
    final image = octets;
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Semantics(
            button: true,
            child: InkWell(
              onTap: image == null ? null : onOuvrir,
              child: image == null
                  ? Container(
                      width: 112,
                      height: 112,
                      color: context.schema.surfaceContainerHighest,
                      child: Icon(Icons.broken_image, semanticLabel: 'Photo $numero illisible'),
                    )
                  : Image.memory(
                      image,
                      width: 112,
                      height: 112,
                      fit: BoxFit.cover,
                      semanticLabel: 'Agrandir la photo $numero',
                      gaplessPlayback: true,
                    ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: IconButton(
            tooltip: 'Supprimer la photo $numero',
            onPressed: onSupprimer,
            icon: const CircleAvatar(
              radius: 14,
              backgroundColor: Colors.black54,
              child: Icon(Icons.close, size: 18, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}

/// Photo en plein écran, avec zoom.
class ApercuPhoto extends StatelessWidget {
  const ApercuPhoto({super.key, required this.octets, required this.numero});

  final Uint8List octets;
  final int numero;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text('Photo $numero'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: InteractiveViewer(
          maxScale: 5,
          child: Center(
            child: Image.memory(octets, semanticLabel: 'Photo $numero'),
          ),
        ),
      ),
    );
  }
}

class LignePiece extends StatelessWidget {
  const LignePiece({
    super.key,
    required this.piece,
    required this.onMoins,
    required this.onPlus,
    required this.onSupprimer,
  });

  final PieceConsommee piece;
  final VoidCallback? onMoins;
  final VoidCallback? onPlus;
  final VoidCallback onSupprimer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(piece.nom, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                Text(
                  '${piece.reference} · ${piece.stockDisponible} en stock',
                  style: TextStyle(fontSize: 14, color: context.schema.onSurfaceVariant),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Retirer une unité',
            onPressed: onMoins,
            icon: const Icon(Icons.remove_circle_outline),
            iconSize: 28,
          ),
          Semantics(
            label: 'Quantité',
            child: Text(
              '${piece.quantite}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            tooltip: 'Ajouter une unité',
            onPressed: onPlus,
            icon: const Icon(Icons.add_circle_outline),
            iconSize: 28,
          ),
          IconButton(
            tooltip: 'Retirer ${piece.nom} de la liste',
            onPressed: onSupprimer,
            icon: Icon(Icons.delete_outline, color: context.couleurs.danger),
          ),
        ],
      ),
    );
  }
}

/// Liste des pièces disponibles dans le véhicule, avec recherche.
class ChoixPiece extends StatefulWidget {
  const ChoixPiece({super.key, required this.lignes});

  final List<LigneStock> lignes;

  @override
  State<ChoixPiece> createState() => _ChoixPieceState();
}

class _ChoixPieceState extends State<ChoixPiece> {
  String _filtre = '';

  @override
  Widget build(BuildContext context) {
    final filtre = _filtre.trim().toLowerCase();
    final lignes = filtre.isEmpty
        ? widget.lignes
        : widget.lignes
            .where((l) =>
                l.nom.toLowerCase().contains(filtre) ||
                l.reference.toLowerCase().contains(filtre))
            .toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.75,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Stock de mon véhicule',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Rechercher (nom ou référence)',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() => _filtre = v),
                ),
              ),
              Flexible(
                child: lignes.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Aucune pièce ne correspond.'),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: lignes.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final l = lignes[index];
                          return ListTile(
                            minVerticalPadding: 12,
                            title: Text(l.nom),
                            subtitle: Text(l.reference),
                            trailing: Text(
                              '${l.quantite} en stock',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: l.critique ? context.couleurs.enCours : null,
                              ),
                            ),
                            onTap: () => Navigator.pop(context, l),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
