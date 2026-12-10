import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../controllers/account_controller.dart';
import '../core/app_strings.dart';
import '../core/statement_share_native.dart'
    if (dart.library.js_interop) '../core/statement_share_web.dart';
import '../models/statement_format.dart';
import 'widgets/error_banner.dart';

typedef StatementShareHandler = Future<String?> Function(
  Uint8List bytes, {
  required String filename,
  required String mimeType,
  required Rect? origin,
});

class StatementExportView extends StatefulWidget {
  const StatementExportView({
    super.key,
    required this.controller,
    required this.accountId,
    this.shareHandler = shareStatement,
  });

  final AccountController controller;
  final String accountId;
  final StatementShareHandler shareHandler;

  @override
  State<StatementExportView> createState() => _StatementExportViewState();
}

enum _ExportError { prepare, share }

class _StatementExportViewState extends State<StatementExportView> {
  StatementFormat _format = StatementFormat.csv;
  DateTimeRange? _range;
  Uint8List? _bytes;
  String? _preview;
  _ExportError? _error;
  bool _busy = false;
  int _operation = 0;

  @override
  void didUpdateWidget(StatementExportView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.accountId != widget.accountId ||
        oldWidget.controller != widget.controller) {
      _operation++;
      _busy = false;
      _clearExport();
    }
  }

  void _clearExport() {
    _bytes = null;
    _preview = null;
    _error = null;
  }

  Future<void> _chooseDateRange() async {
    final operation = _operation;
    final strings = AppStrings.of(context);
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      initialDateRange: _range,
      helpText: strings.text('Choose date range'),
    );
    if (!mounted ||
        operation != _operation ||
        range == null ||
        range == _range) {
      return;
    }
    setState(() {
      _range = range;
      _clearExport();
    });
  }

  Future<void> _prepare() async {
    final operation = ++_operation;
    final format = _format;
    final range = _range;
    DateTime? endDate;
    if (range != null) {
      // The API's end bound is inclusive. Use the last instant of the local
      // calendar day, not midnight at the start of that day.
      final end = range.end;
      endDate = DateTime(
        end.year,
        end.month,
        end.day + 1,
      ).subtract(const Duration(microseconds: 1));
    }
    setState(() {
      _busy = true;
      _clearExport();
    });
    try {
      final bytes = await widget.controller.exportStatementBytes(
        widget.accountId,
        format: format,
        startDate: range?.start,
        endDate: endDate,
      );
      if (!mounted || operation != _operation) return;
      final preview = format == StatementFormat.pdf ? null : utf8.decode(bytes);
      setState(() {
        _bytes = bytes;
        _preview = preview;
      });
    } catch (_) {
      if (mounted && operation == _operation) {
        setState(() => _error = _ExportError.prepare);
      }
    } finally {
      if (mounted && operation == _operation) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _share(BuildContext buttonContext) async {
    final bytes = _bytes;
    if (_busy || bytes == null) return;
    final operation = ++_operation;
    final format = _format;
    final box = buttonContext.findRenderObject();
    final origin = box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final date = DateTime.now()
          .toIso8601String()
          .substring(0, 10)
          .replaceAll('-', '');
      final savedPath = await widget.shareHandler(
        bytes,
        filename: 'statement_$date.${format.name}',
        mimeType: format.mimeType,
        origin: origin,
      );
      if (mounted && operation == _operation && savedPath != null) {
        final label = AppStrings.of(context).text('Statement saved to {path}.');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(label.replaceFirst('{path}', savedPath))),
        );
      }
    } catch (_) {
      if (mounted && operation == _operation) {
        setState(() => _error = _ExportError.share);
      }
    } finally {
      if (mounted && operation == _operation) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final dates = MaterialLocalizations.of(context);
    final range = _range;
    final preview = _preview;
    final dateLabel = range == null
        ? strings.text('All dates')
        : '${dates.formatMediumDate(range.start)} – ${dates.formatMediumDate(range.end)}';
    final error = switch (_error) {
      _ExportError.prepare => strings.text(
        'Unable to prepare the statement. Please try again.',
      ),
      _ExportError.share => strings.text(
        'Unable to save or share the statement. Please try again.',
      ),
      null => null,
    };

    return Scaffold(
      appBar: AppBar(title: Text(strings.text('Export statement'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    strings.text('Date range'),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(dateLabel),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _chooseDateRange,
                    icon: const Icon(Icons.date_range_outlined),
                    label: Text(strings.text('Choose date range')),
                  ),
                  if (range != null)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _range = null;
                              _clearExport();
                            }),
                      child: Text(strings.text('Clear date range')),
                    ),
                  const SizedBox(height: 20),
                  Text(
                    strings.text('File format'),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final format in StatementFormat.values)
                        ChoiceChip(
                          label: Text(format.name.toUpperCase()),
                          selected: format == _format,
                          onSelected: _busy
                              ? null
                              : (selected) {
                                  if (!selected) return;
                                  setState(() {
                                    _format = format;
                                    _clearExport();
                                  });
                                },
                        ),
                    ],
                  ),
                  if (_format == StatementFormat.pdf) ...[
                    const SizedBox(height: 12),
                    Text(strings.text('Open the saved PDF in a PDF viewer.')),
                    const SizedBox(height: 4),
                    Text(
                      strings.text(
                        'PDF can omit transactions in long statements. Use CSV, JSON, or TXT for the full list.',
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (_bytes == null)
                    FilledButton(
                      onPressed: _busy ? null : _prepare,
                      child: Text(strings.text('Prepare statement')),
                    )
                  else
                    Builder(
                      builder: (buttonContext) => FilledButton.icon(
                        onPressed: _busy ? null : () => _share(buttonContext),
                        icon: Icon(
                          kIsWeb
                              ? Icons.download_outlined
                              : Icons.share_outlined,
                        ),
                        label: Text(
                          kIsWeb
                              ? strings.text('Download or share')
                              : strings.text('Save or share'),
                        ),
                      ),
                    ),
                  if (_busy) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      semanticsLabel: strings.text('Working on your statement'),
                    ),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: ErrorBanner(message: error),
                    ),
                  ],
                  if (preview != null) ...[
                    const SizedBox(height: 24),
                    Text(
                      strings.text('Preview'),
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: SelectableText(
                          preview,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
