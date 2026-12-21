// ZineMaker web app entry (M5).
import '@fontsource-variable/nunito/wght.css';
import './render/fonts.ts';
import './styles/app.css';
import { initMonitoring } from './core/monitoring.ts';
import { boot } from './app/app.ts';

initMonitoring();
void boot(document.getElementById('app')!);
