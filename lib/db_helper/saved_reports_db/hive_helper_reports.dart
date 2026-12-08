import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:wbc_counter/models/blood_cells_model.dart';
import 'package:wbc_counter/models/report_ai_analysis_model.dart';
import 'package:wbc_counter/models/saved_report_model.dart';
import 'package:wbc_counter/pages/home/model/report_image_model.dart';
import 'package:wbc_counter/pages/home/model/total_cells_blood_model.dart';

class HiveHelper {
  static Future<void> init() async {
    await Hive.initFlutter();

    Hive.registerAdapter(SaveReportModelAdapter());
    Hive.registerAdapter(TotalCellsBloodAdapter());
    Hive.registerAdapter(BloodCellModelAdapter());
    Hive.registerAdapter(ReportImageModelAdapter());
    Hive.registerAdapter(PossibleFindingAdapter());
    Hive.registerAdapter(PossibleMisidentificationAdapter());
    Hive.registerAdapter(ReportAiAnalysisAdapter());
  }

  static Future<void> openBox() async {
    await Hive.openBox<SaveReportModel>('reports');
  }

  static Future<void> addReport(SaveReportModel report) async {
    final box = await Hive.openBox<SaveReportModel>('reports');

    const uuid = Uuid();
    bool existingReport =
        box.toMap().values.any((r) => r.id == report.id && report.id != null);
    existingReport
        ? await updateReport(report)
        : await box.add(report.copyWith(id: uuid.v4()));
  }

  static Future<List<SaveReportModel>> getReports() async {
    final box = await Hive.openBox<SaveReportModel>('reports');
    return box.values.toList();
  }

  static Future<void> updateReport(SaveReportModel updatedReport) async {
    final box = await Hive.openBox<SaveReportModel>('reports');
    final existingReport = box
        .toMap()
        .values
        .firstWhere((report) => report.id == updatedReport.id);

    await box.put(existingReport.key, updatedReport);
  }

  static Future<void> deleteReport(String id) async {
    final box = await Hive.openBox<SaveReportModel>('reports');
    final existingReport =
        box.toMap().values.firstWhere((report) => report.id == id);
    await box.delete(existingReport.key);
  }

  static Future<void> deleteAllReports() async {
    await Hive.deleteFromDisk();
  }
}
