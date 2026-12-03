// Chữ và số tiếng Việt.

const _marks = {
  'a': 'àáảãạăằắẳẵặâầấẩẫậ', 'e': 'èéẻẽẹêềếểễệ', 'i': 'ìíỉĩị', //
  'o': 'òóỏõọôồốổỗộơờớởỡợ', 'u': 'ùúủũụưừứửữự', 'y': 'ỳýỷỹỵ', 'd': 'đ',
};
final _plain = {for (final MapEntry(:key, :value) in _marks.entries) for (final c in value.split('')) c: key};
final _combining = RegExp('[\u0300-\u036f]'); // dấu gõ rời, vài bàn phím gửi kiểu này

/// Bỏ dấu và viết thường, để gõ "ca chua" vẫn tìm ra "Cà chua".
String plain(String text) => text.toLowerCase().replaceAll(_combining, '').split('').map((c) => _plain[c] ?? c).join().trim();

/// Tên đứng giữa câu thì viết thường, trừ tên viết hoa cả chữ như KFC.
String midSentence(String name) => RegExp(r'^\p{Lu}(\p{Ll}|$)', unicode: true).hasMatch(name) ? name[0].toLowerCase() + name.substring(1) : name;

/// 1000 → "1.000", 1.5 → "1,5".
String formatNumber(num value) {
  final [whole, ...rest] = ((value * 1000).round() / 1000).toString().split('.');
  final grouped = whole.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');
  final decimals = rest.isEmpty ? '' : rest.first.replaceFirst(RegExp(r'0+$'), '');
  return decimals.isEmpty ? grouped : '$grouped,$decimals';
}

/// Đọc số người dùng gõ. Dấu phẩy là phần lẻ; dấu chấm là hàng nghìn khi đứng đúng chỗ, còn lại cũng là phần lẻ.
double? parseNumber(String text) {
  final t = text.trim();
  final thousands = RegExp(r'^[1-9]\d{0,2}(\.\d{3})+(,\d+)?$').hasMatch(t);
  final normal = (thousands ? t.replaceAll('.', '') : t).replaceAll(',', '.');
  return RegExp(r'^\d+(\.\d+)?$').hasMatch(normal) ? double.parse(normal) : null;
}
