import { auth, db } from './firebase.js';

export function setCors(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET,POST,OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type,Authorization');
}

export function sendJson(res, status, data) {
  setCors(res);
  res.status(status).json(data);
}

export function handleOptions(req, res) {
  if (req.method === 'OPTIONS') {
    setCors(res);
    res.status(204).end();
    return true;
  }
  return false;
}

export async function readJsonBody(req) {
  if (req.body && typeof req.body === 'object') return req.body;
  if (typeof req.body === 'string' && req.body.length > 0) {
    return JSON.parse(req.body);
  }
  const chunks = [];
  for await (const chunk of req) {
    chunks.push(chunk);
  }
  const raw = Buffer.concat(chunks).toString('utf8');
  return raw ? JSON.parse(raw) : {};
}

export async function verifyAuth(req, allowedRoles = []) {
  const header = req.headers.authorization || '';
  const match = header.match(/^Bearer\s+(.+)$/i);
  if (!match) {
    const err = new Error('Missing Authorization header.');
    err.statusCode = 401;
    throw err;
  }

  let decoded;
  try {
    decoded = await auth.verifyIdToken(match[1]);
  } catch {
    const err = new Error('Invalid or expired auth token.');
    err.statusCode = 401;
    throw err;
  }

  const userSnap = await db.collection('users').doc(decoded.uid).get();
  if (!userSnap.exists) {
    const err = new Error('User profile not found.');
    err.statusCode = 403;
    throw err;
  }

  const userData = userSnap.data();
  if (allowedRoles.length > 0 && !allowedRoles.includes(userData.role)) {
    const err = new Error('Forbidden for your role.');
    err.statusCode = 403;
    throw err;
  }

  return { uid: decoded.uid, user: userData };
}

export function handleError(res, err) {
  const status = err.statusCode || 500;
  const message = status >= 500 ? 'Internal server error.' : err.message;
  if (status >= 500) {
    console.error(err);
  }
  sendJson(res, status, { error: message });
}
