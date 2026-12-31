import crypto from 'node:crypto';
import {
  handleError,
  handleOptions,
  readJsonBody,
  sendJson,
  verifyAuth,
} from '../lib/http.js';

export default async function handler(req, res) {
  if (handleOptions(req, res)) return;
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed.' });
  }

  try {
    await verifyAuth(req, ['customer', 'company', 'truck']);

    const cloudName = process.env.CLOUDINARY_CLOUD_NAME;
    const apiKey = process.env.CLOUDINARY_API_KEY;
    const apiSecret = process.env.CLOUDINARY_API_SECRET;
    if (!cloudName || !apiKey || !apiSecret) {
      return sendJson(res, 500, { error: 'Cloudinary is not configured on the server.' });
    }

    const body = await readJsonBody(req);
    const folderRaw = String(body.folder || 'car_insurance').trim();
    const folder = folderRaw.replace(/[^a-zA-Z0-9/_-]/g, '').slice(0, 64) || 'car_insurance';
    const timestamp = Math.floor(Date.now() / 1000);

    const paramsToSign = `folder=${folder}&timestamp=${timestamp}${apiSecret}`;
    const signature = crypto.createHash('sha1').update(paramsToSign).digest('hex');

    return sendJson(res, 200, {
      cloudName,
      apiKey,
      timestamp,
      folder,
      signature,
    });
  } catch (err) {
    return handleError(res, err);
  }
}
