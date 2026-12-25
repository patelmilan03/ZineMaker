// The demo's stroke icons (icons.js), 24 px grid, drawn with flutter_svg.

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

const _p = <String, String>{
  'search': '<circle cx="11" cy="11" r="6.5"/><path d="m20 20-4-4"/>',
  'menu': '<path d="M4 7h16M4 12h16M4 17h16"/>',
  'user': '<circle cx="12" cy="8" r="4"/><path d="M4.5 20c1-4 4-5.5 7.5-5.5s6.5 1.5 7.5 5.5"/>',
  'more':
      '<circle cx="5.5" cy="12" r="1.6" fill="currentColor" stroke="none"/><circle cx="12" cy="12" r="1.6" fill="currentColor" stroke="none"/><circle cx="18.5" cy="12" r="1.6" fill="currentColor" stroke="none"/>',
  'share': '<path d="M12 15V4m0 0 4 4m-4-4L8 8"/><path d="M5 13v5a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-5"/>',
  'trash': '<path d="M4 7h16"/><path d="M9 7V4.5h6V7"/><path d="M6 7l1 13h10l1-13"/><path d="M10 11v5.5M14 11v5.5"/>',
  'plus': '<path d="M12 5v14M5 12h14"/>',
  'back': '<path d="M20 12H4M11 5l-7 7 7 7"/>',
  'next': '<path d="m9.5 5 7 7-7 7"/>',
  'close': '<path d="M6 6l12 12M18 6 6 18"/>',
  'lock': '<rect x="5" y="11" width="14" height="9.5" rx="2"/><path d="M8.5 11V8a3.5 3.5 0 0 1 7 0v3"/>',
  'book': '<path d="M12 6.5C10 5 7 4.5 4 5v13.5c3-.5 6 0 8 1.5 2-1.5 5-2 8-1.5V5c-3-.5-6 0-8 1.5z"/><path d="M12 6.5V20"/>',
  'pages': '<rect x="5" y="3.5" width="11" height="15" rx="1.8"/><path d="M8.5 20.5h8.7a1.8 1.8 0 0 0 1.8-1.8V7"/>',
  'image': '<rect x="3.5" y="5" width="17" height="14" rx="2"/><circle cx="9" cy="10" r="1.6"/><path d="m20.5 16-5-5-8.5 8"/>',
  'imagePlus':
      '<path d="M20.5 12v5a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2H12"/><circle cx="9" cy="10.5" r="1.5"/><path d="m20.5 16-4.5-4.5L7.5 19"/><path d="M18 3v6M15 6h6"/>',
  'rotL': '<path d="M4 4.5V9h4.5"/><path d="M4.6 13.5A7.5 7.5 0 1 0 6.8 7L4 9"/>',
  'rotR': '<path d="M20 4.5V9h-4.5"/><path d="M19.4 13.5A7.5 7.5 0 1 1 17.2 7L20 9"/>',
  'download': '<path d="M12 4v11m0 0 4.5-4.5M12 15l-4.5-4.5"/><path d="M5 19.5h14"/>',
  'fold': '<path d="M3.5 6.5 12 4l8.5 2.5v13L12 17l-8.5 2.5z"/><path d="M12 4v13"/>',
  'edit': '<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="m13.5 6.5 4 4"/>',
  'sliders': '<path d="M4 7h9M17 7h3M4 17h3M11 17h9"/><circle cx="15" cy="7" r="2"/><circle cx="9" cy="17" r="2"/>',
  'check': '<path d="m5 12.5 4.5 4.5L19 7"/>',
  'copy':
      '<rect x="8.5" y="8.5" width="11.5" height="11.5" rx="2"/><path d="M15.5 8.5V6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v7.5a2 2 0 0 0 2 2h2.5"/>',
  'rename': '<path d="M4 19h16"/><path d="M14.5 5.5l3 3L9 17H6v-3z"/>',
  'shield': '<path d="M12 3.5 5.5 6v5c0 4.3 2.8 8 6.5 9.5 3.7-1.5 6.5-5.2 6.5-9.5V6z"/><path d="m9 12 2.2 2.2L15.5 10"/>',
  'sparkle': '<path d="M12 3.5l1.9 5.1 5.1 1.9-5.1 1.9L12 17.5l-1.9-5.1L5 10.5l5.1-1.9z"/><path d="M18.5 16v4M16.5 18h4"/>',
  'crop': '<path d="M6.5 2.5v15h15"/><path d="M2.5 6.5h15v15"/>',
  'straighten': '<path d="M3 17h18"/><path d="M5 11.5 19 7"/>',
  'move': '<path d="M12 3v18M3 12h18"/><path d="m9.5 5.5 2.5-2.5 2.5 2.5M9.5 18.5 12 21l2.5-2.5M5.5 9.5 3 12l2.5 2.5M18.5 9.5 21 12l-2.5 2.5"/>',
  'font': '<path d="m3.5 18 5-12 5 12M5.5 14h6"/><circle cx="17.5" cy="15" r="3"/><path d="M20.5 12v6"/>',
  'palette': '<path d="M12 3.5c-5 0-8.5 3.8-8.5 8.5s3.8 8.5 8.5 8.5c1.4 0 1.8-1 1.3-2-.6-1.3.2-2.5 1.7-2.5h2c2 0 3.5-1.5 3.5-3.5 0-5-3.8-9-8.5-9z"/><path d="M7.5 12h.01M9.5 8h.01M14.5 8h.01"/>',
  'swap': '<path d="M7 8h12l-3.5-3.5M17 16H5l3.5 3.5"/>',
  'layout': '<rect x="3.5" y="4.5" width="17" height="15" rx="2"/><path d="M12 4.5v15M3.5 12H12"/>',
  'custom':
      '<rect x="3.5" y="3.5" width="7" height="7" rx="1.5"/><rect x="13.5" y="3.5" width="7" height="11" rx="1.5"/><rect x="3.5" y="13.5" width="7" height="7" rx="1.5"/><path d="M13.5 18h7"/>',
  'info': '<circle cx="12" cy="12" r="8.5"/><path d="M12 11v5.5M12 7.6v.2"/>',
  'warn': '<path d="M12 4 2.8 19.5h18.4z"/><path d="M12 10v4.5M12 17.2v.2"/>',
  'logo': '<path d="M3.5 6 12 4v16l-8.5 1.5z"/><path d="M12 4l8.5 2v15.5L12 20"/><path d="M6.5 9.5l3-.6M6.5 13l3-.6"/>',
  'text': '<path d="M5 6.5h14M5 12h14M5 17.5h9"/>',
  'caption': '<rect x="4" y="4" width="16" height="16" rx="2"/><path d="M7.5 15h9M7.5 17.8h5.5"/>',
  'blank': '<rect x="5" y="3.5" width="14" height="17" rx="2"/>',
  'play': '<path d="M8 5.5v13l10.5-6.5z" fill="currentColor" stroke="none"/>',
  'grid': '<rect x="4" y="4" width="16" height="16" rx="2"/><path d="M4 9.3h16M4 14.7h16M9.3 4v16M14.7 4v16"/>',
  'dots':
      '<rect x="4" y="4" width="16" height="16" rx="2"/><g fill="currentColor" stroke="none"><circle cx="9" cy="9" r="1.1"/><circle cx="15" cy="9" r="1.1"/><circle cx="9" cy="15" r="1.1"/><circle cx="15" cy="15" r="1.1"/></g>',
  'paper': '<path d="M6 3.5h8.5L19 8v12.5H6z"/><path d="M14.5 3.5V8H19"/><path d="M9 12h7M9 15.5h7"/>',
  // Cutting mat (Penpot page 16).
  'print': '<path d="M7 9V3.5h10V9M7 17H4V9h16v8h-3"/><path d="M7 14h10v6.500H7z"/>',
  'drop': '<path d="M12 3s6 7 6 11a6 6 0 0 1-12 0c0-4 6-11 6-11z"/>',
  'format': '<path d="M4 4h10v10H4zM14 9h6v11H10v-6"/>',
  'covers': '<path d="M7 4h10v16H7zM3 7v10M21 7v10"/>',
  'tiles': '<path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z"/>',
  'place': '<path d="M4 4h16v16H4zM4 12h16"/>',
  'edge': '<path d="M4 4h16v16H4zM8 8h8v8H8z"/>',
  'align': '<path d="M4 6h16M4 12h10M4 18h13"/>',
  'size': '<path d="M4 7V5h16v2M12 5v14M9 19h6"/>',
  'camera': '<path d="M4 8h4l1.500-3h5L16 8h4v11H4z"/><circle cx="12" cy="13" r="3.500"/>',
  'look': '<path d="M12 3a9 9 0 1 0 0 18zM12 3a9 9 0 0 1 0 18"/><path d="M12 3a9 9 0 0 0 0 18z" fill="currentColor" stroke="none"/>',
  'star': '<path d="M12 3l2.6 5.8 6.4.6-4.8 4.3 1.4 6.3L12 16.7 6.400 20l1.400-6.300L3 9.400l6.400-.6z"/>',
  'pen': '<path d="M4 20l1-5L16 4l4 4L9 19zM13 7l4 4"/>',
  'front': '<path d="M8 8h12v12H8zM4 14V4h10"/>',
  'turn': '<path d="M19.4 13.500A7.500 7.500 0 1 1 17.200 7L20 9M20 4.500V9h-4.500"/>',
  // New in M6 (undo/redo, B5): same stroke style.
  'undo': '<path d="M8.5 5 4 9.5 8.5 14"/><path d="M4 9.5h10.5a5 5 0 0 1 0 10H11"/>',
  'redo': '<path d="M15.5 5 20 9.5 15.5 14"/><path d="M20 9.5H9.5a5 5 0 0 0 0 10H13"/>',
};

