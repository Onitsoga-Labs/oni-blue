import iconSvg from '../../../branding/logo/oni-blue-app-icon-small.svg?raw';

// The tab icon: the app icon's tile and comets without the ring, a little bigger (owner, 2026-12-05)
export const ringless = iconSvg.replace(/<path class="ring"[^>]*\/>/g, '').replace('scale(0.86)', 'scale(1.1)');
if (ringless === iconSvg || /class="ring"/.test(ringless)) throw new Error('branding/logo/oni-blue-app-icon-small.svg changed shape; update the favicon in lib/favicon.js');
