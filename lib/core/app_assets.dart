/// Centralized asset paths for Roadside Rooster.
class AppAssets {
  AppAssets._();

  static const String _img = 'assets/images';
  static const String _loading = 'assets/loading';

  // Backgrounds
  static const String bgStart = '$_img/bg_start.png';
  static const String bgEnd = '$_img/bg_end.png';
  static const String bgFull = '$_img/bg_full.png';

  // Scene props
  static const String barrier = '$_img/barrier.png';
  static const String hatchDefault = '$_img/hatch_gray.png';
  static const String hatchGold = '$_img/hatch_gold.png';

  // Currency
  static const String coin = '$_img/coin.png';

  // Vehicles
  static const String carTaxi = '$_img/car_taxi.png';
  static const String carPolice = '$_img/car_police.png';
  static const String carFire = '$_img/car_fire.png';
  static const String carVan = '$_img/car_van.png';

  static const List<String> cars = [carTaxi, carPolice, carFire, carVan];

  // Rooster poses. The actor blends between these instead of playing a
  // frame-by-frame flip-book, so they all share one 512x512 canvas with a
  // common ground line, and all face right (the direction of travel).
  static const String roosterIdle = '$_img/rooster_idle.png';
  static const String roosterJump = '$_img/rooster_jump.png';
  static const String roosterDead = '$_img/rooster_dead.png';
  static const String feathers = '$_img/feathers.png';

  // Branding
  static const String gameName = '$_img/game_name.png';

  // Loading screens
  static const String loadingHorizontal = '$_loading/loading_horizontal.png';
  static const String loadingVertical = '$_loading/loading_vertical.png';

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
