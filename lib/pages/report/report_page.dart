import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:pie_chart/pie_chart.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wbc_counter/bloc/cell_count/cell_count_bloc.dart';
import 'package:wbc_counter/bloc/local_reports/local_reports_bloc.dart';
import 'package:wbc_counter/generated/l10n.dart';
import 'package:wbc_counter/models/blood_cells_model.dart';
import 'package:wbc_counter/models/report_ai_analysis_model.dart';
import 'package:wbc_counter/models/saved_report_model.dart';
import 'package:wbc_counter/pages/home/home_page.dart';
import 'package:wbc_counter/pages/home/model/total_cells_blood_model.dart';
import 'package:wbc_counter/pages/home/widget/add_report_informations_widget.dart';
import 'package:wbc_counter/pages/local_reports/local_reports_page.dart';
import 'package:wbc_counter/pages/report/widget/report_ai_analysis_widget.dart';
import 'package:wbc_counter/pages/subscription/paywall_page.dart';
import 'package:wbc_counter/repositories/report_analysis_repository.dart';

class ReportPage extends StatefulWidget {
  final SaveReportModel report;
  final bool isReadOnly;

  const ReportPage({super.key, required this.report, this.isReadOnly = false});

  @override
  ReportPageState createState() => ReportPageState();
}

class ReportPageState extends State<ReportPage> {
  late final TextEditingController _nameController =
      TextEditingController(text: widget.report.name);
  late final TextEditingController _ageController =
      TextEditingController(text: '${widget.report.age ?? 0}');
  late final TextEditingController _observationController =
      TextEditingController(text: widget.report.observation);

  late bool isReadOnly = widget.isReadOnly;

  final _reportAnalysisRepository = ReportAnalysisRepository();
  ReportAiAnalysis? _aiAnalysis;
  bool _isAnalyzing = false;
  String? _aiAnalysisError;

