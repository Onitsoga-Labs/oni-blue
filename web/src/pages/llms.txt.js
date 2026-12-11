import { GITHUB } from '../lib/site.js';

// A plain summary for AI assistants that read the site (llmstxt.org)
export const GET = ({ site }) => {
  const url = (path) => new URL(path, site).href;
  return new Response(`# Oni Blue

> A free atomic Linux desktop from Onitsoga Labs: Fedora Silverblue with Universal Blue's
> Homebrew, Hyprland and Dux Modular Shell. Image-based updates that can be rolled back.
> The DX edition (developer tools) is available and very experimental (expect breakage; use a spare PC or VM); nightly x86_64 and ARM builds.

## Pages
- [Home](${url('/')}): what Oni Blue is
- [Download](${url('/download/')}): the newest installer ISO of each, with its checksum: x86_64 PCs with AMD or Intel graphics, x86_64 PCs with NVIDIA (GTX 16, RTX 20 and newer; GTX 900 and 10 series, not yet tested on real NVIDIA cards) and ARM PCs that boot with UEFI
- [Features](${url('/features/')}): what comes with it
- [Welcome guide](${url('/guide/')}): how it works, for people new to Linux
- [Switching from Windows](${url('/switch/windows/')})
- [Switching from a Mac](${url('/switch/mac/')})
- [Coming from another Linux](${url('/switch/linux/')})
- [Contact](${url('/contact/')}): a form that emails the team; bug reports go to GitHub issues
- [Privacy](${url('/privacy/')}): what the site counts with Pirsch (no cookies, no IP addresses kept) and every event it sends

## Source
- [GitHub repository](${GITHUB})
`);
};
