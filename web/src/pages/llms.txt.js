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
- [Download](${url('/download/')}): installer ISOs (x86_64) from the last 7 days, with checksums
- [Features](${url('/features/')}): what comes with it
- [Welcome guide](${url('/guide/')}): how it works, for people new to Linux
- [Switching from Windows](${url('/switch/windows/')})
- [Switching from a Mac](${url('/switch/mac/')})
- [Coming from another Linux](${url('/switch/linux/')})

## Source
- [GitHub repository](${GITHUB})
`);
};
