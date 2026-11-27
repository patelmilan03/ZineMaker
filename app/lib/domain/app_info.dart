// Pure domain code: no Flutter imports. M2 ports the zine core
// (config, imposition, layout, textfit, model) into lib/domain/.
class AppInfo {
  const AppInfo({required this.name, required this.version});

  final String name; // working title, rename here only
  final String version;
}

const appInfo = AppInfo(name: 'ZineMaker', version: '0.1.0');
