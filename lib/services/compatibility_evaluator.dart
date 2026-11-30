import '../models/garden_profile.dart';
import '../models/plant.dart';

/// Shared garden compatibility rules used by RecommendationEngine and
/// MyPlantService. Missing data is handled by each caller according to its role.
class CompatibilityEvaluator {
  CompatibilityEvaluator._();

  static bool wateringCompatibility(Plant plant, GardenProfile garden) {
    return _sameCategory(
      plant.wateringRequirement,
      garden.wateringLevel.name,
      low: const [
        'low', 'low watering', 'low water', 'منخفض', 'قليل', 'قليلة'
      ],
      medium: const [
        'medium', 'moderate', 'moderate watering', 'متوسط', 'متوسطة'
      ],
      high: const [
        'high', 'high watering', 'high water', 'مرتفع', 'عالي', 'عالية'
      ],
    );
  }

  static bool sunlightCompatibility(Plant plant, GardenProfile garden) {
    final expectedLight = switch (garden.facadeDirection) {
      FacadeDirection.north => 'shade',
      FacadeDirection.south || FacadeDirection.west => 'fullsun',
      FacadeDirection.east => 'partialsun',
    };

    return _normalizeLight(plant.lightRequirement) == expectedLight;
  }

  static bool careCompatibility(Plant plant, GardenProfile garden) {
    return _sameCategory(
      plant.careLevel,
      garden.careLevel.name,
      low: const [
        'low', 'easy', 'low maintenance', 'قليل', 'قليلة'
      ],
      medium: const [
        'medium', 'moderate', 'متوسط', 'متوسطة'
      ],
      high: const [
        'high', 'difficult', 'high maintenance', 'مرتفع', 'عالية'
      ],
    );
  }

  /// True only if the maximum mature spread exceeds
  /// the smaller garden dimension.
  static bool exceedsAvailableSpace(Plant plant, GardenProfile garden) {
    final availableSpace = garden.lengthMeters < garden.widthMeters
        ? garden.lengthMeters
        : garden.widthMeters;

    final spread = _parseNumber(plant.matureSpread);

    return spread != null && spread > availableSpace;
  }

  /// Missing values are not treated as confirmed mismatches in My Plants.
  static bool hasKnownValue(String value) {
    final normalized = _normalize(value);

    return normalized.isNotEmpty &&
        !const {
          'na',
          'null',
          'unknown',
          'notavailable',
          'غيرمتوفر'
        }.contains(normalized);
  }

  static bool isClimateTolerant(Plant plant) {
    final value = _normalize(plant.climateToleranceClass ?? '');

    return value == 'tolerant' ||
        value == 'resistant' ||
        value == 'مقاوم' ||
        value == 'مقاومة';
  }

  static bool isClimateSensitive(Plant plant) {
    final value = _normalize(plant.climateToleranceClass ?? '');

    return value == 'sensitive' ||
        value == 'غيرمقاوم' ||
        value == 'حساس' ||
        value == 'حساسة';
  }

  static bool _sameCategory(
    String first,
    String second, {
    required List<String> low,
    required List<String> medium,
    required List<String> high,
  }) {
    String? category(String value) {
      final normalized = _normalize(value);

      if (low.any((v) => _normalize(v) == normalized)) return 'low';
      if (medium.any((v) => _normalize(v) == normalized)) return 'medium';
      if (high.any((v) => _normalize(v) == normalized)) return 'high';

      return null;
    }

    final firstCategory = category(first);

    return firstCategory != null && firstCategory == category(second);
  }

  static String _normalizeLight(String value) {
    final light = _normalize(value);

    if (const [
      'shade',
      'fullshade',
      'ظل',
      'ظليل'
    ].contains(light)) {
      return 'shade';
    }

    if (const [
      'partialsun',
      'partialshade',
      'partialsunlight',
      'شمسجزئية',
      'ظلجزئي',
    ].contains(light)) {
      return 'partialsun';
    }

    if (const [
      'fullsun',
      'directsun',
      'fullsunlight',
      'شمس',
      'شمسكاملة',
    ].contains(light)) {
      return 'fullsun';
    }

    return light;
  }

  static String _normalize(String value) => value
      .trim()
      .toLowerCase()
      .replaceAll('_', '')
      .replaceAll('-', '')
      .replaceAll(' ', '')
      .replaceAll('/', '');

  /// Returns the maximum mature spread in meters.
  /// If a range is provided, its upper bound is used.
  /// Missing or invalid values are treated as unknown.
  static double? _parseNumber(String? value) {
    if (value == null || value.trim().isEmpty) return null;

    final matches = RegExp(r'\d+(?:\.\d+)?').allMatches(value);

    final numbers = matches
        .map((match) => double.tryParse(match.group(0)!))
        .whereType<double>()
        .where((number) => number > 0)
        .toList();

    if (numbers.isEmpty) return null;

    return numbers.reduce((a, b) => a > b ? a : b);
  }
}
