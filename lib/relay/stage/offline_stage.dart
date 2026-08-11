import 'package:flutter/material.dart';

import '../../app/relay_buttons.dart';
import '../../core/theme.dart';

/// Shown whenever the relay pipeline concludes "no network".
///
/// Retry rebuilds the caller-supplied route through
/// `pushReplacement`. The pipeline is idempotent by design — the
/// coordinator's in-flight cache clears on completion, so Retry
/// runs the full boot flow fresh (attribution → probe → verdict).
class OfflineStage extends StatefulWidget {
  const OfflineStage({super.key, required this.onRetryBuild});

  final WidgetBuilder onRetryBuild;

  @override
  State<OfflineStage> createState() => _OfflineStageState();
}

class _OfflineStageState extends State<OfflineStage> {
  bool _spinning = false;

  Future<void> _retry() async {
    if (_spinning) return;
    setState(() => _spinning = true);
    await Future<void>.delayed(const Duration(milliseconds: 620));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.onRetryBuild),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    final Widget art = Container(
      width: landscape ? 92 : 120,
      height: landscape ? 92 : 120,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.panelLight,
        border: Border.all(color: Colors.white24, width: 2),
      ),
      child: Icon(
        Icons.wifi_off_rounded,
        size: landscape ? 44 : 60,
        color: AppColors.danger,
      ),
    );

    final Widget copy = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'NO INTERNET CONNECTION',
          textAlign: TextAlign.center,
          style: AppTheme.title(landscape ? 22 : 26, color: Colors.white),
        ),
        const SizedBox(height: 12),
        Text(
          'Check your connection and try again',
          textAlign: TextAlign.center,
          style: AppTheme.title(landscape ? 13 : 15,
                  color: AppColors.textMuted, weight: FontWeight.w400)
              .copyWith(height: 1.2),
        ),
      ],
    );

    final Widget action = _spinning
        ? const SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.gold),
            ),
          )
        : RelayPillButton(
            label: 'Retry',
            width: landscape ? size.width * 0.3 : size.width * 0.55,
            onTap: _retry,
          );

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[AppColors.panelLight, AppColors.roadDark],
          ),
        ),
        child: SafeArea(
          left: !landscape,
          right: !landscape,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: landscape ? size.width * 0.14 : 28,
              vertical: 24,
            ),
            child: landscape
                ? Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          art,
                          const SizedBox(height: 20),
                          copy,
                          const SizedBox(height: 24),
                          action,
                        ],
                      ),
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      art,
                      const SizedBox(height: 32),
                      copy,
                      const SizedBox(height: 40),
                      action,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
