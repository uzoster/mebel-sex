import { Router } from 'express';
import { body, validationResult } from 'express-validator';
import { prisma } from '../config/prisma.js';
import { csrfProtection } from '../middleware/csrf.js';

const r = Router();

r.post('/order',
  csrfProtection,
  body('name').isLength({min:2,max:100}),
  body('phone').isLength({min:6,max:30}),
  body('address').isLength({min:3,max:200}),
  async (req,res)=>{
    try {
      const errors = validationResult(req);
      if (!errors.isEmpty()) return res.status(400).json({ ok:false, errors:errors.array() });

      // product maydoni ixtiyoriy: mavjud bo'lmasa yoki topilmasa -> null
      let productId = null;
      if (req.body.product !== undefined && req.body.product !== '') {
        const pid = parseInt(req.body.product, 10);
        if (Number.isInteger(pid)) {
          const exists = await prisma.product.findUnique({ where: { id: pid }, select: { id: true } });
          if (exists) productId = pid; // faqat mavjud bo'lsa FK qo'yamiz
        }
      }

      await prisma.order.create({
        data:{
          name: req.body.name,
          phone: req.body.phone,
          address: req.body.address,
          productId
        }
      });
      res.json({ ok:true });
    } catch (e) {
      console.error(e);
      res.status(500).json({ ok:false, error:'Server error' });
    }
});

export default r;
