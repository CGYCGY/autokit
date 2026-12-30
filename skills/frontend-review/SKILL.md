---
name: frontend-review
description: Audits a frontend's theme system against the house rules — semantic tokens only, one ThemeProvider, dark-mode contrast, Tailwind config alignment. Use when the user wants the theme, dark mode or styling of a React + Tailwind app reviewed.
allowed-tools: Read, Grep, Glob, Bash
---

# Frontend Review

House rules for theming in React + Tailwind projects. Report each violation with `file:line`, grouped by severity.

## Rules

**One theme owner.** A single ThemeProvider, mounted above the router so login and error pages are themed too. Theme state and the DOM update live only there: a toggle button calls the provider's function, and no component branches on dark/light inline or imports theme colours directly.

**The toggle sets both** `data-theme` and the `.dark` class on `<html>`, for Tailwind compatibility.

**Semantic tokens only.** Component files contain no palette classes (`text-gray-500`, `bg-slate-900`, `border-red-200`, …) and no `dark:` prefix. Every colour is a CSS variable defined in one stylesheet under `:root` and `[data-theme="dark"], .dark`, and `theme.extend.colors` points at those variables (`hsl(var(--primary))`), never at hex or rgb.

| Need | Token |
|---|---|
| Text: primary / muted / brand | `text-foreground` / `text-muted-foreground` / `text-primary` |
| Background: page / card / subtle | `bg-background` / `bg-card` / `bg-secondary` |
| Border: divider / input | `border-border` or `bg-border` / `border-input` |
| Hover | `hover:bg-secondary`, `hover:text-foreground` |

**Dark-mode contrast is WCAG AA** against the background the text sits on: 4.5:1, or 3:1 for large text (18px+, or 14px+ bold). Screen the dark tokens by HSL lightness first: `--foreground` and `--card-foreground` ≥ 85%, `--secondary-foreground` ≥ 80%, `--muted-foreground` ≥ 60%, any other foreground token ≥ 55%, `--border` ≥ 25% (so cards separate from the page). It usually fails on sidebar nav text, small uppercase section labels, card subtitles, logo text, placeholders and disabled states.

**Config agrees in three places:**

| ThemeProvider sets | `tailwind.config` `darkMode` | CSS selector |
|---|---|---|
| `.dark` class | `["class"]` | `.dark` |
| `data-theme` | `["selector", '[data-theme="dark"]']` | `[data-theme="dark"]` |
| both (the house default) | `["class"]` | `[data-theme="dark"], .dark` |

This table is Tailwind v3. A v4 project may have no `tailwind.config`: there the same agreement is between the provider, `@custom-variant dark` and the CSS selector, and a missing config file is not a finding.

## Severity

- **Critical** — the toggle is broken: class/attribute mismatch, config misaligned, provider missing
- **Warning** — palette classes or `dark:` in components, contrast below AA, pages rendered outside the provider
- **Info** — borderline contrast (4.5–5:1), minor token inconsistency
