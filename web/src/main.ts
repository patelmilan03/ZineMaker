// AmaaZine web app entry (M5).
import '@fontsource-variable/anek-latin/wdth.css';
import './render/fonts.ts';
import './styles/app.css';
import './styles/library.css';
import './styles/landing.css';
import { boot } from './app/app.ts';
import { applyTheme, currentTheme } from './app/theme.ts';

applyTheme(currentTheme().id);

void boot(document.getElementById('app')!);
