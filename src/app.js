import express from 'express';
import path from 'path';
import cookieParser from 'cookie-parser';
import compression from 'compression';
import methodOverride from 'method-override';
import morgan from 'morgan';
import ejsMate from 'ejs-mate';
import i18n from './config/i18n.js';
import { security } from './middleware/security.js';
import { localeFromUrl } from './middleware/locale.js';
import publicRoutes from './routes/public.js';
import adminRoutes from './routes/admin.js';
import apiRoutes from './routes/api.js';
import { sitemapXml } from './utils/sitemap.js';
import { csrfProtection } from './middleware/csrf.js';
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

// EJS engine (layouts uchun)
app.engine('ejs', ejsMate);
app.set('view engine', 'ejs');
app.set('views', path.join(process.cwd(), 'src', 'views'));
app.use('/static', express.static(path.join(process.cwd(),'src','public')));

app.use(localeFromUrl);

// GET/HEAD/OPTIONS da csurf ni ishga tushirib, token funksiyasini mavjud qilamiz
app.use((req, res, next) => {
  if (['GET','HEAD','OPTIONS'].includes(req.method)) {
    return csrfProtection(req, res, () => {
      // GETlarda tokenni locals ga qo'yib beramiz
      try { res.locals.csrfToken = req.csrfToken(); } catch {}
      res.locals.t = req.__.bind(req);
      res.locals.request = req;
      if (!res.locals.meta) {
        res.locals.meta = {
          title: 'Mebel sexi',
          description: 'Sifatli mebellar — individual buyurtma, tezkor yetkazib berish.',
          keywords: 'mebel, divan, stol, shkaf, buyurtma',
          url: (process.env.BASE_URL || '') + req.originalUrl
        };
      }
      next();
    });
  }
  // POST/PATCH/DELETE larda token locals'ini keyin, route darajasida to'ldiramiz
  res.locals.t = req.__.bind(req);
  res.locals.request = req;
  if (!res.locals.meta) {
    res.locals.meta = {
      title: 'Mebel sexi',
      description: 'Sifatli mebellar — individual buyurtma, tezkor yetkazib berish.',
      keywords: 'mebel, divan, stol, shkaf, buyurtma',
      url: (process.env.BASE_URL || '') + req.originalUrl
    };
  }
  next();
});

// Routes
app.use('/', publicRoutes);
app.use('/', adminRoutes);
app.use('/api', apiRoutes);

// SEO files
const baseUrl = process.env.BASE_URL || '';
app.get('/robots.txt', (req,res)=>{
  res.type('text/plain').send(`User-agent: *\nAllow: /\nSitemap: ${baseUrl}/sitemap.xml`);
});
app.get('/sitemap.xml', async (req,res)=>{
  res.type('application/xml').send(await sitemapXml());
});

export default app;
