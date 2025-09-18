#!/usr/bin/env bash
set -e

mkdir -p src/config

# Prisma client
cat > src/config/prisma.js <<'JS'
import { PrismaClient } from '@prisma/client';
export const prisma = new PrismaClient();
JS

# server.js (Mongo ulanmasiz)
cat > src/server.js <<'JS'
import dotenv from 'dotenv';
dotenv.config();
import app from './app.js';
const port = process.env.PORT || 3000;
app.listen(port, ()=> console.log(`Server running on http://localhost:${port}`));
JS

# public routes (Prisma)
cat > src/routes/public.js <<'JS'
import { Router } from 'express';
import { seo } from '../middleware/seo.js';
import { prisma } from '../config/prisma.js';

const r = Router();

r.get('/:lang/', seo({ title:'Mebel sexi - Bosh sahifa', keywords:'mebel, buyurtma, divan, stol' }), async (req,res)=>{
  const categories = await prisma.category.findMany({ orderBy:{ createdAt:'desc' }, take:6 });
  const latest = await prisma.product.findMany({ orderBy:{ createdAt:'desc' }, take:8 });
  res.render('home', { categories, latest });
});

r.get('/:lang/catalog', seo({ title:'Katalog' }), async (req,res)=>{
  const categories = await prisma.category.findMany({ orderBy:{createdAt:'desc'} });
  const products = await prisma.product.findMany({ orderBy:{createdAt:'desc'}, include:{ category:true } });
  res.render('catalog', { categories, products });
});

r.get('/:lang/catalog/:slug', async (req,res)=>{
  const product = await prisma.product.findUnique({ where:{ slug: req.params.slug }, include:{ category:true } });
  if (!product) return res.status(404).render('404');
  const lang = res.locals.lang;
  res.locals.meta = {
    title: product.title?.[lang] || 'Mahsulot',
    description: (product.description?.[lang] || '').slice(0,150),
    keywords: `${product.material || ''}, ${product.category?.name?.[lang] || ''}`,
    url: `${process.env.BASE_URL}${req.originalUrl}`
  };
  res.render('product', { product });
});

r.get('/:lang/about', seo({ title:'Biz haqimizda' }), (req,res)=> res.render('about'));

r.get('/:lang/blog', seo({ title:'Blog' }), async (req,res)=>{
  const posts = await prisma.post.findMany({ where:{ published:true }, orderBy:{ createdAt:'desc' } });
  res.render('blog', { posts });
});

