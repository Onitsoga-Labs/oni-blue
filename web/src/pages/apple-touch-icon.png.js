import sharp from 'sharp';
import icon from '../../../branding/logo/oni-blue-app-icon.svg?raw';

export const GET = async () =>
  new Response(await sharp(Buffer.from(icon)).resize(180, 180).png().toBuffer(), { headers: { 'content-type': 'image/png' } });
