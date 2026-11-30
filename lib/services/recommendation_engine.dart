import '../models/garden_profile.dart';
import '../models/plant.dart';
import 'compatibility_evaluator.dart';
import 'garden_service.dart';
import 'plant_service.dart';

class PlantRecommendation {
  final Plant plant;
  final double score;
  final List<String> matchedFactors;

  const PlantRecommendation({
    required this.plant,
    required this.score,
    this.matchedFactors = const [],
  });
}

class RecommendationResults {
  final List<PlantRecommendation> tolerantPlants;
  final List<PlantRecommendation> sensitivePlants;

  const RecommendationResults({
    required this.tolerantPlants,
    required this.sensitivePlants,
  });
}

class RecommendationEngine {
  RecommendationEngine._();

  static final RecommendationEngine instance = RecommendationEngine._();

  Future<RecommendationResults> getRecommendations() async {
    final GardenProfile? garden = await GardenService.instance.getGarden();

    if (garden == null) {
      throw Exception('لم يتم العثور على بيانات الحديقة.');
    }

    final List<Plant> plants = await PlantService.instance.loadPlants();
    final List<PlantRecommendation> tolerant = [];
    final List<PlantRecommendation> sensitive = [];

    for (final Plant plant in plants) {
      // Apply the shared space constraint.
      if (CompatibilityEvaluator.exceedsAvailableSpace(plant, garden)) {
        continue;
      }

      // Apply the same compatibility rules used by MyPlantService.
      final wateringCompatibility =
          CompatibilityEvaluator.wateringCompatibility(plant, garden);
      final sunlightCompatibility =
          CompatibilityEvaluator.sunlightCompatibility(plant, garden);
      final careCompatibility =
          CompatibilityEvaluator.careCompatibility(plant, garden);

      // All three factors have equal weight. Missing data earns no match.
      final double score = ((
        (wateringCompatibility ? 1 : 0) +
        (sunlightCompatibility ? 1 : 0) +
        (careCompatibility ? 1 : 0)
      ) / 3) * 100;

      if (score <= 0) {
        continue;
      }

      final matchedFactors = <String>[
        if (wateringCompatibility) 'الري',
        if (sunlightCompatibility) 'الإضاءة',
        if (careCompatibility) 'العناية',
      ];

      final recommendation = PlantRecommendation(
        plant: plant,
        score: score,
        matchedFactors: matchedFactors,
      );

      // Climate tolerance is a separate grouping criterion.
      if (CompatibilityEvaluator.isClimateTolerant(plant)) {
        tolerant.add(recommendation);
      } else if (CompatibilityEvaluator.isClimateSensitive(plant)) {
        sensitive.add(recommendation);
      }
    }

    tolerant.sort((a, b) => b.score.compareTo(a.score));
    sensitive.sort((a, b) => b.score.compareTo(a.score));

    return RecommendationResults(
      tolerantPlants: tolerant,
      sensitivePlants: sensitive,
    );
  }
}
