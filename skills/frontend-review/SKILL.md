---
name: frontend-review
description: Audits a frontend's theme system against the house rules — semantic tokens only, one ThemeProvider, dark-mode contrast, Tailwind config alignment. Use when the user wants the theme, dark mode or styling of a React + Tailwind app reviewed.
allowed-tools: Read, Grep, Glob, Bash
---

# Frontend Review

House rules for theming in React + Tailwind projects. Report each violation with `file:line`, grouped by severity.

## Rules

**One theme owner.** A single ThemeProvider, mounted above the router so login and error pages are themed too. No other component sets or toggles the theme, and none branches on dark/light inline.

**The toggle sets both** `data-theme` on `<html>` and the `.dark` class; Tailwind needs the class, the CSS variables key off the attribute.

**Semantic tokens only.** Component files contain no palette classes (`text-gray-500`, `bg-slate-900`, `border-red-200`, …) and no `dark:` prefix. Every colour is a CSS variable defined in one stylesheet under `:root` and `[data-theme="dark"], .dark`, and `theme.extend.colors` points at those variables (`hsl(var(--primary))`), never at hex or rgb.

| Need | Token |
|---|---|
| Text: primary / muted / brand | `text-foreground` / `text-muted-foreground` / `text-primary` |
| Background: page / card / subtle | `bg-background` / `bg-card` / `bg-secondary` |
| Border: divider / input | `border-border` / `border-input` |
| Hover | `hover:bg-secondary`, `hover:text-foreground` |

**Dark-mode contrast is WCAG AA**, checked from the HSL lightness of the dark tokens: `--foreground` and `--card-foreground` ≥ 85%, `--secondary-foreground` ≥ 80%, `--muted-foreground` ≥ 60%, `--border` ≥ 25% (so cards separate from the page). It usually fails on sidebar nav text, small uppercase section labels, card subtitles, placeholders and disabled states.

**Config agrees in three places:**

| ThemeProvider sets | `tailwind.config` `darkMode` | CSS selector |
|---|---|---|
| `.dark` class | `["class"]` | `.dark` |
| `data-theme` | `["selector", '[data-theme="dark"]']` | `[data-theme="dark"]` |
| both (the house default) | `["class"]` | `[data-theme="dark"], .dark` |

## Severity

- **Critical** — the toggle is broken: class/attribute mismatch, config misaligned, provider missing or below the router
- **Warning** — palette classes or `dark:` in components, contrast below AA
- **Info** — borderline contrast (4.5–5:1), minor token inconsistency
