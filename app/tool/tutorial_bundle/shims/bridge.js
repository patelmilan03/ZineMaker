// Messages to the app: a JavaScript channel named ZmTutorial (webview_flutter).
export function post(msg) {
  try {
    window.ZmTutorial?.postMessage(JSON.stringify(msg));
  } catch (e) {
    console.warn('[tutorial] post failed', e);
  }
}
