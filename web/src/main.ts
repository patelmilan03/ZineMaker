// ZineMaker web app entry (M5).
import '@fontsource-variable/nunito/wght.css';
import './render/fonts.ts';
import './styles/app.css';
import { boot } from './app/app.ts';

void boot(document.getElementById('app')!);
