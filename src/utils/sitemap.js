import { prisma } from '../config/prisma.js';
export const sitemapXml = async () => {
  const base = process.env.BASE_URL;
  const langs = ['uz','ru','en'];
  const urls = [
    ...langs.flatMap(l => [`/${l}/`, `/${l}/catalog`, `/${l}/blog`, `/${l}/about`])
  ];
  const products = await prisma.product.findMany({ select:{ slug:true } });
  products.forEach(p => langs.forEach(l => urls.push(`/${l}/catalog/${p.slug}`)));
  const posts = await prisma.post.findMany({ where:{ published:true }, select:{ slug:true } });
  posts.forEach(p => langs.forEach(l => urls.push(`/${l}/blog/${p.slug}`)));
  const now = new Date().toISOString();
  return `<?xml version="1.0" encoding="UTF-8"?>
  <urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
    ${urls.map(u => `
      <url>
        <loc>${base}${u}</loc>
        <lastmod>${now}</lastmod>
        <changefreq>weekly</changefreq>
        <priority>${u === '/uz/' ? '1.0' : '0.8'}</priority>
      </url>`).join('')}
  </urlset>`;
};
