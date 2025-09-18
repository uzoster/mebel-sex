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