r.get('/:lang/blog/:slug', async (req,res)=>{
  const post = await prisma.post.findUnique({ where:{ slug:req.params.slug } });
  if (!post || !post.published) return res.status(404).render('404');
  const lang = res.locals.lang;
  res.locals.meta = {
    title: post.title?.[lang] || 'Blog',
    description: (post.bodyMd?.[lang] || '').replace(/[#_*`>]/g,'').slice(0,160),
    keywords: 'mebel maslahatlari, yo‘riqnoma',
    url: `${process.env.BASE_URL}${req.originalUrl}`
  };
  res.render('blog-post', { post });
});

export default r;
JS

# admin routes (Prisma)
cat > src/routes/admin.js <<'JS'
import { Router } from 'express';
import { body, validationResult } from 'express-validator';
import { authGuard, setAuthCookie, clearAuthCookie } from '../middleware/auth.js';
import { prisma } from '../config/prisma.js';
import bcrypt from 'bcrypt';
import { makeSlug } from '../utils/slugify.js';

const r = Router();

r.get('/:lang/admin/login', (req,res)=> res.render('admin/login', {err:null}));
r.post('/:lang/admin/login',
  body('email').isEmail(),
  body('password').isLength({min:6}),
  async (req,res)=>{
    const errors = validationResult(req);
    if (!errors.isEmpty()) return res.render('admin/login', { err:'Invalid input' });
    const user = await prisma.user.findUnique({ where:{ email: req.body.email.toLowerCase() } });
    if (!user || !(await bcrypt.compare(req.body.password, user.password)))
      return res.render('admin/login', { err:'Email or password wrong' });
    setAuthCookie(res, { id:user.id, email:user.email });
    res.redirect(`/${req.params.lang}/admin`);
});

r.post('/:lang/admin/logout', authGuard, (req,res)=>{ clearAuthCookie(res); res.redirect(`/${req.params.lang}/admin/login`); });

r.get('/:lang/admin', authGuard, async (req,res)=>{
  const [orders, products, posts] = await Promise.all([
    prisma.order.count(),
    prisma.product.count(),
    prisma.post.count()
  ]);
  res.render('admin/dashboard', { counts: { orders, products, posts } });
});

r.get('/:lang/admin/categories', authGuard, async (req,res)=> {
  const categories = await prisma.category.findMany({ orderBy:{createdAt:'desc'} });
  res.render('admin/categories', { categories });
});
r.post('/:lang/admin/categories', authGuard, async (req,res)=>{
  const slug = makeSlug(req.body.name_uz);
  await prisma.category.create({
    data: { slug, name: { uz:req.body.name_uz, ru:req.body.name_ru, en:req.body.name_en } }
  });
  res.redirect(`/${req.params.lang}/admin/categories`);
});
r.post('/:lang/admin/categories/:id/delete', authGuard, async (req,res)=>{
  await prisma.category.delete({ where: { id: Number(req.params.id) } });
  res.redirect(`/${req.params.lang}/admin/categories`);
});

r.get('/:lang/admin/products', authGuard, async (req,res)=>{
  const [products, categories] = await Promise.all([
    prisma.product.findMany({ include:{ category:true }, orderBy:{createdAt:'desc'} }),
    prisma.category.findMany()
  ]);
  res.render('admin/products', { products, categories });
});
r.post('/:lang/admin/products', authGuard, async (req,res)=>{
  const slug = makeSlug(req.body.title_uz);
  await prisma.product.create({
    data: {
      slug,
      title: { uz:req.body.title_uz, ru:req.body.title_ru, en:req.body.title_en },
      description: { uz:req.body.desc_uz, ru:req.body.desc_ru, en:req.body.desc_en },
      categoryId: Number(req.body.category),
      price: req.body.price ? Number(req.body.price) : null,
      material: req.body.material || null,
      images: (req.body.images || '').split(',').map(s=>s.trim()).filter(Boolean)
    }
  });
  res.redirect(`/${req.params.lang}/admin/products`);
});
r.post('/:lang/admin/products/:id/delete', authGuard, async (req,res)=>{
  await prisma.product.delete({ where: { id: Number(req.params.id) } });
  res.redirect(`/${req.params.lang}/admin/products`);
});

r.get('/:lang/admin/orders', authGuard, async (req,res)=>{
  const orders = await prisma.order.findMany({ orderBy:{createdAt:'desc'}, include:{ product:true } });
  res.render('admin/orders', { orders });
});
r.post('/:lang/admin/orders/:id/delete', authGuard, async (req,res)=>{
  await prisma.order.delete({ where: { id: Number(req.params.id) } });
  res.redirect(`/${req.params.lang}/admin/orders`);
});

r.get('/:lang/admin/posts', authGuard, async (req,res)=>{
  const posts = await prisma.post.findMany({ orderBy:{createdAt:'desc'} });
  res.render('admin/posts', { posts });
});
r.post('/:lang/admin/posts', authGuard, async (req,res)=>{
  const slug = makeSlug(req.body.title_uz);
  await prisma.post.create({
    data:{
      slug,
      title: { uz:req.body.title_uz, ru:req.body.title_ru, en:req.body.title_en },
      bodyMd: { uz:req.body.body_uz, ru:req.body.body_ru, en:req.body.body_en },
      cover: req.body.cover || null,
      published: req.body.published === 'on'
    }
  });
  res.redirect(`/${req.params.lang}/admin/posts`);
});
r.post('/:lang/admin/posts/:id/delete', authGuard, async (req,res)=>{
  await prisma.post.delete({ where: { id: Number(req.params.id) } });
  res.redirect(`/${req.params.lang}/admin/posts`);
});

export default r;
JS

# API (Prisma)
cat > src/routes/api.js <<'JS'
import { Router } from 'express';
import { body, validationResult } from 'express-validator';
import { prisma } from '../config/prisma.js';

const r = Router();

r.post('/order',
  body('name').isLength({min:2,max:100}),
  body('phone').isLength({min:6,max:30}),
  body('address').isLength({min:3,max:200}),
  body('product').optional().isInt(),
async (req,res)=>{
  const errors = validationResult(req);
  if (!errors.isEmpty()) return res.status(400).json({ ok:false, errors:errors.array() });
  await prisma.order.create({
    data:{
      name:req.body.name,
      phone:req.body.phone,
      address:req.body.address,
      productId: req.body.product ? Number(req.body.product) : null
    }
  });
  res.json({ ok:true });
});

export default r;
JS

# sitemap (Prisma)
cat > src/utils/sitemap.js <<'JS'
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
JS

# create-admin (Prisma)
cat > scripts/create-admin.js <<'JS'
import dotenv from 'dotenv';
dotenv.config();
import { prisma } from '../src/config/prisma.js';
import bcrypt from 'bcrypt';

const run = async () => {
  const email = (process.argv[2] || 'admin@site.uz').toLowerCase();
  const pass = process.argv[3] || 'Admin123!';
  const exists = await prisma.user.findUnique({ where: { email } });
  if (exists) { console.log('Admin already exists'); process.exit(0); }
  const password = await bcrypt.hash(pass, 12);
  await prisma.user.create({ data: { email, password }});
  console.log(`Admin created: ${email} / ${pass}`);
  process.exit(0);
};
run().catch(e=>{ console.error(e); process.exit(1); });
JS

echo "Patch applied."
