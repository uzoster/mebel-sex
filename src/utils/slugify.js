import slugifyLib from 'slugify';
export const makeSlug = (text) => slugifyLib(text, { lower:true, strict:true, locale:'uz' });
