import 'package:intl/intl.dart';

/// Display formatting. Dates from the API are 'YYYY-MM-DD', months 'YYYY-MM',
/// times 'HH:mm' — all already in company time.
abstract final class Fmt {
  static final _money = NumberFormat('#,##0.00');
  static final _moneyShort = NumberFormat.compact();

  static String money(num v, String currency) =>
      '$currency ${_money.format(v)}';
  static String moneyCompact(num v, String currency) =>
      '$currency ${_moneyShort.format(v)}';
  static String number(num v) => _money.format(v);

  static DateTime parseDay(String ymd) => DateTime.parse(ymd);
  static String ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
  static String ym(DateTime d) => DateFormat('yyyy-MM').format(d);

  static String date(String ymd) =>
      DateFormat('EEE, d MMM yyyy').format(parseDay(ymd));
  static String dateShort(String ymd) =>
      DateFormat('d MMM').format(parseDay(ymd));
  static String dayName(String ymd) => DateFormat('EEEE').format(parseDay(ymd));
  static String weekdayShort(String ymd) =>
      DateFormat('EEE').format(parseDay(ymd));
  static String month(String ym) =>
      DateFormat('MMMM yyyy').format(DateTime.parse('$ym-01'));
  static String monthShort(String ym) =>
      DateFormat('MMM yyyy').format(DateTime.parse('$ym-01'));

  static String range(String start, String end) =>
      start == end ? date(start) : '${dateShort(start)} – ${date(end)}';

  /// 'HH:mm' → '9:05 AM'
  static String time(String? hhmm) {
    if (hhmm == null) return '--:--';
    final p = hhmm.split(':').map(int.parse).toList();
    return DateFormat('h:mm a').format(DateTime(2000, 1, 1, p[0], p[1]));
  }

  /// 565 → '9h 25m'
  static String duration(int? minutes) {
    if (minutes == null) return '—';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '${m}m';
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  static String ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    if (d.inDays < 7) return '${d.inDays}d ago';
    return DateFormat('d MMM yyyy').format(t);
  }

  static String shiftMonth(String ym, int delta) {
    final d = DateTime.parse('$ym-01');
    return Fmt.ym(DateTime(d.year, d.month + delta));
  }

  static String shiftDay(String ymdStr, int delta) =>
      Fmt.ymd(parseDay(ymdStr).add(Duration(days: delta)));

  static String capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
