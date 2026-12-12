/// A shop photo stays as given. A stored photo is rooted on the API so the app does not request it from the device.
String apiMediaUrl(String base, String url) {
  if (url.startsWith('https://') || url.startsWith('http://')) return url;
  if (!url.startsWith('/')) return '';
  final root = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  return '$root$url';
}

String inr(num paise) {
  final rupees = (paise / 100).round();
  final negative = rupees < 0;
  final digits = rupees.abs().toString();
  if (digits.length <= 3) return '${negative ? '-' : ''}₹$digits';
  final head = digits.substring(0, digits.length - 3);
  final tail = digits.substring(digits.length - 3);
  final grouped = StringBuffer();
  for (var i = 0; i < head.length; i++) {
    final fromEnd = head.length - i;
    if (i > 0 && fromEnd % 2 == 0) grouped.write(',');
    grouped.write(head[i]);
  }
  return '${negative ? '-' : ''}₹$grouped,$tail';
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// `2026-12-24` becomes `24 Dec 2026`. Anything unreadable comes back as given.
String shortDate(String iso) {
  final parts = iso.split('-');
  if (parts.length != 3) return iso;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null || m < 1 || m > 12) return iso;
  return '$d ${_months[m - 1]} $y';
}

/// 'Today', 'Tomorrow', '12 days to go', or 'Past' for a count of days.
String countdownText(int days) {
  if (days < 0) return 'Past';
  if (days == 0) return 'Today';
  if (days == 1) return 'Tomorrow';
  return '$days days to go';
}
