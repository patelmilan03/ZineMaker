// The eight colour themes. The values come from shared/tokens/tokens.json
// (mirroring the Penpot file); tokens_gen.dart is generated from it.

import 'tokens_gen.dart';

export 'tokens_gen.dart';

ZmPalette zmPaletteById(String? id) => zmPalettes.firstWhere((p) => p.id == id, orElse: () => zmPalettes.first);
