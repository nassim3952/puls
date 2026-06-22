// ── Liste filtrée → dashboard, alertes ───────────────────────────────────────
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:puls/core/provider/historique_filter_controller.dart';

import '../../features/historique/presentation/historique_screen.dart';
import '../models/patient.dart';
import '../models/patient_service.dart';
import 'filter_controller.dart';

/// Filtre local par recherche (nom/IPP en mode patient, verbatims en mode
/// mot-clé). Partagé entre [filteredPatientsProvider] (dashboard) et
/// [historiqueListProvider] (historique) pour éviter de dupliquer la logique
/// de matching à deux endroits.
List<PatientModel> _applySearch(
  List<PatientModel> patients,
  String searchQuery,
  SearchMode searchMode,
) {
  final tokens = searchQuery
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();

  if (tokens.isEmpty) return patients;

  return patients.where((p) {
    if (searchMode == SearchMode.patient) {
      final fullName = '${p.firstName} ${p.lastName}'.toLowerCase();
      final ipp = p.ipp.toLowerCase();
      return tokens.every((t) => fullName.contains(t) || ipp.contains(t));
    } else {
      // Recherche dans les verbatims de TOUTES les visites
      return p.visits.any((v) {
        final s = v.survey;
        if (s == null) return false;
        final corpus =
            '${s.raconteParcours.message} '
                    '${s.momentMarquant.message} '
                    '${s.suggestionsAmelioration.message}'
                .toLowerCase();
        return tokens.every((t) => corpus.contains(t));
      });
    }
  }).toList();
}

final filteredPatientsProvider = FutureProvider<List<PatientModel>>((
  ref,
) async {
  final service = ref.watch(patientServiceProvider);
  final filters = ref.watch(filterProvider);

  // La recherche (texte + mode patient/mot-clé) vit dans historiqueFilterProvider
  // — c'est la seule source pour searchMode, partagée avec la barre de
  // recherche globale (CustomAppBar). On l'applique ici en local (pas envoyée
  // à Supabase) pour les mêmes raisons que dans historiqueListProvider :
  // un fetch réseau par keystroke serait trop lent et instable mid-saisie.
  final searchQuery = ref.watch(
    historiqueFilterProvider.select((f) => f.searchQuery),
  );
  final searchMode = ref.watch(
    historiqueFilterProvider.select((f) => f.searchMode),
  );

  final patients = await service.fetchFilteredPatients(
    service: filters.service,
    type: filters.type,
    exploration: filters.exploration,
    sortie: filters.sortie,
    dateStart: filters.periode?.start,
    dateEnd: filters.periode?.end,
    search: searchQuery.isNotEmpty ? searchQuery : null,
  );
  return patients;
});

// ── Liste historique : filtrée + triée + filtre alerte ───────────────────────
final historiqueListProvider = Provider<AsyncValue<List<PatientModel>>>((ref) {
  final patientsAsync = ref.watch(filteredPatientsProvider);
  final filters = ref.watch(historiqueFilterProvider);

  return patientsAsync.whenData((patients) {
    var result = List<PatientModel>.from(patients);

    // ── Recherche ──────────────────────────────────────────────────────────
    // Déjà appliquée en amont dans filteredPatientsProvider, mais on la
    // réapplique ici via la même fonction pour ne pas dépendre implicitement
    // de l'ordre des providers (sans dupliquer la logique de matching).
    result = _applySearch(result, filters.searchQuery, filters.searchMode);

    // ── Filtre alerte ──────────────────────────────────────────────────────
    if (filters.alertFilter != 'all') {
      result = result.where((p) {
        final v = p.latestVisit;
        if (v == null) return false;
        return switch (filters.alertFilter) {
          'alert' => v.hasAlert,
          'ok' => !v.hasAlert,
          _ => true,
        };
      }).toList();
    }

    // ── Tri ────────────────────────────────────────────────────────────────
    result.sort((a, b) {
      final va = a.latestVisit;
      final vb = b.latestVisit;
      if (va == null || vb == null) return 0;

      final cmp = switch (filters.sortColumn) {
        SortColumn.nom => '${a.lastName} ${a.firstName}'.compareTo(
          '${b.lastName} ${b.firstName}',
        ),
        SortColumn.date => va.date.compareTo(vb.date),
        SortColumn.service => va.service.compareTo(vb.service),
        SortColumn.type => va.visitType.compareTo(vb.visitType),
        SortColumn.score => (va.survey?.qualitePriseEnCharge ?? 0).compareTo(
          vb.survey?.qualitePriseEnCharge ?? 0,
        ),
        SortColumn.none => 0,
      };

      return filters.sortDirection == SortDirection.desc ? -cmp : cmp;
    });

    return result;
  });
});
