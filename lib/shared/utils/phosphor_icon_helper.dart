import 'package:flutter/widgets.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'category_icon_helper.dart';

/// Maps Budget KE category icon keys to crisp [PhosphorIcons] icons.
class PhosphorIconHelper {
  static IconData resolveCategoryIcon({
    String? iconName,
    String? categoryName,
    String? type,
    bool bold = false,
  }) {
    final resolvedName = (iconName == 'category' &&
            categoryName != null &&
            categoryName.isNotEmpty)
        ? CategoryIconHelper.defaultIconForName(categoryName)
        : iconName;
    return getIcon(resolvedName, type: type, bold: bold);
  }

  static IconData getIcon(String? iconName, {String? type, bool bold = false}) {
    if (iconName == null || iconName.isEmpty || iconName == 'category') {
      return switch (type) {
        'income' => PhosphorIconsRegular.arrowDown,
        'transfer' => PhosphorIconsRegular.arrowsLeftRight,
        _ => PhosphorIconsRegular.tag,
      };
    }

    return switch (iconName) {
      'restaurant' => PhosphorIconsRegular.forkKnife,
      'fastfood' => PhosphorIconsRegular.hamburger,
      'local_cafe' => PhosphorIconsRegular.coffee,
      'local_bar' => PhosphorIconsRegular.wine,
      'local_grocery_store' => PhosphorIconsRegular.shoppingCart,
      'delivery_dining' => PhosphorIconsRegular.moped,
      'two_wheeler' => PhosphorIconsRegular.motorcycle,
      'directions_car' => PhosphorIconsRegular.car,
      'directions_bus' => PhosphorIconsRegular.bus,
      'local_gas_station' => PhosphorIconsRegular.gasPump,
      'local_taxi' => PhosphorIconsRegular.taxi,
      'local_parking' => PhosphorIconsRegular.letterCircleP,
      'flight' => PhosphorIconsRegular.airplaneTilt,
      'build' => PhosphorIconsRegular.wrench,
      'shopping_bag' => PhosphorIconsRegular.shoppingBag,
      'shopping_cart' => PhosphorIconsRegular.shoppingCart,
      'checkroom' => PhosphorIconsRegular.tShirt,
      'devices' => PhosphorIconsRegular.devices,
      'chair' => PhosphorIconsRegular.chair,
      'face' => PhosphorIconsRegular.smiley,
      'receipt_long' => PhosphorIconsRegular.receipt,
      'water_drop' => PhosphorIconsRegular.drop,
      'bolt' => PhosphorIconsRegular.lightning,
      'wifi' => PhosphorIconsRegular.wifiHigh,
      'home' => PhosphorIconsRegular.house,
      'apartment' => PhosphorIconsRegular.buildings,
      'tv' => PhosphorIconsRegular.television,
      'local_fire_department' => PhosphorIconsRegular.fire,
      'phone_android' => PhosphorIconsRegular.deviceMobile,
      'security' => PhosphorIconsRegular.shieldCheck,
      'movie' => PhosphorIconsRegular.filmSlate,
      'theaters' => PhosphorIconsRegular.ticket,
      'sports_soccer' => PhosphorIconsRegular.soccerBall,
      'videogame_asset' => PhosphorIconsRegular.gameController,
      'theater_comedy' => PhosphorIconsRegular.maskHappy,
      'music_note' => PhosphorIconsRegular.musicNote,
      'favorite' => PhosphorIconsRegular.heart,
      'medication' => PhosphorIconsRegular.pill,
      'local_hospital' => PhosphorIconsRegular.firstAid,
      'fitness_center' => PhosphorIconsRegular.barbell,
      'school' => PhosphorIconsRegular.graduationCap,
      'menu_book' => PhosphorIconsRegular.bookOpen,
      'cast_for_education' => PhosphorIconsRegular.chalkboardTeacher,
      'laptop' => PhosphorIconsRegular.laptop,
      'work' => PhosphorIconsRegular.briefcase,
      'savings' => PhosphorIconsRegular.piggyBank,
      'attach_money' => PhosphorIconsRegular.currencyCircleDollar,
      'more_horiz' => PhosphorIconsRegular.dotsThree,
      'swap_horiz' => PhosphorIconsRegular.arrowsLeftRight,
      'send' => PhosphorIconsRegular.paperPlaneTilt,
      'sync' => PhosphorIconsRegular.arrowsClockwise,
      'handshake' => PhosphorIconsRegular.handshake,
      'account_balance' => PhosphorIconsRegular.bank,
      'account_balance_wallet' => PhosphorIconsRegular.wallet,
      'payments' => PhosphorIconsRegular.money,
      'groups' => PhosphorIconsRegular.usersThree,
      'card_giftcard' => PhosphorIconsRegular.gift,
      'money_off' => PhosphorIconsRegular.prohibit,
      'credit_card' => PhosphorIconsRegular.creditCard,
      'store' => PhosphorIconsRegular.storefront,
      'inventory_2' => PhosphorIconsRegular.package,
      'volunteer_activism' => PhosphorIconsRegular.handHeart,
      'trending_up' => PhosphorIconsRegular.trendUp,
      'add_circle_outline' => PhosphorIconsRegular.plusCircle,
      'help_outline' => PhosphorIconsRegular.question,
      'repeat' => PhosphorIconsRegular.repeat,
      'sync_problem' => PhosphorIconsRegular.warningCircle,
      'widgets' => PhosphorIconsRegular.squaresFour,
      _ => PhosphorIconsRegular.tag,
    };
  }
}
