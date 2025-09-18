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
