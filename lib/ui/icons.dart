import 'package:material_ui/material_ui.dart';

/// Icons are stored by name, because icon code points may change between
/// Flutter versions.
const _icons = <String, IconData>{
  'wallet': Icons.account_balance_wallet_outlined,
  'card': Icons.credit_card,
  'savings': Icons.savings_outlined,
  'credit': Icons.credit_score_outlined,
  'bank': Icons.account_balance_outlined,
  'food': Icons.restaurant,
  'basket': Icons.shopping_basket_outlined,
  'coffee': Icons.local_cafe_outlined,
  'home': Icons.home_outlined,
  'key': Icons.vpn_key_outlined,
  'bolt': Icons.bolt,
  'wifi': Icons.wifi,
  'bus': Icons.directions_bus_outlined,
  'fuel': Icons.local_gas_station_outlined,
  'car': Icons.directions_car_outlined,
  'health': Icons.favorite_border,
  'clothes': Icons.checkroom,
  'fun': Icons.theater_comedy_outlined,
  'repeat': Icons.autorenew,
  'plane': Icons.flight_outlined,
  'gift': Icons.card_giftcard,
  'book': Icons.menu_book_outlined,
  'work': Icons.work_outline,
  'laptop': Icons.laptop_mac,
  'pet': Icons.pets,
  'child': Icons.child_care,
  'sport': Icons.fitness_center,
  'tools': Icons.build_outlined,
  'phone': Icons.smartphone,
  'tag': Icons.sell_outlined,
  'swap': Icons.swap_horiz,
  'adjust': Icons.tune,
};

IconData iconFor(String name) => _icons[name] ?? Icons.sell_outlined;

/// Icons offered to the user. The last two mark transfers and adjustments.
Iterable<String> get iconNames =>
    _icons.keys.where((name) => name != 'swap' && name != 'adjust');
