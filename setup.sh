#!/usr/bin/env bash
set -e

echo "==> Papkalar yaratilmoqda..."
mkdir -p src/{config,middleware,models,routes,utils,views/{layouts,partials,admin},public/{css,js},locales} scripts

echo "==> package.json yozilmoqda..."
cat > package.json <<'JSON'
{
  "name": "mebel-sexi",
  "version": "1.0.0",
  "type": "module",
  "scripts": {
    "dev": "nodemon src/server.js",
    "start": "node src/server.js",
    "create-admin": "node scripts/create-admin.js"
  },
  "dependencies": {
    "bcrypt": "^5.1.1",
    "compression": "^1.7.4",
    "cookie-parser": "^1.4.6",
    "cors": "^2.8.5",
    "csurf": "^1.11.0",
    "dotenv": "^16.4.5",
    "ejs": "^3.1.10",
    "express": "^4.19.2",
    "express-rate-limit": "^7.4.0",
    "express-validator": "^7.0.1",
    "helmet": "^7.1.0",
    "hpp": "^0.2.3",
    "i18n": "^0.15.1",
    "jsonwebtoken": "^9.0.2",
    "marked": "^12.0.2",
    "method-override": "^3.0.0",
    "mongoose": "^8.6.0",
    "morgan": "^1.10.0",
    "slugify": "^1.6.6",
    "xss-clean": "^0.1.4",
    "sanitize-html": "^2.13.0",
    "express-mongo-sanitize": "^2.2.0"
  },
  "devDependencies": {
    "nodemon": "^3.1.4"
  }
}
JSON

echo "==> .env.example yozilmoqda..."
cat > .env.example <<'ENV'
PORT=3000
MONGO_URI=mongodb+srv://<user>:<pass>@<cluster>/mebel_sexi?retryWrites=true&w=majority
JWT_SECRET=change_me_super_secret
JWT_EXPIRES_IN=3d
COOKIE_SECURE=false
NODE_ENV=development
BASE_URL=http://localhost:3000
DEFAULT_LANG=uz
ENV

echo "==> src/config/db.js..."
cat > src/config/db.js <<'JS'
import mongoose from 'mongoose';
export const connectDB = async (uri) => {
  mongoose.set('strictQuery', true);
  await mongoose.connect(uri);
  console.log('MongoDB connected');
};
JS

echo "==> src/config/i18n.js..."
cat > src/config/i18n.js <<'JS'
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
JS

echo "==> middleware/security.js..."
cat > src/middleware/security.js <<'JS'
import helmet from 'helmet';
import xss from 'xss-clean';
import rateLimit from 'express-rate-limit';
import hpp from 'hpp';
import mongoSanitize from 'express-mongo-sanitize';
export const security = (app) => {
  app.set('trust proxy', 1);
  app.use(helmet({
    contentSecurityPolicy: {
      useDefaults: true,
      directives: {
        "img-src": ["'self'", "data:"],
        "script-src": ["'self'"],
        "style-src": ["'self'", "'unsafe-inline'"]
      }
    }
  }));
  app.use(xss());
  app.use(mongoSanitize());
  app.use(hpp());
  app.use(rateLimit({ windowMs: 15*60*1000, max: 300 }));
};
JS

echo "==> middleware/locale.js..."
cat > src/middleware/locale.js <<'JS'
export const localeFromUrl = (req, res, next) => {
  const maybe = req.path.split('/')[1];
  const supported = ['uz','ru','en'];
  if (supported.includes(maybe)) {
    req.setLocale(maybe);
    res.locals.lang = maybe;
    return next();
  }
  if (req.path === '/' || req.path === '') {
    return res.redirect(`/${req.getLocale()}/`);
  }
  res.locals.lang = req.getLocale();
  next();
};
JS

echo "==> middleware/seo.js..."
cat > src/middleware/seo.js <<'JS'
export const seo = (meta={}) => (req, res, next) => {
  res.locals.meta = {
    title: meta.title || 'Mebel sexi',
    description: meta.description || 'Sifatli mebellar. Individual buyurtma.',
    keywords: meta.keywords || 'mebel, divan, stol, shkaf',
    url: `${process.env.BASE_URL}${req.originalUrl}`
  };
  next();
};
JS

echo "==> middleware/auth.js..."
cat > src/middleware/auth.js <<'JS'
import jwt from 'jsonwebtoken';
export const authGuard = (req, res, next) => {
  const token = req.cookies?.token;
  if (!token) return res.redirect(`/${res.locals.lang}/admin/login`);
  try {
    const data = jwt.verify(token, process.env.JWT_SECRET);
    req.user = data;
    return next();
  } catch {
    return res.redirect(`/${res.locals.lang}/admin/login`);
  }
};
export const setAuthCookie = (res, payload) => {
  const token = jwt.sign(payload, process.env.JWT_SECRET, { expiresIn: process.env.JWT_EXPIRES_IN || '3d' });
  res.cookie('token', token, {
    httpOnly: true, sameSite: 'lax',
    secure: process.env.COOKIE_SECURE === 'true'
  });
};
export const clearAuthCookie = (res) => { res.clearCookie('token'); };
JS

