class ReorderResult {
  const ReorderResult({
    required this.addedCount,
    required this.unavailableNames,
  });

  final int addedCount;
  final List<String> unavailableNames;
}
