import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppEdition {
  play,
  full;

  bool get isPlay => this == AppEdition.play;
  bool get isFull => this == AppEdition.full;
  bool get supportsSmsInbox => this == AppEdition.full;
}

const String kRawAppEdition = String.fromEnvironment(
  'SMARTPESA_EDITION',
  defaultValue: 'play',
);

AppEdition get kDefaultAppEdition =>
    kRawAppEdition.toLowerCase() == 'full' ? AppEdition.full : AppEdition.play;

final appEditionProvider = Provider<AppEdition>((_) => kDefaultAppEdition);
