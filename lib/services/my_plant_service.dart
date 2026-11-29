import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/garden_profile.dart';
import '../models/plant.dart';
import '../models/saved_plant.dart';
import 'compatibility_evaluator.dart';
import 'plant_service.dart';

class MyPlantService {
  MyPlantService._();
  static final MyPlantService instance = MyPlantService._();

  String get _uid {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('لا يوجد مستخدم مسجل الدخول حالياً');
    }
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> get _savedPlants =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(_uid)
          .collection('savedPlants');

  Future<bool> isAlreadySaved(Plant plant) async {
    final snapshot = await _savedPlants
        .where('plantId', isEqualTo: plant.id)
        .limit(1)
        .get();
    return snapshot.docs.isNotEmpty;
  }

  Future<bool> addPlant(Plant plant) async {
    if (await isAlreadySaved(plant)) return false;

    final saved = SavedPlant(
      savedPlantId: '',
      plantId: plant.id,
      addedAt: DateTime.now(),
    );
    await _savedPlants.add(saved.toMap());
    return true;
  }

  Future<List<Plant>> getMyPlants() async {
    final snapshot =
        await _savedPlants.orderBy('addedAt', descending: true).get();
    final allPlants = await PlantService.instance.loadPlants();

    final result = <Plant>[];
    for (final doc in snapshot.docs) {
      final saved = SavedPlant.fromMap(doc.id, doc.data());
      for (final plant in allPlants) {
        if (plant.id == saved.plantId) {
          result.add(plant);
          break;
        }
      }
    }
    return result;
  }

  Future<void> removePlant(Plant plant) async {
    final snapshot =
        await _savedPlants.where('plantId', isEqualTo: plant.id).get();
    for (final doc in snapshot.docs) {
      await doc.reference.delete();
    }
  }

  /// Uses the shared garden compatibility rules. Missing plant information
  /// is not presented as a confirmed mismatch. Climate caution is separate.
  List<String> unsuitableReasons(Plant plant, GardenProfile garden) {
    final reasons = <String>[];

    if (CompatibilityEvaluator.exceedsAvailableSpace(plant, garden)) {
      reasons.add('انتشار النبات عند النضج يتجاوز مساحة الزراعة المتاحة');
    }

    if (CompatibilityEvaluator.hasKnownValue(plant.wateringRequirement) &&
        !CompatibilityEvaluator.wateringCompatibility(plant, garden)) {
      reasons.add('متطلبات الري لا تتوافق مع مستوى الري المفضل لحديقتك');
    }

    if (CompatibilityEvaluator.hasKnownValue(plant.lightRequirement) &&
        !CompatibilityEvaluator.sunlightCompatibility(plant, garden)) {
      reasons.add('احتياجات الإضاءة لا تتوافق مع اتجاه واجهة حديقتك');
    }

    if (CompatibilityEvaluator.hasKnownValue(plant.careLevel) &&
        !CompatibilityEvaluator.careCompatibility(plant, garden)) {
      reasons.add('متطلبات العناية لا تتوافق مع مستوى العناية المفضل لحديقتك');
    }

    return reasons;
  }

  /// A general climate caution, separate from garden-specific compatibility.
  bool isClimateSensitive(Plant plant) {
    return CompatibilityEvaluator.isClimateSensitive(plant);
  }
}
