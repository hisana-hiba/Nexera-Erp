class WorkBucket {
  const WorkBucket(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static const incoming = WorkBucket('INCOMING', 'Incoming');
  static const active = WorkBucket('ACTIVE', 'Active');
  static const dueToday = WorkBucket('DUE_TODAY', 'Due today');
  static const waitingSpare = WorkBucket('WAITING_SPARE', 'Waiting spare');
  static const overdue = WorkBucket('OVERDUE', 'Overdue');
  static const completed = WorkBucket('COMPLETED', 'Completed');

  static const all = [incoming, active, dueToday, waitingSpare, overdue, completed];
}