String zmIconSvg(String name) =>
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${_p[name] ?? ''}</svg>';

/// Small pictures of what a page can hold, for the Layout tray (44 x 58).
const _layouts = <String, String>{
  'fullPage': '<path d="M2 2h40v54H2z"/>',
  'framed': '<path d="M6 6h32v38H6z"/><path d="M6 50h20"/>',
  'stacked': '<path d="M6 6h32v21H6zM6 31h32v21H6z"/>',
  'sideBySide': '<path d="M6 6h14v46H6zM24 6h14v46H24z"/>',
  'bigSmall': '<path d="M6 6h32v30H6zM20 40h18v12H20z"/>',
  'four': '<path d="M6 6h14v21H6zM24 6h14v21H24zM6 31h14v21H6zM24 31h14v21H24z"/>',
  'across': '<path d="M2 14h42v30H2z"/><path d="M34 22l7 7-7 7"/>',
  'words': '<path d="M8 12h28M8 20h28M8 28h28M8 36h18"/>',
};

class LayoutIcon extends StatelessWidget {
  const LayoutIcon(this.name, {super.key, required this.color});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 44 58" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" stroke-linecap="round">${_layouts[name]}</svg>',
        width: 33,
        height: 44,
        theme: SvgTheme(currentColor: color),
        excludeFromSemantics: true,
      );
}

class ZmIcon extends StatelessWidget {
  const ZmIcon(this.name, {super.key, this.size = 22, this.color});

  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? DefaultTextStyle.of(context).style.color ?? Colors.black;
    return SvgPicture.string(
      zmIconSvg(name),
      width: size,
      height: size,
      theme: SvgTheme(currentColor: c),
      excludeFromSemantics: true,
    );
  }
}
