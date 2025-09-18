export const seo = (meta={}) => (req, res, next) => {
  res.locals.meta = {
    title: meta.title || 'Mebel sexi',
    description: meta.description || 'Sifatli mebellar. Individual buyurtma.',
    keywords: meta.keywords || 'mebel, divan, stol, shkaf',
    url: `${process.env.BASE_URL}${req.originalUrl}`
  };
  next();
};
