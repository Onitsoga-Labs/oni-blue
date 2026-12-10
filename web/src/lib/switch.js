// The "switching" pages, one per place people come from (pages/switch/[from].astro). Their
// link previews (lib/og.js) use the same heading and lead.
export const SWITCH = [
  {
    from: 'windows',
    name: 'From Windows',
    heading: 'Switching from Windows to Linux',
    section: 'Coming from Windows',
    description: 'Moving from Windows to Linux with Oni Blue: where the Start menu, taskbar, File Explorer, Task Manager and your shortcuts are, and what works differently.',
    lead: 'Familiar places, familiar shortcuts, and an app store. This is where everything is.',
  },
  {
    from: 'mac',
    name: 'From a Mac',
    heading: 'Switching from a Mac to Linux',
    section: 'Coming from a Mac',
    description: 'Moving from macOS to Linux with Oni Blue: Spotlight, Mission Control, Finder, the Dock and Mac shortcuts, and what works differently.',
    lead: 'The ⌘ key works as Super, there’s a dock, and Your Style can make shortcuts behave like a Mac’s.',
    // The preview's font has no ⌘
    cardLead: 'The Command key works as Super, there’s a dock, and Your Style can make shortcuts behave like a Mac’s.',
  },
  {
    from: 'linux',
    name: 'From another Linux',
    heading: 'Coming from another Linux to an atomic desktop',
    section: 'Coming from another Linux',
    description: 'What a Linux user should know about Oni Blue: image-based updates, dnf on top of the image, Flatpak and Homebrew, Hyprland’s Lua config, fish and uwsm.',
    lead: 'It’s Fedora underneath, delivered as whole images. These are the parts that differ from a classic distro.',
  },
];
