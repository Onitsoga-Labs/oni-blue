import { CARDS, card } from '../../lib/og.js';

// Each page's link preview picture (lib/og.js), drawn at build time
export const getStaticPaths = () => Object.keys(CARDS).map((name) => ({ params: { card: name } }));

export const GET = async ({ params }) => new Response(await card(params.card), { headers: { 'content-type': 'image/jpeg' } });
