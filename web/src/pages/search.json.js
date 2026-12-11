// What the site's launcher searches (Base.astro → dialog.launcher), built with the site:
// its pages and places, the questions people ask, and every keyboard shortcut and ujust
// command the OS has, read from the OS's own files (lib/os.js). check-sync.mjs checks
// that every place here exists.
import { fullGuide } from '../lib/guide.js';
import { FAQ } from '../lib/faq.js';
import { SHORTCUTS, UJUST } from '../lib/os.js';

const plain = (html) => html.replace(/<[^>]+>/g, '').replace(/&amp;/g, '&').replace(/&#39;|&rsquo;/g, '’').replace(/&quot;/g, '"');

export const PLACES = [
  ['Home', '/', 'A calm, beautiful Linux that just works'],
  ['Now: the desktop', '/#now', 'Every part of the desktop, and how to make it yours'],
  ['What does this do?', '/#desktop', 'The real desktop, part by part'],
  ['Make it yours', '/#yours', 'Wallpaper, colors, glass, the bar, the dock and every shortcut'],
  ['Where did everything go?', '/#finder', 'What you used on Windows, a Mac or another Linux, and where it is now'],
  ['Next: updates', '/#next', 'Three versions, so an update can’t strand you'],
  ['Before: the way back', '/#before', 'Rolling back, safe mode, starting your settings over'],
  ['Questions people ask', '/#faq', 'What Oni Blue is, apps, ARM, NVIDIA, privacy, everyday use'],
  ['Features', '/features/', 'Everything that comes with Oni Blue'],
  ['The desktop', '/features/#desktop', 'Hyprland, Dux Modular Shell, gestures, Your Style'],
  ['Built to be hard to break', '/features/#safety', 'Read-only image, rollback, safe mode, disk and memory protection'],
  ['Security and privacy', '/features/#security', 'Signed updates, disk encryption, PIN, the Security app'],
  ['Apps', '/features/#apps', 'Bazaar, Gear Lever, Homebrew'],
  ['Developers and AI (DX)', '/features/#developers', 'Containers, virtual machines, Ghostty, AI tools'],
  ['Editions', '/features/#editions', 'Oni Blue DX and Oni Blue'],
  ['Download', '/download/', 'Pick your computer, graphics and edition, get the right installer'],
  ['Very experimental: what that means', '/download/#experimental', 'Try it at your own risk, on a spare PC or in a virtual machine'],
  ['Put it on a USB stick', '/download/#usb', 'Check the download, write it, boot from it'],
  ['Switch from another bootc system', '/download/#switch', 'One command on Bluefin, Aurora or Bazzite'],
  ['After you install', '/download/#updates', 'Updates, and how each build is made'],
  ['Welcome guide', '/guide/', 'What Oni Blue is and how to use it'],
  ['Switching from Windows', '/switch/windows/', 'Start menu, taskbar, File Explorer, Task Manager'],
  ['Switching from a Mac', '/switch/mac/', 'Spotlight, Mission Control, Finder, the Dock'],
  ['Coming from another Linux', '/switch/linux/', 'Image-based updates, Flatpak and Homebrew, Hyprland’s Lua config'],
  ['Progress', '/board/', 'The public board: what we’re working on'],
  ['Contact', '/contact/', 'Write to us: questions, ideas and problems'],
  ['Privacy', '/privacy/', 'What this site counts with Pirsch, without cookies or IP addresses'],
];

export function GET() {
  const items = [
    ...PLACES.map(([title, url, text]) => ({ kind: 'page', title, text, url })),
    ...fullGuide().sections.map((s) => ({ kind: 'page', title: plain(s.title), text: 'In the welcome guide', url: `/guide/#${s.id}` })),
    ...FAQ.map(([title, text], i) => ({ kind: 'faq', title, text, url: `/#faq-${i + 1}` })),
    ...SHORTCUTS.map(({ keys, what }) => ({ kind: 'key', title: what, keys })),
    ...UJUST.map(({ name, what }) => ({ kind: 'cmd', title: `ujust ${name}`, text: what })),
  ];
  return new Response(JSON.stringify(items), { headers: { 'Content-Type': 'application/json; charset=utf-8' } });
}
