// The contact form's topics, shared by the page (src/pages/contact.astro) and the Worker
// (worker/contact.js), which puts the label in the email's subject.
export const TOPICS = [
  { id: 'question', label: 'Question', icon: 'question', hint: 'Ask away. Add your email below so we can answer.' },
  { id: 'idea', label: 'Idea', icon: 'lightbulb', hint: 'What would make ONI BLUE better for you?' },
  { id: 'problem', label: 'Problem', icon: 'warning-circle', hint: 'What happened, and what did you expect? Your PC’s model and graphics card help.' },
  { id: 'other', label: 'Other', icon: 'chat-circle-dots', hint: 'Anything at all.' },
];

export const MESSAGE_MIN = 5;
export const MESSAGE_MAX = 4000;
