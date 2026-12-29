String _deuxChiffres(int n) => n.toString().padLeft(2, '0');

/// « 22/12/2026 »
String formaterJour(DateTime d) =>
    '${_deuxChiffres(d.day)}/${_deuxChiffres(d.month)}/${d.year}';

/// « 22/12/2026 à 08:00 »
String formaterJourHeure(DateTime d) =>
    '${formaterJour(d)} à ${_deuxChiffres(d.hour)}:${_deuxChiffres(d.minute)}';
