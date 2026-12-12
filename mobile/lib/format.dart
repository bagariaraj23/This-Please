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

/// The 6-letter join code from whatever was pasted: the code itself, or a link like
/// `https://uphaar.apps.grok.bot/s/K7M2QX` or `uphaar://open/s/K7M2QX`.
String extractSantaCode(String input) {
  final text = input.trim();
  final fromLink = RegExp(r'/(?:s|santa)/([A-Za-z0-9]{4,12})').firstMatch(text);
  final raw = fromLink != null ? fromLink.group(1)! : text;
  return raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
}

/// The message people paste into WhatsApp. The link opens the app if it is installed, or the website.
String santaInviteMessage(
  String title,
  String code,
  String webBase, {
  String eventName = 'Secret Santa',
  String emoji = '🎅',
  String tab = 'Santa',
}) {
  final base = webBase.endsWith('/')
      ? webBase.substring(0, webBase.length - 1)
      : webBase;
  return 'Join my $eventName "$title" on Uphaar $emoji\n$base/s/$code\nOr open the app, tap the $tab tab, and enter the code $code.';
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// `2026-12-24T12:30:00Z` as the phone's own clock reads it: `Thu, 24 Dec · 6:00 pm`.
String formatWhen(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return iso;
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  final ampm = d.hour < 12 ? 'am' : 'pm';
  return '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]} · $h12:$minute $ampm';
}

/// Spots as a short phrase: `3 spots left`, `1 spot left`, `Full`.
String spotsText(int? left) {
  if (left == null) return '';
  if (left <= 0) return 'Full';
  return '$left ${left == 1 ? 'spot' : 'spots'} left';
}
