const modules = import.meta.glob('./i18n/*.json', { eager: true });

function normalize(raw) {
  return raw?.default ?? raw ?? {};
}

const catalogs = {};
for (const [path, mod] of Object.entries(modules)) {
  const name = path.split('/').pop()?.replace('.json', '');
  if (!name || name === 'index') continue;
  catalogs[name] = normalize(mod);
}

export const i18n = {
  languages: Object.keys(catalogs).sort(),
  defaultLanguage: catalogs.en ? 'en' : Object.keys(catalogs).sort()[0] || 'en',
  t(key, language = this.defaultLanguage) {
    const lang = catalogs[language] ? language : this.defaultLanguage;
    const v = catalogs[lang]?.[key] ?? catalogs.en?.[key];
    return (v != null && v !== '') ? v : key;
  }
};
