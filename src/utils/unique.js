import { prisma } from '../config/prisma.js';

/** Model bo'yicha noyob slug qaytaradi: 'product' | 'category' | 'post' */
export const ensureUniqueSlug = async (model, baseSlug) => {
  let slug = baseSlug;
  let i = 1;
  const exists = async (s) => {
    if (model === 'product') return prisma.product.findUnique({ where:{ slug:s }, select:{ id:true } });
    if (model === 'category') return prisma.category.findUnique({ where:{ slug:s }, select:{ id:true } });
    if (model === 'post') return prisma.post.findUnique({ where:{ slug:s }, select:{ id:true } });
    throw new Error('Unsupported model for ensureUniqueSlug');
  };
  while (await exists(slug)) {
    i += 1;
    slug = `${baseSlug}-${i}`;
  }
  return slug;
};
