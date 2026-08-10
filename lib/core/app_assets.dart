/// Centralized asset paths for Roadside Rooster.
class AppAssets {
  AppAssets._();

  static const String _img = 'assets/images';
  static const String _loading = 'assets/loading';

  // Backgrounds
  static const String bgStart = '$_img/bg_start.webp';
  static const String bgEnd = '$_img/bg_end.webp';
  static const String bgFull = '$_img/bg_full.webp';

  // Scene props
  static const String barrier = '$_img/barrier.webp';
  static const String hatchDefault = '$_img/hatch_gray.webp';
  static const String hatchGold = '$_img/hatch_gold.webp';

  // Currency
  static const String coin = '$_img/coin.webp';

  // Vehicles
  static const String carTaxi = '$_img/car_taxi.webp';
  static const String carPolice = '$_img/car_police.webp';
  static const String carFire = '$_img/car_fire.webp';
  static const String carVan = '$_img/car_van.webp';

  static const List<String> cars = [carTaxi, carPolice, carFire, carVan];

  // Rooster poses. The actor blends between these instead of playing a
  // frame-by-frame flip-book, so they all share one 512x512 canvas with a
  // common ground line, and all face right (the direction of travel).
  static const String roosterIdle = '$_img/rooster_idle.webp';
  static const String roosterJump = '$_img/rooster_jump.webp';
  static const String roosterDead = '$_img/rooster_dead.webp';
  static const String feathers = '$_img/feathers.webp';

  // Branding
  static const String gameName = '$_img/game_name.webp';

  // Loading screens
  static const String loadingHorizontal = '$_loading/loading_horizontal.webp';
  static const String loadingVertical = '$_loading/loading_vertical.webp';

  /// Everything the loading screen warms up before the menu appears.
  static List<String> get preload => [
        roosterIdle,
        roosterJump,
        roosterDead,
        feathers,
        ...cars,
        barrier,
        hatchDefault,
        hatchGold,
        coin,
        bgStart,
        bgEnd,
        bgFull,
        gameName,
      ];
}