  @override
  void initState() {
    super.initState();
    _aiAnalysis = widget.report.aiAnalysis;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _observationController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    int totalQuantity = widget.report.bloodCells?.totalWbcCount ?? 0;

    final titles = TotalCellsBlood.localizedTitles(S.of(context));
    final chartPercentages = <String, double>{};
    widget.report.bloodCells?.countCells.forEach((BloodCellModel cell) {
      final percentage = (cell.quantity / totalQuantity) * 100;
      final label = titles[cell.name] ?? cell.title;
      chartPercentages.update(
        label,
        (previous) => previous + (percentage.isNaN ? 0 : percentage),
        ifAbsent: () => percentage.isNaN ? 0 : percentage,
      );
    });

    return PopScope(
      onPopInvokedWithResult: (value, result) async {
        context.read<LocalReportsBloc>().add(ListLocalReportEvent());
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(S.of(context).report),
          actions: [
            if (isReadOnly)
              IconButton(
                onPressed: _editReport,
                icon: const Icon(Icons.edit),
              ),
          ],
        ),
        body: BlocConsumer<CellCountBloc, CellCountState>(
          listener: (context, state) {
            if (state is CellCountSavedState) {
              showDialog(
                context: context,
                builder: (BuildContext context) {
                  return AlertDialog(
                    title: Text(S.of(context).reportSaved),
                    content: Text(S.of(context).msg_agreeing),
                    actions: [
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).pushAndRemoveUntil(
                              MaterialPageRoute(
                                  builder: (context) => const HomePage()),
                              (route) => false);
                        },
                        child: Text(S.of(context).close),
                      ),
                      TextButton(
                        onPressed: () async {
                          Navigator.of(context).pop();
                          await Navigator.of(context).pushReplacement(
                            MaterialPageRoute(
                                builder: (context) => const LocalReportPage()),
                          );
                        },
                        child: Text(S.of(context).seeReports),
                      ),
                    ],
                  );
                },
              );
            }
          },
          builder: (context, state) {
            if (state is CellCountLoadingState) {
              return const Center(child: CircularProgressIndicator());
            }
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        S.of(context).explainCount,
                        style: TextStyle(
                          color: Colors.red.shade400,
                          fontSize: 10,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                vertical: 4, horizontal: 8),
                            child: Text(
                              S.of(context).patientName,
                            ),
                          ),
                          TextFormField(
                            controller: _nameController,
                            readOnly: isReadOnly,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16.0),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                vertical: 4, horizontal: 8),
                            child: Text(
                              S.of(context).patientAge,
                            ),
                          ),
                          TextFormField(
                            controller: _ageController,
                            readOnly: isReadOnly,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16.0),

                      Text(
                        '${S.of(context).total}: $totalQuantity',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 16.0),
                      // Display the chart
                      PieChart(
                        legendOptions: const LegendOptions(
                          showLegendsInRow: true,
                          legendPosition: LegendPosition.bottom,
                          showLegends: true,
                          legendTextStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.normal,
                          ),
                        ),
                        dataMap: chartPercentages,
                        colorList: const [
                          Colors.deepPurple,
                          Color.fromARGB(255, 58, 137, 183),
                          Color.fromARGB(255, 58, 183, 106),
                          Color.fromARGB(255, 150, 183, 58),
                          Color.fromARGB(255, 183, 133, 58),
                          Color.fromARGB(255, 183, 58, 58),
                          Color.fromARGB(255, 183, 58, 131),
                          Color.fromARGB(255, 143, 58, 183),
                          Color.fromARGB(255, 58, 137, 183),
                          Color.fromARGB(255, 204, 229, 255),
                          Color.fromARGB(255, 204, 255, 204),
                          Color.fromARGB(255, 255, 230, 204),
                          Color.fromARGB(255, 255, 204, 204),
                          Color.fromARGB(255, 255, 204, 255),
                          Color.fromARGB(255, 229, 204, 255),
                        ],
                      ),
                      const SizedBox(height: 16.0),
                      // Display the report table
                      DataTable(
                        columnSpacing: 16.0,
                        columns: [
                          DataColumn(label: Text(S.of(context).type)),
                          DataColumn(label: Text(S.of(context).quantity)),
                          const DataColumn(label: Text('%')),
                        ],
                        rows: generateDataRows(
                            widget.report.bloodCells!, context),
                      ),
                      const SizedBox(height: 16.0),
                      if (_aiAnalysis != null)
                        ReportAiAnalysisWidget(analysis: _aiAnalysis!)
                      else
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _isAnalyzing ? null : _analyzeWithAi,
                            icon: _isAnalyzing
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : const Icon(Icons.auto_awesome),
                            label: Text(_isAnalyzing
                                ? S.of(context).analyzing
                                : S.of(context).analyzeWithAi),
                          ),
                        ),
                      if (_aiAnalysisError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(_aiAnalysisError!,
                              style: const TextStyle(color: Colors.red)),
                        ),
                      const SizedBox(height: 32.0),

                      TextFormField(
                        controller: _observationController,
                        keyboardType: TextInputType.multiline,
                        decoration: InputDecoration(
                            labelText: S.of(context).observation),
                        textInputAction: TextInputAction.newline,
                        maxLines: null,
                        readOnly: isReadOnly,
                      ),
                      if (widget.report.findings?.isNotEmpty ?? false)
                        AddReportInformations(
                          onlyShow: true,
                          images: widget.report.findings!,
                        ),

                      const SizedBox(height: 32.0),
                      if (!isReadOnly) ...[
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _saveReport,
                            child: Text(
                              S.of(context).save,
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        ),
                      ],

                      TextButton(
                        onPressed: () {
                          String reportText =
                              '${S.of(context).total}: $totalQuantity\n\n';
                          for (var entry
                              in widget.report.bloodCells!.allCells) {
                            final percent = totalQuantity == 0
                                ? 0.0
                                : entry.quantity * 100 / totalQuantity;
                            reportText +=
                                '${titles[entry.name] ?? entry.title}: ${entry.quantity} (${_formatPercent(context, percent)})\n';
                          }
                          SharePlus.instance.share(
                            ShareParams(text: reportText),
                          );
                        },
                        child: Text(
                          S.of(context).shareReport,
                        ),
                      ),
                      if (isReadOnly) ...[
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red[400]),
                            onPressed: _deleteReport,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.delete, color: Colors.white),
                                const SizedBox(width: 8.0),
                                Text(
                                  S.of(context).delete,
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  String _formatPercent(BuildContext context, double percent) =>
      NumberFormat.decimalPercentPattern(
        locale: Localizations.localeOf(context).toLanguageTag(),
        decimalDigits: 2,
      ).format(percent / 100);

  List<DataRow> generateDataRows(TotalCellsBlood report, BuildContext context) {
    final titles = TotalCellsBlood.localizedTitles(S.of(context));
    final allCells = report.allCells;
    final int totalQuantity = report.totalWbcCount;

    return allCells.map((BloodCellModel cell) {
      double percentage = (cell.quantity / totalQuantity) * 100;
      percentage = percentage.isNaN ? 0 : percentage;
      return DataRow(
        cells: [
          DataCell(Text(titles[cell.name] ?? cell.title)),
          DataCell(Text('${cell.quantity}')),
          DataCell(Text(_formatPercent(context, percentage))),
        ],
      );
    }).toList();
  }

  void _saveReport() async {
    final String name = _nameController.text;
    final int age = int.tryParse(_ageController.text) ?? 0;
    final String observation = _observationController.text;

    // Create a SaveReportModel instance with patient data and report data
    final SaveReportModel report = widget.report.copyWith(
      name: name,
      age: age,
      observation: observation,
      bloodCells: widget.report.bloodCells,
      aiAnalysis: _aiAnalysis,
    );

    context.read<CellCountBloc>().add(CellCountSaveEvent(report: report));
  }

  Future<void> _analyzeWithAi() async {
    final languageCode = Localizations.localeOf(context).toLanguageTag();
    final send = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(S.of(context).sendReportTitle),
        content: Text(S.of(context).sendReportDisclosure),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(S.of(context).sendToAi),
          ),
        ],
      ),
    );
    if (send != true || !mounted) return;

    setState(() {
      _isAnalyzing = true;
      _aiAnalysisError = null;
    });

    try {
      final cells = widget.report.bloodCells!;
      final titles = TotalCellsBlood.localizedTitles(S.of(context));
      final analysis = await _reportAnalysisRepository.analyze(
        reportText: cells.allCells
            .map((cell) =>
                '${titles[cell.name] ?? cell.title}: ${cell.quantity}')
            .join('\n'),
        totalWbcCount: widget.report.bloodCells!.totalWbcCount,
        patientAge: int.tryParse(_ageController.text),
        languageCode: languageCode,
      );
      if (mounted) setState(() => _aiAnalysis = analysis);
    } on InsufficientReportCredits {
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => const PaywallPage()),
      );
    } catch (e) {
      debugPrint(e.toString());
      if (mounted) {
        setState(() => _aiAnalysisError = S.of(context).aiAnalysisFailed);
      }
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  void _deleteReport() async {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return BlocConsumer<CellCountBloc, CellCountState>(
          listener: (context, state) {
            if (state is CellCountDeletedState) {
              Navigator.of(context).pop();
              Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const HomePage()),
                  (route) => false);

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(S.of(context).msg_reportDeleted),
                ),
              );
            }
          },
          builder: (context, state) {
            return AlertDialog(
              title: Text(S.of(context).deleteReport),
              content: Text(S.of(context).confirmDeleteReport),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: Text(S.of(context).cancel),
                ),
                TextButton(
                  onPressed: () {
                    context
                        .read<CellCountBloc>()
                        .add(CellCountDeleteEvent(id: widget.report.id!));
                  },
                  child: Text(S.of(context).delete),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ignore: unused_element
  Future<void> _checkSaveReport() async {
    await showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(S.of(context).beforeLeaving),
            content: Text(S.of(context).saveReportQuestion),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                },
                child: Text(S.of(context).no),
              ),
              TextButton(
                onPressed: () {
                  _saveReport();
                },
                child: Text(S.of(context).yes),
              ),
            ],
          );
        });
  }

  void _editReport() async {
    isReadOnly = false;
    setState(() {});
  }
}
