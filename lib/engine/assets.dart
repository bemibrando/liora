/// Reads a bundled text asset by its path, e.g. `assets/lessons/L1.json`.
/// Throws if the asset is missing. In the app this is `rootBundle.loadString`.
typedef AssetReader = Future<String> Function(String assetPath);
