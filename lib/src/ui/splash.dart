import 'package:flutter/material.dart';

/// Vertical distance (dp) from the emblem's centre to the wordmark's centre.
/// Shared by the splash and the welcome screen so the spacing never changes.
const double kWordmarkDy = 150;

/// Animated splash. The emblem is drawn with the same image, size and
/// position as the native splash (a 288dp icon canvas, centred), so the
/// handover from native to Flutter is invisible. Then the wordmark reveals.
class AppSplash extends StatefulWidget {
  const AppSplash({super.key});
  @override
  State<AppSplash> createState() => _AppSplashState();
}

class _AppSplashState extends State<AppSplash> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))
        ..forward();

  // Emblem: starts at scale 1.0 (identical to native), gentle settle pulse.
  late final Animation<double> _pulse = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.06).chain(CurveTween(curve: Curves.easeOut)), weight: 45),
    TweenSequenceItem(tween: Tween(begin: 1.06, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 55),
  ]).animate(_c);

  late final Animation<double> _wordFade = CurvedAnimation(
      parent: _c, curve: const Interval(0.25, 0.8, curve: Curves.easeOut));
  late final Animation<Offset> _wordRise = Tween(begin: const Offset(0, 0.25), end: Offset.zero)
      .animate(CurvedAnimation(parent: _c, curve: const Interval(0.25, 0.85, curve: Curves.easeOutCubic)));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFFAF6F0),
        body: Stack(children: [
          Center(
            child: ScaleTransition(
              scale: _pulse,
              child: Image.asset('assets/icon/splash.png',
                  width: 288, height: 288, semanticLabel: 'Mero Sahara'),
            ),
          ),
          Center(
            child: Transform.translate(
              offset: const Offset(0, kWordmarkDy),
              child: FadeTransition(
              opacity: _wordFade,
              child: SlideTransition(
                position: _wordRise,
                child: Image.asset('assets/images/wordmark.png', width: 210),
              ),
              ),
            ),
          ),
        ]),
      );
}
