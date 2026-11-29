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
            "--tw-prose-body": "var(--color-ink)",
            "--tw-prose-headings": "var(--color-ink)",
            "--tw-prose-lead": "var(--color-ink-soft)",
            "--tw-prose-links": "var(--color-ink)",
            "--tw-prose-bold": "var(--color-ink)",
            "--tw-prose-counters": "var(--color-muted)",
            "--tw-prose-bullets": "var(--color-faint)",
            "--tw-prose-hr": "var(--color-rule)",
            "--tw-prose-quotes": "var(--color-ink-soft)",
            "--tw-prose-quote-borders": "var(--color-accent)",
            "--tw-prose-captions": "var(--color-muted)",
            "--tw-prose-code": "var(--color-ink)",
            "--tw-prose-th-borders": "var(--color-rule)",
            "--tw-prose-td-borders": "var(--color-rule)",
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
