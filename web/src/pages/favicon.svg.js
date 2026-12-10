import { ringless } from '../lib/favicon.js';

// The tab icon as a file, so crawlers can fetch it and pages don't each carry 15 KB of it
export const GET = () => new Response(ringless, { headers: { 'content-type': 'image/svg+xml' } });
