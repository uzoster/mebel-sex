import i18n from 'i18n';
import path from 'path';
import { fileURLToPath } from 'url';
const __dirname = path.dirname(fileURLToPath(import.meta.url));
i18n.configure({
  locales: ['uz','ru','en'],
  defaultLocale: process.env.DEFAULT_LANG || 'uz',
  directory: path.join(__dirname, '..', 'locales'),
  objectNotation: true,
  cookie: 'locale',
  updateFiles: false
});
export default i18n;
