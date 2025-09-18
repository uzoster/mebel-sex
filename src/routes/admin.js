import { Router } from 'express';
import { body, validationResult } from 'express-validator';
import { authGuard, setAuthCookie, clearAuthCookie } from '../middleware/auth.js';
import { prisma } from '../config/prisma.js';
import bcrypt from 'bcrypt';
import { makeSlug } from '../utils/slugify.js';
import { ensureUniqueSlug } from '../utils/unique.js';
import { upload } from '../middleware/upload.js';
import { csrfProtection } from '../middleware/csrf.js';

const r = Router();

/* ---------- AUTH ---------- */
r.get('/:lang/admin/login', csrfProtection, (req,res)=> {
  res.locals.csrfToken = req.csrfToken();
  res.render('admin/login', {err:null});
});
r.post('/:lang/admin/login',
  csrfProtection,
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
r.post('/:lang/admin/logout', csrfProtection, authGuard, (req,res)=>{ clearAuthCookie(res); res.redirect(`/${req.params.lang}/admin/login`); });

/* ---------- DASHBOARD ---------- */
r.get('/:lang/admin', csrfProtection, authGuard, async (req,res)=>{
  res.locals.csrfToken = req.csrfToken();
  const [orders, products, posts] = await Promise.all([
    prisma.order.count(),
    prisma.product.count(),
    prisma.post.count()
  ]);
  res.render('admin/dashboard', { counts: { orders, products, posts } });
});

/* ---------- CATEGORIES ---------- */
r.get('/:lang/admin/categories', csrfProtection, authGuard, async (req,res)=> {
  res.locals.csrfToken = req.csrfToken();
  const categories = await prisma.category.findMany({ orderBy:{createdAt:'desc'} });
  res.render('admin/categories', { categories });
});
r.post('/:lang/admin/categories', csrfProtection, authGuard, async (req,res)=>{
  const slugBase = makeSlug(req.body.name_uz);
  const finalSlug = await ensureUniqueSlug('category', slugBase);
  await prisma.category.create({
    data: { slug: finalSlug, name: { uz:req.body.name_uz, ru:req.body.name_ru, en:req.body.name_en } }
  });
  res.redirect(`/${req.params.lang}/admin/categories`);
});
r.post('/:lang/admin/categories/:id/delete', csrfProtection, authGuard, async (req,res)=>{
  await prisma.category.delete({ where: { id: Number(req.params.id) } });
  res.redirect(`/${req.params.lang}/admin/categories`);
});

/* ---------- PRODUCTS ---------- */
r.get('/:lang/admin/products', csrfProtection, authGuard, async (req,res)=>{
  res.locals.csrfToken = req.csrfToken();
  const [products, categories] = await Promise.all([
    prisma.product.findMany({ include:{ category:true }, orderBy:{createdAt:'desc'} }),
    prisma.category.findMany({ orderBy:{createdAt:'desc'} })
  ]);
  res.render('admin/products', { products, categories });
});
r.post('/:lang/admin/products',
  authGuard,
  upload.array('imagesFiles', 10),   // 1) fayllarni qabul qilamiz
  csrfProtection,                    // 2) keyin CSRF tekshiruv
  async (req,res)=>{
    try {
      const slugBase = makeSlug(req.body.title_uz);
      const finalSlug = await ensureUniqueSlug('product', slugBase);

      const catId = Number(req.body.category);
      const cat = await prisma.category.findUnique({ where: { id: catId } });
      if (!cat) return res.status(400).send('Kategoriya topilmadi. Avval kategoriya yarating yoki to‘g‘ri tanlang.');

      const uploaded = (req.files || []).map(f => `/static/uploads/${f.filename}`);
      const typed = (req.body.images || '').split(',').map(s=>s.trim()).filter(Boolean);
      const allImages = [...uploaded, ...typed];

      await prisma.product.create({
        data: {
          slug: finalSlug,
          title: { uz:req.body.title_uz, ru:req.body.title_ru, en:req.body.title_en },
          description: { uz:req.body.desc_uz, ru:req.body.desc_ru, en:req.body.desc_en },
          categoryId: catId,
          price: req.body.price ? Number(req.body.price) : null,
          material: req.body.material || null,
          images: allImages
        }
      });
      res.redirect(`/${req.params.lang}/admin/products`);
    } catch (e) {
      console.error(e);
      res.status(500).send('Mahsulotni yaratishda xatolik.');
    }
});
r.post('/:lang/admin/products/:id/delete', csrfProtection, authGuard, async (req,res)=>{
  await prisma.product.delete({ where: { id: Number(req.params.id) } });
  res.redirect(`/${req.params.lang}/admin/products`);
});

/* ---------- ORDERS ---------- */
r.get('/:lang/admin/orders', csrfProtection, authGuard, async (req,res)=>{
  res.locals.csrfToken = req.csrfToken();
  const orders = await prisma.order.findMany({
    orderBy:{createdAt:'desc'},
    include:{ product:true }
  });
  res.render('admin/orders', { orders });
});
r.post('/:lang/admin/orders/:id/delete', csrfProtection, authGuard, async (req,res)=>{
  await prisma.order.delete({ where: { id: Number(req.params.id) } });
  res.redirect(`/${req.params.lang}/admin/orders`);
});

/* ---------- POSTS ---------- */
r.get('/:lang/admin/posts', csrfProtection, authGuard, async (req,res)=>{
  res.locals.csrfToken = req.csrfToken();
  const posts = await prisma.post.findMany({ orderBy:{createdAt:'desc'} });
  res.render('admin/posts', { posts });
});
r.post('/:lang/admin/posts',
  authGuard,
  upload.single('coverFile'),
  csrfProtection,
  async (req,res)=>{
    try {
      const slugBase = makeSlug(req.body.title_uz);
      const finalSlugPost = await ensureUniqueSlug('post', slugBase);
      const coverPath = req.file ? `/static/uploads/${req.file.filename}` : (req.body.cover || null);

      await prisma.post.create({
        data:{
          slug: finalSlugPost,
          title: { uz:req.body.title_uz, ru:req.body.title_ru, en:req.body.title_en },
          bodyMd: { uz:req.body.body_uz, ru:req.body.body_ru, en:req.body.body_en },
          cover: coverPath,
          published: req.body.published === 'on'
        }
      });
      res.redirect(`/${req.params.lang}/admin/posts`);
    } catch (e) {
      console.error(e);
      res.status(500).send('Post yaratishda xatolik.');
    }
});

export default r;
