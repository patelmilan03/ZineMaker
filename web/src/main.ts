// AmaaZine web app entry (M5).
import '@fontsource-variable/anek-latin/wdth.css';
import './render/fonts.ts';
import './styles/app.css';
import './styles/library.css';
import './styles/landing.css';
import { count } from './app/analytics.ts';
import { initMonitoring } from './core/monitoring.ts';
import { boot } from './app/app.ts';
import { applyTheme, currentTheme, wantsNight } from './app/theme.ts';
import { preloadPicture } from './desk/pictures.ts';

initMonitoring(); // first, so a crash while starting is reported too
applyTheme(currentTheme().id);
if (location.pathname === '/') preloadPicture(wantsNight());

void boot(document.getElementById('app')!);
count({ name: 'visit' });
