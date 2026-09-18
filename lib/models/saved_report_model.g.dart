// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'saved_report_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class SaveReportModelAdapter extends TypeAdapter<SaveReportModel> {
  @override
  final int typeId = 0;

  @override
  SaveReportModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return SaveReportModel(
      name: fields[0] as String?,
      type: fields[1] as String?,
      referenceValues: fields[2] as String?,
      age: fields[3] as int?,
      bloodCells: fields[4] as TotalCellsBlood?,
      observation: fields[7] as String?,
      id: fields[6] as String?,
      findings: (fields[8] as List?)?.cast<ReportImageModel>(),
      aiAnalysis: fields[9] as ReportAiAnalysis?,
    );
  }

  @override
  void write(BinaryWriter writer, SaveReportModel obj) {
    writer
      ..writeByte(10)
      ..writeByte(0)
      ..write(obj.name)
      ..writeByte(1)
      ..write(obj.type)
      ..writeByte(2)
      ..write(obj.referenceValues)
      ..writeByte(3)
      ..write(obj.age)
      ..writeByte(4)
      ..write(obj.bloodCells)
      ..writeByte(5)
      ..write(obj.createdAt)
      ..writeByte(6)
      ..write(obj.id)
      ..writeByte(7)
      ..write(obj.observation)
      ..writeByte(8)
      ..write(obj.findings)
      ..writeByte(9)
      ..write(obj.aiAnalysis);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SaveReportModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
