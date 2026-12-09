import 'package:flutter/material.dart';

enum MoreTabCategory { all, finance, system }

class MoreItemConfig {
  final String title;
  final String? subtitle;
  final String? badge;
  final IconData icon;
  final WidgetBuilder? destination;
  final VoidCallback? onTap;

  const MoreItemConfig({
    required this.title,
    this.subtitle,
    this.badge,
    required this.icon,
    this.destination,
    this.onTap,
  }) : assert(
          destination != null || onTap != null,
          'Either destination or onTap must be provided',
        );
}

class MoreSectionConfig {
  final String id;
  final String header;
  final String description;
  final IconData icon;
  final MoreTabCategory tabCategory;
  final List<MoreItemConfig> items;

  const MoreSectionConfig({
    required this.id,
    required this.header,
    required this.description,
    required this.icon,
    required this.tabCategory,
    required this.items,
  });
}

class MoreCoreItemConfig {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  const MoreCoreItemConfig({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });
}
