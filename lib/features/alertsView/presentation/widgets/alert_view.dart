import 'package:intl/intl.dart';
import '../../../../core/models/patient.dart';
import '../../../../core/models/visit_model.dart';

// ─── Alert level ──────────────────────────────────────────────────────────────
enum AlertLevel { urgent, warning, info }

// ─── Pondérations du score d'urgence ─────────────────────────────────────────
// urgence = (wScore × S) + (wPolarite × P) + (wAttentes × A) + (wAnciennete × T)
//   S — sévérité du score de satisfaction (1-5)
//   P — proportion de verbatims à polarité négative
//   A — attentes de soins non comblées
//   T — ancienneté de l'alerte non traitée (plafonnée)
const double _wScore      = 0.40;
const double _wPolarite   = 0.25;
const double _wAttentes   = 0.20;
const double _wAnciennete = 0.15;

// Au-delà de ce nombre de jours sans traitement, T atteint son maximum (1.0)
const int _joursPlafond = 7;

// Seuils de mapping urgence → niveau
const double _seuilUrgent  = 0.65;
const double _seuilWarning = 0.35;

// ─── Calcul du score d'urgence pondéré (0 = aucun risque, 1 = critique) ──────
double urgenceScore(VisitModel visit) {
  final survey = visit.survey;

  // S — sévérité du score de satisfaction (5=bon→0 ; 1=mauvais→1)
  final score = survey?.qualitePriseEnCharge ?? 5;
  final s = (5 - score) / 4;

  // P — proportion de verbatims négatifs parmi ceux renseignés
  final polarites = survey == null
      ? <String>[]
      : <String?>[
    survey.raconteParcours.message.isNotEmpty
        ? survey.raconteParcours.polarite
        : null,
    survey.momentMarquant.message.isNotEmpty
        ? survey.momentMarquant.polarite
        : null,
    survey.suggestionsAmelioration.message.isNotEmpty
        ? survey.suggestionsAmelioration.polarite
        : null,
  ].whereType<String>().toList();

  final negatifs = polarites.where((p) => p.toLowerCase() != 'positive').length;
  final p = polarites.isEmpty ? 0.0 : negatifs / polarites.length;

  // A — attentes de soins non comblées
  final attentes = survey?.attentesSoins?.toLowerCase();
  final a = switch (attentes) {
    'non' => 1.0,
    'en partie' => 0.5,
    _ => 0.0, // 'oui totalement' ou non renseigné
  };

  // T — ancienneté de l'alerte tant qu'elle n'a pas de plan d'action
  final jours = DateTime.now().difference(visit.date).inDays;
  final t = visit.actionPlanLabel == null
      ? (jours / _joursPlafond).clamp(0, 1).toDouble()
      : 0.0;

  double urgence = (_wScore * s) +
      (_wPolarite * p) +
      (_wAttentes * a) +
      (_wAnciennete * t);

  // Garde-fou : verbatims 100% négatifs + attentes de soins non comblées
  // → alerte urgente forcée, quel que soit le score.
  if (polarites.isNotEmpty && p == 1.0 && a == 1.0) {
    urgence = 1.0;
  }

  return urgence.clamp(0, 1).toDouble();
}

// ─── Mapping VisitModel → niveau d'alerte ────────────────────────────────────
AlertLevel levelFromVisit(VisitModel visit) {
  final u = urgenceScore(visit);
  if (u >= _seuilUrgent) return AlertLevel.urgent;
  if (u >= _seuilWarning) return AlertLevel.warning;
  return AlertLevel.info;
}

// ─── Vue adaptée depuis PatientModel + VisitModel explicite ──────────────────

class AlertView {
  final PatientModel source;
  final VisitModel visit; // visite concernée — plus de latestVisit implicite

  AlertView(this.source, this.visit);

  String get patientName => '${source.firstName} ${source.lastName}';
  String get patientId => source.ipp;
  String get avatarInitials {
    final f = source.firstName.isNotEmpty ? source.firstName[0] : '';
    final l = source.lastName.isNotEmpty ? source.lastName[0] : '';
    return '$f$l'.toUpperCase();
  }

  AlertLevel get level => levelFromVisit(visit);

  // Score brut d'urgence (0-1) — utile pour debug/tri fin si besoin
  double get urgenceRaw => urgenceScore(visit);

  String get title {
    final score = visit.survey?.qualitePriseEnCharge ?? 0;
    switch (level) {
      case AlertLevel.urgent:
        return 'Satisfaction critique — score $score/5';
      case AlertLevel.warning:
        return 'Satisfaction modérée — score $score/5';
      case AlertLevel.info:
        return 'Suivi post-visite — score $score/5';
    }
  }

  // suggestionsAmelioration = q4
  String get description {
    final msg = visit.survey?.suggestionsAmelioration.message ?? '';
    return msg.isNotEmpty ? msg : 'Aucun commentaire renseigné.';
  }

  String get time => DateFormat('dd/MM/yyyy').format(visit.date);

  // ← CORRIGÉ : utilise le vrai numéro de téléphone du patient
  String? get phone => source.phone;

  String get condition => '${visit.visitType} · ${visit.service}';

  // Score douleur inversé depuis qualitePriseEnCharge : 1 = 8, 5 = 0
  double get painScore {
    final q = visit.survey?.qualitePriseEnCharge ?? 3;
    return ((6 - q) * 2).clamp(0, 10).toDouble();
  }

  String get lastVisit => DateFormat('dd/MM/yyyy').format(visit.date);
}