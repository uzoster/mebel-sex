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
