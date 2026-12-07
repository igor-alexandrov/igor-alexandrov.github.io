/** @type {import('tailwindcss').Config} */
module.exports = {
  content: [
    "./_layouts/**/default.html",
    "./_layouts/**/page.html",
    "./_layouts/**/post.html",
    "./_includes/**/*.html",
    "./demos/**/*.html",
    "*.html"
  ],
  theme: {
    extend: {
      typography: () => ({
        DEFAULT: {
          css: {
            "--tw-prose-body": "var(--text)",
            "--tw-prose-headings": "var(--ink)",
            "--tw-prose-lead": "var(--text)",
            "--tw-prose-links": "var(--ink)",
            "--tw-prose-bold": "var(--ink)",
            "--tw-prose-counters": "var(--quiet)",
            "--tw-prose-bullets": "var(--rule)",
            "--tw-prose-hr": "var(--line)",
            "--tw-prose-quotes": "var(--text)",
            "--tw-prose-quote-borders": "var(--accent)",
            "--tw-prose-captions": "var(--quiet)",
            "--tw-prose-code": "var(--ink)",
            "--tw-prose-th-borders": "var(--rule)",
            "--tw-prose-td-borders": "var(--line)",
            a: {
              fontWeight: "inherit",
              textDecorationThickness: "1px",
              textUnderlineOffset: "4px",
              "&:hover": {
                textDecorationThickness: "2px",
              },
            },
          },
        },
      }),
    },
  },
  plugins: [
    // postcss(),
    // require("@tailwindcss/typography"),
    // require("@tailwindcss/forms"),
    // require("@tailwindcss/aspect-ratio"),
  ],
};
