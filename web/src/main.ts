// ZineMaker web app entry (M5).
import '@fontsource-variable/rubik/wght.css';
import '@fontsource-variable/plus-jakarta-sans/wght.css';
import './render/fonts.ts';
import './styles/app.css';
import { boot } from './app/app.ts';

void boot(document.getElementById('app')!);
