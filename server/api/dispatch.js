// Dispatch API requests through one Vercel serverless function.
const routes = {
  'cloudinary-sign': () => import('../handlers/cloudinary-sign.js'),
  'login': () => import('../handlers/login.js'),
  'password-reset': () => import('../handlers/password-reset.js'),
  'register': () => import('../handlers/register.js'),
  'accidents/assign': () => import('../handlers/accidents/assign.js'),
  'accidents/create': () => import('../handlers/accidents/create.js'),
  'accidents/status': () => import('../handlers/accidents/status.js'),
  'applications/approve': () => import('../handlers/applications/approve.js'),
  'applications/photos': () => import('../handlers/applications/photos.js'),
  'applications/reject': () => import('../handlers/applications/reject.js'),
  'payments/callback': () => import('../handlers/payments/callback.js'),
  'payments/create': () => import('../handlers/payments/create.js'),
  'payments/page': () => import('../handlers/payments/page.js'),
};

export default async function handler(req, res) {
  const pathname = new URL(req.url, 'http://localhost').pathname;
  const route = typeof req.query?.route === 'string'
    ? req.query.route.replace(/^\/+|\/+$/g, '')
    : pathname.replace(/^\/api\//, '').replace(/\/$/, '');
  if (!Object.hasOwn(routes, route)) {
    return res.status(404).json({ error: 'Route not found.' });
  }
  try {
    const { default: routeHandler } = await routes[route]();
    return await routeHandler(req, res);
  } catch (error) {
    console.error('API dispatch failed', error);
    if (!res.headersSent) return res.status(500).json({ error: 'Internal server error.' });
  }
}
