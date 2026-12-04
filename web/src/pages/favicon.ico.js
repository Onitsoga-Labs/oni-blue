import sharp from 'sharp';
import icon from '../../../branding/logo/oni-blue-app-icon-small.svg?raw';

// For the browsers and crawlers that ask for /favicon.ico; a PNG inside is accepted
export const GET = async () =>
  new Response(await sharp(Buffer.from(icon)).resize(48, 48).png().toBuffer(), { headers: { 'content-type': 'image/x-icon' } });
