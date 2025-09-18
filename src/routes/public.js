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
