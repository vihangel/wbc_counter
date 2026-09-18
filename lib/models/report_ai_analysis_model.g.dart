// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'report_ai_analysis_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class PossibleFindingAdapter extends TypeAdapter<PossibleFinding> {
  @override
  final int typeId = 4;

  @override
  PossibleFinding read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return PossibleFinding(
      finding: fields[0] as String,
      explanation: fields[1] as String,
    );
  }

  @override
  void write(BinaryWriter writer, PossibleFinding obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.finding)
      ..writeByte(1)
      ..write(obj.explanation);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PossibleFindingAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class PossibleMisidentificationAdapter
    extends TypeAdapter<PossibleMisidentification> {
  @override
  final int typeId = 5;

  @override
  PossibleMisidentification read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return PossibleMisidentification(
      cellA: fields[0] as String,
      cellB: fields[1] as String,
      reason: fields[2] as String,
    );
  }

  @override
  void write(BinaryWriter writer, PossibleMisidentification obj) {
    writer
      ..writeByte(3)
      ..writeByte(0)
      ..write(obj.cellA)
      ..writeByte(1)
      ..write(obj.cellB)
      ..writeByte(2)
      ..write(obj.reason);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PossibleMisidentificationAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class ReportAiAnalysisAdapter extends TypeAdapter<ReportAiAnalysis> {
  @override
  final int typeId = 6;

  @override
  ReportAiAnalysis read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ReportAiAnalysis(
      summary: fields[0] as String,
      possibleFindings: (fields[1] as List).cast<PossibleFinding>(),
      possibleMisidentifications:
          (fields[2] as List).cast<PossibleMisidentification>(),
    );
  }

  @override
  void write(BinaryWriter writer, ReportAiAnalysis obj) {
    writer
      ..writeByte(3)
      ..writeByte(0)
      ..write(obj.summary)
      ..writeByte(1)
      ..write(obj.possibleFindings)
      ..writeByte(2)
      ..write(obj.possibleMisidentifications);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReportAiAnalysisAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
