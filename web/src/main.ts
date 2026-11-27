import { APP } from './core/app-info';

const root = document.querySelector<HTMLDivElement>('#app');
if (root) root.textContent = `${APP.name} ${APP.version}: web skeleton (M0)`;