echo "==> models..."
cat > src/models/User.js <<'JS'
import mongoose from 'mongoose';
import bcrypt from 'bcrypt';
const schema = new mongoose.Schema({
  email: { type: String, unique: true, required: true, lowercase: true, trim: true },
  password: { type: String, required: true }
}, { timestamps: true });
schema.pre('save', async function(next){
  if (!this.isModified('password')) return next();
  this.password = await bcrypt.hash(this.password, 12);
  next();
});
schema.methods.compare = function(pw){ return bcrypt.compare(pw, this.password); };
export default mongoose.model('User', schema);
JS

cat > src/models/Category.js <<'JS'
import mongoose from 'mongoose';
const schema = new mongoose.Schema({
  name: { uz:String, ru:String, en:String },
  slug: { type: String, unique: true, index: true }
},{timestamps:true});
export default mongoose.model('Category', schema);
JS

cat > src/models/Product.js <<'JS'
import mongoose from 'mongoose';
const schema = new mongoose.Schema({
  title: { uz:String, ru:String, en:String },
  slug: { type: String, unique: true, index: true },
  category: { type: mongoose.Schema.Types.ObjectId, ref:'Category' },
  price: Number,
  material: String,
  description: { uz:String, ru:String, en:String },
  images: [String]
},{timestamps:true});
export default mongoose.model('Product', schema);
JS

cat > src/models/Order.js <<'JS'
import mongoose from 'mongoose';
const schema = new mongoose.Schema({
  name: String,
  phone: String,
  address: String,
  product: { type: mongoose.Schema.Types.ObjectId, ref:'Product' }
},{timestamps:true});
export default mongoose.model('Order', schema);
JS

cat > src/models/Post.js <<'JS'
import mongoose from 'mongoose';
const schema = new mongoose.Schema({
  title: { uz:String, ru:String, en:String },
  slug: { type: String, unique: true, index:true },
  bodyMd: { uz:String, ru:String, en:String },
  cover: String,
  published: { type: Boolean, default: true }
},{timestamps:true});
export default mongoose.model('Post', schema);
JS

echo "==> utils..."
cat > src/utils/slugify.js <<'JS'
import slugifyLib from 'slugify';
export const makeSlug = (text) => slugifyLib(text, { lower:true, strict:true, locale:'uz' });
JS

