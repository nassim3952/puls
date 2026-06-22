import 'package:flutter_riverpod/flutter_riverpod.dart';

const _fallbackOrder = [
  'OUI TOTALEMENT',
  'EN PARTIE',
  'NON',
  'EN ATTENTE',
];

class SplineSelectionNotifier extends Notifier<String> {
  @override
  String build() => 'OUI TOTALEMENT';

  /// Appelé au démarrage avec les labels disponibles dans les données
  void initWithAvailableLabels(List<String> availableLabels) {
    final upper = availableLabels.map((l) => l.toUpperCase()).toList();
    // Si la sélection actuelle existe dans les données, on la garde
    if (upper.contains(state)) return;
    // Sinon on prend le premier disponible selon l'ordre de priorité
    final fallback = _fallbackOrder.firstWhere(
          (l) => upper.contains(l),
      orElse: () => upper.isNotEmpty ? upper.first : 'OUI TOTALEMENT',
    );
    state = fallback;
  }

  void selectSpline(String name) {
    state = name.toUpperCase();
  }
}

final splineSelectionProvider =
NotifierProvider<SplineSelectionNotifier, String>(
      () => SplineSelectionNotifier(),
);