// AmaaZine web app entry (M5).
import '@fontsource-variable/rubik/wght.css';
import '@fontsource-variable/plus-jakarta-sans/wght.css';
import './render/fonts.ts';
import './styles/app.css';
import { boot } from './app/app.ts';
import { applyTheme, currentTheme } from './app/theme.ts';

applyTheme(currentTheme().id);

void boot(document.getElementById('app')!);