cat > src/utils/sitemap.js <<'JS'
import Product from '../models/Product.js';
import Post from '../models/Post.js';
export const sitemapXml = async () => {
  const base = process.env.BASE_URL;
  const langs = ['uz','ru','en'];
  const urls = [
    ...langs.flatMap(l => [`/${l}/`, `/${l}/catalog`, `/${l}/blog`, `/${l}/about`])
  ];
  const products = await Product.find({}, 'slug');
  products.forEach(p => langs.forEach(l => urls.push(`/${l}/catalog/${p.slug}`)));
  const posts = await Post.find({ published:true }, 'slug');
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

echo "==> routes/public.js..."
cat > src/routes/public.js <<'JS'
import { Router } from 'express';
import { seo } from '../middleware/seo.js';
import Category from '../models/Category.js';
import Product from '../models/Product.js';
import Post from '../models/Post.js';
const r = Router();
// Home
r.get('/:lang/', seo({
  title:'Mebel sexi - Bosh sahifa',
  keywords:'mebel, buyurtma, divan, stol'
}), async (req,res)=>{
  const categories = await Category.find().limit(6);
  const latest = await Product.find().sort('-createdAt').limit(8);
  res.render('home', { categories, latest });
});
// Catalog
r.get('/:lang/catalog', seo({ title:'Katalog' }), async (req,res)=>{
  const categories = await Category.find();
  const products = await Product.find().populate('category').sort('-createdAt');
  res.render('catalog', { categories, products });
});
// Product page
r.get('/:lang/catalog/:slug', async (req,res)=>{
  const product = await Product.findOne({ slug: req.params.slug }).populate('category');
  if (!product) return res.status(404).render('404');
  res.locals.meta = {
    title: product.title[res.locals.lang],
    description: (product.description?.[res.locals.lang] || '').slice(0,150),
    keywords: `${product.material}, ${product.category?.name?.[res.locals.lang] || ''}`,
    url: `${process.env.BASE_URL}${req.originalUrl}`
  };
  res.render('product', { product });
});
// About
r.get('/:lang/about', seo({ title:'Biz haqimizda' }), (req,res)=> res.render('about'));
// Blog list
r.get('/:lang/blog', seo({ title:'Blog' }), async (req,res)=>{
  const posts = await Post.find({ published: true }).sort('-createdAt');
  res.render('blog', { posts });
});
// Blog post
r.get('/:lang/blog/:slug', async (req,res)=>{
  const post = await Post.findOne({ slug: req.params.slug, published: true });
  if (!post) return res.status(404).render('404');
  res.locals.meta = {
    title: post.title[res.locals.lang],
    description: (post.bodyMd?.[res.locals.lang] || '').replace(/[#_*`>]/g,'').slice(0,160),
    keywords: 'mebel maslahatlari, yo‘riqnoma',
    url: `${process.env.BASE_URL}${req.originalUrl}`
  };
  res.render('blog-post', { post });
});
export default r;
JS

echo "==> routes/admin.js..."
cat > src/routes/admin.js <<'JS'
import { Router } from 'express';
import { body, validationResult } from 'express-validator';
import { authGuard, setAuthCookie, clearAuthCookie } from '../middleware/auth.js';
import User from '../models/User.js';
import Category from '../models/Category.js';
import Product from '../models/Product.js';
import Order from '../models/Order.js';
import Post from '../models/Post.js';
import { makeSlug } from '../utils/slugify.js';
const r = Router();
// Login
r.get('/:lang/admin/login', (req,res)=> res.render('admin/login', {err:null}));
r.post('/:lang/admin/login',
  body('email').isEmail(),
  body('password').isLength({min:6}),
async (req,res)=>{
  const errors = validationResult(req);
  if (!errors.isEmpty()) return res.render('admin/login', { err:'Invalid input' });
  const user = await User.findOne({ email: req.body.email.toLowerCase() });
  if (!user || !(await user.compare(req.body.password)))
    return res.render('admin/login', { err:'Email or password wrong' });
  setAuthCookie(res, { id:user._id, email:user.email });
  res.redirect(`/${req.params.lang}/admin`);
});
r.post('/:lang/admin/logout', authGuard, (req,res)=>{ clearAuthCookie(res); res.redirect(`/${req.params.lang}/admin/login`); });
// Dashboard
r.get('/:lang/admin', authGuard, async (req,res)=>{
  const counts = {
    orders: await Order.countDocuments(),
    products: await Product.countDocuments(),
    posts: await Post.countDocuments()
  };
  res.render('admin/dashboard', { counts });
});
// Categories
r.get('/:lang/admin/categories', authGuard, async (req,res)=> {
  const categories = await Category.find().sort('-createdAt');
  res.render('admin/categories', { categories });
});
r.post('/:lang/admin/categories', authGuard, async (req,res)=>{
  const slug = makeSlug(req.body.name_uz);
  await Category.create({ slug, name: { uz:req.body.name_uz, ru:req.body.name_ru, en:req.body.name_en }});
  res.redirect(`/${req.params.lang}/admin/categories`);
});
r.post('/:lang/admin/categories/:id/delete', authGuard, async (req,res)=>{
  await Category.findByIdAndDelete(req.params.id);
  res.redirect(`/${req.params.lang}/admin/categories`);
});
// Products
r.get('/:lang/admin/products', authGuard, async (req,res)=>{
  const products = await Product.find().populate('category').sort('-createdAt');
  const categories = await Category.find();
  res.render('admin/products', { products, categories });
});
r.post('/:lang/admin/products', authGuard, async (req,res)=>{
  const slug = makeSlug(req.body.title_uz);
  await Product.create({
    slug,
    title: { uz:req.body.title_uz, ru:req.body.title_ru, en:req.body.title_en },
    description: { uz:req.body.desc_uz, ru:req.body.desc_ru, en:req.body.desc_en },
    category: req.body.category,
    price: req.body.price,
    material: req.body.material,
    images: (req.body.images || '').split(',').map(s=>s.trim()).filter(Boolean)
  });
  res.redirect(`/${req.params.lang}/admin/products`);
});
r.post('/:lang/admin/products/:id/delete', authGuard, async (req,res)=>{
  await Product.findByIdAndDelete(req.params.id);
  res.redirect(`/${req.params.lang}/admin/products`);
});
// Orders
r.get('/:lang/admin/orders', authGuard, async (req,res)=>{
  const orders = await Order.find().populate('product').sort('-createdAt');
  res.render('admin/orders', { orders });
});
r.post('/:lang/admin/orders/:id/delete', authGuard, async (req,res)=>{
  await Order.findByIdAndDelete(req.params.id);
  res.redirect(`/${req.params.lang}/admin/orders`);
});
// Posts
r.get('/:lang/admin/posts', authGuard, async (req,res)=>{
  const posts = await Post.find().sort('-createdAt');
  res.render('admin/posts', { posts });
});
r.post('/:lang/admin/posts', authGuard, async (req,res)=>{
  const slug = makeSlug(req.body.title_uz);
  await Post.create({
    slug,
    title: { uz:req.body.title_uz, ru:req.body.title_ru, en:req.body.title_en },
    bodyMd:{ uz:req.body.body_uz, ru:req.body.body_ru, en:req.body.body_en },
    cover: req.body.cover,
    published: req.body.published === 'on'
  });
  res.redirect(`/${req.params.lang}/admin/posts`);
});
r.post('/:lang/admin/posts/:id/delete', authGuard, async (req,res)=>{
  await Post.findByIdAndDelete(req.params.id);
  res.redirect(`/${req.params.lang}/admin/posts`);
});
export default r;
JS

echo "==> routes/api.js..."
cat > src/routes/api.js <<'JS'
import { Router } from 'express';
import { body, validationResult } from 'express-validator';
import Order from '../models/Order.js';
const r = Router();
r.post('/order',
  body('name').isLength({min:2,max:100}),
  body('phone').isLength({min:6,max:30}),
  body('address').isLength({min:3,max:200}),
  body('product').optional().isString(),
async (req,res)=>{
  const errors = validationResult(req);
  if (!errors.isEmpty()) return res.status(400).json({ ok:false, errors:errors.array() });
  await Order.create(req.body);
  res.json({ ok:true });
});
export default r;
JS

echo "==> src/app.js..."
cat > src/app.js <<'JS'
import express from 'express';
import path from 'path';
import cookieParser from 'cookie-parser';
import compression from 'compression';
import methodOverride from 'method-override';
import morgan from 'morgan';
import csrf from 'csurf';
import i18n from './config/i18n.js';
import { security } from './middleware/security.js';
import { localeFromUrl } from './middleware/locale.js';
import publicRoutes from './routes/public.js';
import adminRoutes from './routes/admin.js';
import apiRoutes from './routes/api.js';
import { sitemapXml } from './utils/sitemap.js';
import dotenv from 'dotenv';
dotenv.config();
const app = express();
app.use(compression());
app.use(express.urlencoded({ extended: true }));
app.use(express.json());
app.use(cookieParser());
app.use(methodOverride('_method'));
if (process.env.NODE_ENV !== 'production') app.use(morgan('dev'));
security(app);
app.use(i18n.init);
app.set('view engine', 'ejs');
app.set('views', path.join(process.cwd(), 'src', 'views'));
app.use('/static', express.static(path.join(process.cwd(),'src','public')));
app.use(localeFromUrl);
app.use(csrf({ cookie: true }));
app.use((req, res, next)=>{
  res.locals.csrfToken = req.csrfToken();
  res.locals.t = req.__.bind(req);
  res.locals.request = req;
  next();
});
app.use('/', publicRoutes);
app.use('/', adminRoutes);
app.use('/api', apiRoutes);
const baseUrl = process.env.BASE_URL || '';
app.get('/robots.txt', (req,res)=>{
  res.type('text/plain').send(`User-agent: *\nAllow: /\nSitemap: ${baseUrl}/sitemap.xml`);
});
app.get('/sitemap.xml', async (req,res)=>{
  res.type('application/xml').send(await sitemapXml());
});
export default app;
JS

echo "==> src/server.js..."
cat > src/server.js <<'JS'
import dotenv from 'dotenv';
dotenv.config();
import app from './app.js';
import { connectDB } from './config/db.js';
const port = process.env.PORT || 3000;
connectDB(process.env.MONGO_URI).then(()=>{
  app.listen(port, ()=> console.log(`Server running on http://localhost:${port}`));
}).catch(err=>{
  console.error('DB connection error:', err);
  process.exit(1);
});
JS

echo "==> Views va assetlar..."
cat > src/views/layouts/main.ejs <<'EJS'
<!doctype html>
<html lang="<%= lang %>">
<head>
  <% include ../partials/head %>
</head>
<body>
  <header><% include ../partials/header %></header>
  <main class="container"><%- body %></main>
  <footer><% include ../partials/footer %></footer>
  <% include ../partials/order-modal %>
  <script src="/static/js/main.js"></script>
</body>
</html>
EJS

cat > src/views/partials/head.ejs <<'EJS'
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title><%= meta?.title %></title>
<meta name="description" content="<%= meta?.description %>">
<meta name="keywords" content="<%= meta?.keywords %>">
<link rel="canonical" href="<%= meta?.url %>">
<link rel="stylesheet" href="/static/css/styles.css">
EJS

cat > src/views/partials/header.ejs <<'EJS'
<nav class="nav">
  <a class="logo" href="/<%= lang %>/"><span>Mebel</span>Sexi</a>
  <ul class="menu">
    <li><a href="/<%= lang %>/catalog"><%= t('nav.catalog') %></a></li>
    <li><a href="/<%= lang %>/blog"><%= t('nav.blog') %></a></li>
    <li><a href="/<%= lang %>/about"><%= t('nav.about') %></a></li>
  </ul>
  <div class="lang">
    <a href="<%= request.originalUrl.replace('/'+lang+'/', '/uz/') %>">UZ</a>
    <a href="<%= request.originalUrl.replace('/'+lang+'/', '/ru/') %>">RU</a>
    <a href="<%= request.originalUrl.replace('/'+lang+'/', '/en/') %>">EN</a>
  </div>
  <button class="btn cta" data-open-order><%= t('cta.order') %></button>
</nav>
EJS

cat > src/views/partials/footer.ejs <<'EJS'
<div class="footer">
  <div class="container">
    <p>&copy; <%= new Date().getFullYear() %> Mebel Sexi — <%= t('home.sub') %></p>
  </div>
</div>
EJS

cat > src/views/partials/order-modal.ejs <<'EJS'
<div class="modal" id="orderModal" hidden>
  <div class="modal__box">
    <button class="close" data-close>×</button>
    <h3><%= t('cta.order') %></h3>
    <form id="orderForm">
      <input type="hidden" name="_csrf" value="<%= csrfToken %>">
      <label><%= t('form.name') %></label>
      <input name="name" required>
      <label><%= t('form.phone') %></label>
      <input name="phone" required>
      <label><%= t('form.address') %></label>
      <input name="address" required>
      <label><%= t('form.product') %> (ID, ixtiyoriy)</label>
      <input name="product" id="productId">
      <button class="btn" type="submit"><%= t('cta.order') %></button>
    </form>
    <div id="orderResult" class="small"></div>
  </div>
</div>
EJS

cat > src/views/home.ejs <<'EJS'
<% layout('layouts/main') %>
<section class="hero">
  <div class="hero__content">
    <h1><%= t('home.headline') %></h1>
    <p><%= t('home.sub') %></p>
    <div>
      <button class="btn" data-open-order><%= t('cta.order') %></button>
      <a class="btn btn-outline" href="/<%= lang %>/catalog"><%= t('nav.catalog') %></a>
    </div>
  </div>
</section>
<section class="perks">
  <div class="perk">Sifat</div>
  <div class="perk">Tezkor yetkazib berish</div>
  <div class="perk">Individual buyurtma</div>
</section>
EJS

cat > src/views/catalog.ejs <<'EJS'
<% layout('layouts/main') %>
<h1><%= t('nav.catalog') %></h1>
<div class="grid">
  <% products.forEach(p => { %>
    <a class="card" href="/<%= lang %>/catalog/<%= p.slug %>">
      <img src="<%= p.images?.[0] || 'https://picsum.photos/seed/'+p.slug+'/600/400' %>" alt="">
      <h3><%= p.title[lang] %></h3>
      <p><%= (p.description?.[lang]||'').slice(0,100) %>...</p>
      <div class="price"><%= p.price ? p.price+' so‘m' : '' %></div>
      <button class="btn small" data-open-order data-product="<%= p._id %>"><%= t('cta.order') %></button>
    </a>
  <% }) %>
</div>
EJS

cat > src/views/product.ejs <<'EJS'
<% layout('layouts/main') %>
<article class="product">
  <div class="gallery">
    <% (product.images||[]).forEach(src => { %>
      <img src="<%= src %>" alt="">
    <% }) %>
  </div>
  <div class="info">
    <h1><%= product.title[lang] %></h1>
    <div class="meta"><strong><%= product.material %></strong> — <%= product.price ? product.price+' so‘m' : '' %></div>
    <p><%= product.description?.[lang] %></p>
    <button class="btn" data-open-order data-product="<%= product._id %>"><%= t('cta.order') %></button>
  </div>
</article>
EJS

cat > src/views/about.ejs <<'EJS'
<% layout('layouts/main') %>
<h1><%= t('nav.about') %></h1>
<p>Mebel seximiz sifatli materiallar va tajribali ustalar bilan ishlaydi. Tezkor yetkazib berish va individual buyurtma bizning ustuvorligimiz.</p>
<button class="btn" data-open-order><%= t('cta.contact') %></button>
EJS

cat > src/views/blog.ejs <<'EJS'
<% layout('layouts/main') %>
<h1><%= t('nav.blog') %></h1>
<div class="grid">
  <% posts.forEach(p => { %>
    <a class="card" href="/<%= lang %>/blog/<%= p.slug %>">
      <img src="<%= p.cover || 'https://picsum.photos/seed/blog'+p.slug+'/600/400' %>" alt="">
      <h3><%= p.title[lang] %></h3>
      <p><%= (p.bodyMd?.[lang]||'').replace(/[#_*`>]/g,'').slice(0,120) %>...</p>
    </a>
  <% }) %>
</div>
EJS

cat > src/views/blog-post.ejs <<'EJS'
<% layout('layouts/main') %>
<article class="post">
  <img class="cover" src="<%= post.cover || 'https://picsum.photos/seed/post'+post.slug+'/1200/500' %>" alt="">
  <h1><%= post.title[lang] %></h1>
  <div class="content"><%- (post.bodyMd?.[lang]||'').replace(/\\n/g,'<br>') %></div>
</article>
EJS

cat > src/views/404.ejs <<'EJS'
<% layout('layouts/main') %>
<h1>404</h1>
<p>Sahifa topilmadi.</p>
EJS

echo "==> Admin views..."
cat > src/views/admin/login.ejs <<'EJS'
<% layout('layouts/main') %>
<h2>Admin Login</h2>
<form method="POST">
  <input type="hidden" name="_csrf" value="<%= csrfToken %>">
  <label>Email</label><input name="email" type="email" required>
  <label>Password</label><input name="password" type="password" required>
  <button class="btn">Kirish</button>
  <% if (err) { %><p style="color:#c00"><%= err %></p><% } %>
</form>
EJS

cat > src/views/admin/dashboard.ejs <<'EJS'
<% layout('layouts/main') %>
<h2>Admin Dashboard</h2>
<ul class="stats">
  <li>Orders: <strong><%= counts.orders %></strong></li>
  <li>Products: <strong><%= counts.products %></strong></li>
  <li>Posts: <strong><%= counts.posts %></strong></li>
</ul>
<nav class="admin-nav">
  <a class="btn" href="/<%= lang %>/admin/products">Products</a>
  <a class="btn" href="/<%= lang %>/admin/categories">Categories</a>
  <a class="btn" href="/<%= lang %>/admin/orders">Orders</a>
  <a class="btn" href="/<%= lang %>/admin/posts">Posts</a>
</nav>
<form method="POST" action="/<%= lang %>/admin/logout">
  <input type="hidden" name="_csrf" value="<%= csrfToken %>">
  <button class="btn btn-outline">Logout</button>
</form>
EJS

cat > src/views/admin/categories.ejs <<'EJS'
<% layout('layouts/main') %>
<h2>Categories</h2>
<form method="POST">
  <input type="hidden" name="_csrf" value="<%= csrfToken %>">
  <div class="grid-3">
    <input name="name_uz" placeholder="Name UZ" required>
    <input name="name_ru" placeholder="Name RU" required>
    <input name="name_en" placeholder="Name EN" required>
  </div>
  <button class="btn">Add</button>
</form>
<hr>
<table class="table">
  <tr><th>Slug</th><th>UZ</th><th>RU</th><th>EN</th><th></th></tr>
  <% categories.forEach(c=>{ %>
    <tr>
      <td><%= c.slug %></td>
      <td><%= c.name.uz %></td>
      <td><%= c.name.ru %></td>
      <td><%= c.name.en %></td>
      <td>
        <form method="POST" action="/<%= lang %>/admin/categories/<%= c._id %>/delete">
          <input type="hidden" name="_csrf" value="<%= csrfToken %>">
          <button class="btn small">Delete</button>
        </form>
      </td>
    </tr>
  <% }) %>
</table>
EJS

cat > src/views/admin/products.ejs <<'EJS'
<% layout('layouts/main') %>
<h2>Products</h2>
<form method="POST">
  <input type="hidden" name="_csrf" value="<%= csrfToken %>">
  <div class="grid-3">
    <input name="title_uz" placeholder="Title UZ" required>
    <input name="title_ru" placeholder="Title RU" required>
    <input name="title_en" placeholder="Title EN" required>
  </div>
  <div class="grid-3">
    <input name="desc_uz" placeholder="Desc UZ">
    <input name="desc_ru" placeholder="Desc RU">
    <input name="desc_en" placeholder="Desc EN">
  </div>
  <div class="grid-3">
    <select name="category" required>
      <% categories.forEach(c=>{ %>
        <option value="<%= c._id %>"><%= c.name[lang] %></option>
      <% }) %>
    </select>
    <input name="price" placeholder="Price">
    <input name="material" placeholder="Material">
  </div>
  <input name="images" placeholder="Image URLs (comma separated)">
  <button class="btn">Add</button>
</form>
<hr>
<table class="table">
  <tr><th>Title</th><th>Category</th><th>Price</th><th></th></tr>
  <% products.forEach(p=>{ %>
    <tr>
      <td><%= p.title[lang] %></td>
      <td><%= p.category?.name?.[lang] %></td>
      <td><%= p.price || '' %></td>
      <td>
        <form method="POST" action="/<%= lang %>/admin/products/<%= p._id %>/delete">
          <input type="hidden" name="_csrf" value="<%= csrfToken %>">
          <button class="btn small">Delete</button>
        </form>
      </td>
    </tr>
  <% }) %>
</table>
EJS

cat > src/views/admin/orders.ejs <<'EJS'
<% layout('layouts/main') %>
<h2>Orders</h2>
<table class="table">
  <tr><th>Name</th><th>Phone</th><th>Address</th><th>Product</th><th>Created</th><th></th></tr>
  <% orders.forEach(o=>{ %>
    <tr>
      <td><%= o.name %></td>
      <td><%= o.phone %></td>
      <td><%= o.address %></td>
      <td><%= o.product ? o.product.title[lang] : '' %></td>
      <td><%= o.createdAt.toISOString().slice(0,19).replace('T',' ') %></td>
      <td>
        <form method="POST" action="/<%= lang %>/admin/orders/<%= o._id %>/delete">
          <input type="hidden" name="_csrf" value="<%= csrfToken %>">
          <button class="btn small">Delete</button>
        </form>
      </td>
    </tr>
  <% }) %>
</table>
EJS

cat > src/views/admin/posts.ejs <<'EJS'
<% layout('layouts/main') %>
<h2>Posts</h2>
<form method="POST">
  <input type="hidden" name="_csrf" value="<%= csrfToken %>">
  <div class="grid-3">
    <input name="title_uz" placeholder="Title UZ" required>
    <input name="title_ru" placeholder="Title RU" required>
    <input name="title_en" placeholder="Title EN" required>
  </div>
  <input name="cover" placeholder="Cover URL">
  <div class="grid-3">
    <textarea name="body_uz" placeholder="Body UZ"></textarea>
    <textarea name="body_ru" placeholder="Body RU"></textarea>
    <textarea name="body_en" placeholder="Body EN"></textarea>
  </div>
  <label><input type="checkbox" name="published" checked> Published</label>
  <button class="btn">Add</button>
</form>
<hr>
<table class="table">
  <tr><th>Title</th><th>Published</th><th></th></tr>
  <% posts.forEach(p=>{ %>
    <tr>
      <td><%= p.title[lang] %></td>
      <td><%= p.published ? 'Yes' : 'No' %></td>
      <td>
        <form method="POST" action="/<%= lang %>/admin/posts/<%= p._id %>/delete">
          <input type="hidden" name="_csrf" value="<%= csrfToken %>">
          <button class="btn small">Delete</button>
        </form>
      </td>
    </tr>
  <% }) %>
</table>
EJS

echo "==> public CSS/JS..."
cat > src/public/css/styles.css <<'CSS'
:root { --gap:16px; --max:1100px; font-family: system-ui, Arial; }
*{box-sizing:border-box} body{margin:0}
.container{max-width:var(--max);margin:0 auto;padding:0 20px}
.nav{display:flex;gap:var(--gap);align-items:center;justify-content:space-between;padding:12px 20px;border-bottom:1px solid #eee;}
.menu{display:flex;gap:12px;list-style:none;margin:0;padding:0}
.menu a{text-decoration:none;color:#111}
.logo{font-weight:800;color:#111;text-decoration:none}
.btn{padding:10px 16px;border:0;border-radius:8px;background:#111;color:#fff;cursor:pointer}
.btn-outline{background:#fff;color:#111;border:1px solid #111}
.btn.small{padding:6px 10px;font-size:12px}
.hero{display:grid;place-items:center;min-height:56vh;background:#f7f7f7;padding:40px 20px;text-align:center}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:var(--gap);max-width:var(--max);margin:40px auto;padding:0 20px}
.card{display:block;border:1px solid #eee;border-radius:12px;overflow:hidden;padding:10px;text-decoration:none;color:inherit;background:#fff}
.card img{width:100%;aspect-ratio:4/3;object-fit:cover;border-radius:8px}
.modal{position:fixed;inset:0;display:grid;place-items:center;background:rgba(0,0,0,.35)}
.modal__box{background:#fff; padding:20px;border-radius:12px; width:min(500px,92vw)}
.modal[hidden]{display:none}
.table{width:100%;border-collapse:collapse}
.table td,.table th{border:1px solid #eee;padding:8px}
.grid-3{display:grid;grid-template-columns:repeat(3,1fr);gap:10px}
.perks{display:flex;gap:10px;justify-content:center}
.footer{border-top:1px solid #eee;margin-top:40px;padding:20px 0;color:#555}
@media (max-width:700px){ .menu{display:none} .grid-3{grid-template-columns:1fr} }
CSS

cat > src/public/js/main.js <<'JS'
(function(){
  const m = document.getElementById('orderModal');
  const form = document.getElementById('orderForm');
  const resBox = document.getElementById('orderResult');
  const pid = document.getElementById('productId');
  document.querySelectorAll('[data-open-order]').forEach(btn=>{
    btn.addEventListener('click', ()=>{
      pid.value = btn.getAttribute('data-product') || '';
      m.hidden = false;
    });
  });
  m?.querySelector('[data-close]')?.addEventListener('click', ()=> m.hidden = true);
  form?.addEventListener('submit', async (e)=>{
    e.preventDefault();
    const data = new FormData(form);
    const payload = Object.fromEntries(data.entries());
    const r = await fetch('/api/order', {
      method:'POST',
      headers: { 'Content-Type':'application/json' },
      body: JSON.stringify(payload)
    });
    const j = await r.json();
    if (j.ok) {
      resBox.textContent = 'Buyurtmangiz qabul qilindi. Admin ko‘rib chiqadi.';
      form.reset(); setTimeout(()=> m.hidden = true, 1200);
    } else {
      resBox.textContent = 'Xatolik. Ma’lumotlarni tekshiring.';
    }
  });
})();
JS

echo "==> Locales..."
cat > src/locales/uz.json <<'JSON'
{
  "nav": { "catalog": "Katalog", "blog": "Blog", "about": "Biz haqimizda" },
  "cta": { "order": "Buyurtma berish", "contact": "Biz bilan bog‘laning" },
  "home": { "headline": "Professional mebel sexi", "sub": "Sifat, tezkor yetkazib berish va individual buyurtma" },
  "form": { "name": "Ism", "phone": "Telefon", "address": "Manzil", "product": "Mahsulot" }
}
JSON
cat > src/locales/ru.json <<'JSON'
{
  "nav": { "catalog": "Каталог", "blog": "Блог", "about": "О нас" },
  "cta": { "order": "Оформить заказ", "contact": "Связаться с нами" },
  "home": { "headline": "Профессиональная мебельная мастерская", "sub": "Качество, быстрая доставка и индивидуальные заказы" },
  "form": { "name": "Имя", "phone": "Телефон", "address": "Адрес", "product": "Товар" }
}
JSON
cat > src/locales/en.json <<'JSON'
{
  "nav": { "catalog": "Catalog", "blog": "Blog", "about": "About" },
  "cta": { "order": "Place Order", "contact": "Contact us" },
  "home": { "headline": "Professional furniture workshop", "sub": "Quality, fast delivery & custom orders" },
  "form": { "name": "Name", "phone": "Phone", "address": "Address", "product": "Product" }
}
JSON

echo "==> scripts/create-admin.js..."
cat > scripts/create-admin.js <<'JS'
import dotenv from 'dotenv';
dotenv.config();
import { connectDB } from '../src/config/db.js';
import User from '../src/models/User.js';
const run = async () => {
  await connectDB(process.env.MONGO_URI);
  const email = process.argv[2] || 'admin@site.uz';
  const pass = process.argv[3] || 'Admin123!';
  const exists = await User.findOne({ email: email.toLowerCase() });
  if (exists) { console.log('Admin already exists'); process.exit(0); }
  const u = new User({ email, password: pass });
  await u.save();
  console.log(`Admin created: ${email} / ${pass}`);
  process.exit(0);
};
run().catch(e=>{ console.error(e); process.exit(1); });
JS

echo "==> README.md..."
cat > README.md <<'MD'
# Mebel Sexi — Node.js + Express + MongoDB (Free-friendly)

- SSR (EJS), SEO meta, i18n (UZ/RU/EN)
- Admin panel (JWT cookie), Products/Categories/Posts/Orders
- CTA modal -> /api/order (admin panelga tushadi)
- Xavfsizlik: helmet, csurf, xss-clean, mongo-sanitize, rate-limit, hpp

## Setup
cp .env.example .env
# .env ni to'ldiring (MongoDB Atlas M0 URI)
npm install
npm run dev

Create admin:
npm run create-admin
# yoki:
node scripts/create-admin.js admin@site.uz StrongPass!234

Open: http://localhost:3000/uz/
Admin: http://localhost:3000/uz/admin/login
MD

echo "==> Tayyor!"
