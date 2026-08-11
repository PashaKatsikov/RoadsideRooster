import 'package:flutter/material.dart';

import '../../app/relay_buttons.dart';
import '../../core/theme.dart';
import '../config/relay_config.dart';
import '../wire/alert_channel.dart';
import '../wire/beacon_keystore.dart';
import 'portal_stage.dart';

/// One-shot push opt-in promo shown before the portal (only when
/// `keystore.shouldInvitePermission` is true — first time, or after
/// the snooze window expired).
class PermissionStage extends StatefulWidget {
  const PermissionStage({
    super.key,
    required this.keystore,
    required this.alerts,
    required this.destinationUrl,
  });

  final BeaconKeystore keystore;
  final AlertChannel alerts;
  final String destinationUrl;

  @override
  State<PermissionStage> createState() => _PermissionStageState();
}

class _PermissionStageState extends State<PermissionStage> {
  Future<void> _accept() async {
    final bool granted = await widget.alerts.askPermission();
    if (!granted) {
      await widget.keystore.writePermissionSnoozeUntil(_snoozeTarget());
    }
    if (mounted) _forward();
  }

  Future<void> _skip() async {
    await widget.keystore.writePermissionSnoozeUntil(_snoozeTarget());
    if (mounted) _forward();
  }

  int _snoozeTarget() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000 +
      RelayConfig.permissionSnoozeSeconds;

  void _forward() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PortalStage(
          url: widget.destinationUrl,
          keystore: widget.keystore,
          alerts: widget.alerts,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    final Widget art = Container(
      width: landscape ? 96 : 128,
      height: landscape ? 96 : 128,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: <Color>[AppColors.gold, AppColors.goldDark],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.gold.withValues(alpha: 0.35),
            blurRadius: 28,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Icon(
        Icons.notifications_active_rounded,
        size: landscape ? 48 : 64,
        color: Colors.white,
      ),
    );

    final Widget copy = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'ALLOW NOTIFICATIONS ABOUT BONUSES AND PROMOS',
          textAlign: TextAlign.center,
          style: AppTheme.title(landscape ? 20 : 24, color: Colors.white)
              .copyWith(height: 1.15),
        ),
        const SizedBox(height: 12),
        Text(
          'Stay tuned for special offers and rewards',
          textAlign: TextAlign.center,
          style: AppTheme.title(landscape ? 13 : 15,
                  color: AppColors.textMuted, weight: FontWeight.w400)
              .copyWith(height: 1.2),
        ),
      ],
    );

    final Widget buttons = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        RelayPillButton(
          label: 'Accept',
          compact: landscape,
          width: landscape ? size.width * 0.36 : size.width * 0.72,
          onTap: _accept,
        ),
        SizedBox(height: landscape ? 6 : 14),
        RelayTextButton(label: 'Skip', compact: landscape, onTap: _skip),
      ],
    );

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              AppColors.panelLight,
              AppColors.roadDark,
            ],
          ),
        ),
        child: SafeArea(
          left: !landscape,
          right: !landscape,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: landscape ? size.width * 0.12 : 28,
              vertical: 24,
            ),
            child: landscape
                // Same stack order as portrait — bell on top, copy and
                // buttons centred under it. Landscape has no room for
                // Spacers, so the column is centred as a min-size block
                // and scrolls if a large system font overflows it.
                ? Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          art,
                          const SizedBox(height: 18),
                          copy,
                          const SizedBox(height: 22),
                          buttons,
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: <Widget>[
                      const Spacer(flex: 2),
                      art,
                      const SizedBox(height: 32),
                      copy,
                      const Spacer(flex: 3),
                      buttons,
                      const SizedBox(height: 12),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
