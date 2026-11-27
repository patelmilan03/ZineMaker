import { APP } from './core/config.ts';

const root = document.querySelector<HTMLDivElement>('#app');
if (root) root.textContent = `${APP.name} ${APP.version}: web skeleton (M0)`;
