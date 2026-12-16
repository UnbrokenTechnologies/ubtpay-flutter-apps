import 'package:material_ui/material_ui.dart';

IconData categoryIconData(String? iconName) {
  switch (iconName) {
    case 'Zap':
      return Icons.bolt_rounded;
    case 'Droplets':
      return Icons.water_drop_rounded;
    case 'Flame':
      return Icons.local_fire_department_rounded;
    case 'Wifi':
      return Icons.wifi_rounded;
    case 'Smartphone':
      return Icons.smartphone_rounded;
    case 'Tv':
      return Icons.tv_rounded;
    case 'Car':
      return Icons.directions_car_rounded;
    case 'ShieldCheck':
      return Icons.verified_user_rounded;
    case 'CreditCard':
      return Icons.credit_card_rounded;
    case 'Building2':
      return Icons.account_balance_rounded;
    case 'GraduationCap':
      return Icons.school_rounded;
    default:
      return Icons.receipt_long_rounded;
  }
}
