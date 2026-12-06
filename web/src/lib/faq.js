// Questions people ask: on the home page, in its FAQPage data and in the site's launcher.
export const FAQ = [
  ['What is Oni Blue?', 'An atomic Linux desktop in the Universal Blue family. Fedora Silverblue and Universal Blue’s Homebrew underneath, with a Hyprland desktop powered by Dux Modular Shell (DMS) on top.'],
  ['Is this a new Linux distro?', 'Sort of. It’s Fedora Silverblue underneath. We change the desktop and defaults, and Fedora and Universal Blue do the heavy lifting.'],
  ['Can I install normal Linux apps?', 'Yes. Flatpaks through the Bazaar app store, AppImages through Gear Lever, command-line tools through Homebrew, and Fedora packages in a toolbox container (the Toolbox app). Things that need root, like a VPN, come from the system: a ujust command or rpm-ostree install.'],
  ['What if an update breaks something?', 'Restart, hold Shift to see the boot menu, and pick the previous version. If a new version can’t start properly, your PC goes back by itself. Your files are never touched.'],
  ['What if my desktop settings break something?', 'Rolling back covers the system, not your own settings. Pick “Oni Blue (safe mode)” at the login screen for a clean desktop with your settings untouched, then run ujust reset-desktop to start your settings over. It keeps a backup.'],
  ['How is this different from other Hyprland setups?', 'Most are install scripts on a traditional distro that updates package by package. Oni Blue is a whole Hyprland desktop on an image-based system that’s much harder to break.'],
  ['Does it run on ARM?', 'The system is built every night for x86_64 and ARM. The installer image is x86_64 for now; on ARM, switch from another bootc system. Support for ARM laptops still depends on the model.'],
  ['What does it share about me?', 'Nothing, unless you say so. Everything that shares data starts off. The installer lists every privacy choice, and the command “ujust privacy” shows them again later.'],
  ['Is it ready for everyday use?', 'Not yet. Oni Blue is very experimental: it changes every day, and things will break, sometimes badly. Nightly builds boot in a test machine before they reach you, but that catches only some problems. Try it on a spare PC or in a virtual machine, at your own risk, and keep a backup of anything you care about.'],
];
