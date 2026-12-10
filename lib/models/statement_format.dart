enum StatementFormat {
  csv('text/csv'),
  json('application/json'),
  txt('text/plain'),
  pdf('application/pdf');

  const StatementFormat(this.mimeType);

  final String mimeType;
}
