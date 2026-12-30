---
name: funnel-review
description: Audits a Malaysian property landing page's sales funnel from its source — CTA variety and tracking, mobile conversion elements, unverified claims, cross-sell. Use when the user wants a landing page's funnel, CTAs or conversion path reviewed.
argument-hint: [project-directory]
allowed-tools: Read, Grep, Glob, Bash
---

# Funnel Review

Review the page source in the given directory (default: cwd; any framework) as a conversion funnel. Report a section-by-section flow map, the CTA inventory (text, URL, position), then findings with `file:line`, then recommendations ordered by conversion impact.

## Market facts

- WhatsApp is the primary conversion channel; a form is the fallback for sessions where WhatsApp is unavailable, so a page with no form at all is a finding.
- The mobile sticky bar (fixed bottom, a Call or WhatsApp link or both, hidden on desktop) is the highest-impact mobile element. Missing is critical. No sticky bar and no floating WhatsApp button means mobile has no passive conversion path.
- Every section either builds desire or captures the lead. A purely decorative section is a friction risk.

## What counts as a finding

**Flow.** Value section → CTA strip, alternating (AIDA). Flag two consecutive value sections with no CTA between them, a page that ends without a closing CTA, and a nav with no conversion button visible on scroll (on desktop, one behind a hamburger does not count).

**CTA wording.** Good is three or more message types: value-access ("Download E-Brochure", "Get Price List"), action-intent ("WhatsApp Now", "Book Site Visit"), soft-commitment ("Enquire Now"). Repetitive is more than 60% sharing one verb, no value-access CTA at all, or fewer than 3 distinct texts across more than 5 CTAs: the same label everywhere causes banner blindness and ignores that researchers and ready buyers want different things.

**Attribution.** Each major CTA strip, and the nav button, gets its own tracked URL (`wa.link`, `bit.ly`, UTM). All CTAs on one URL means nobody can tell which section converts. Different `wa.link` shortlinks to the same number count as distinct.

**Mobile.** Sticky bar and floating button present, the floating one at every scroll position, not fighting each other or a cookie banner for z-index; CTA touch targets ≥ 44px and not clipped in a fixed-width container.

**Content accuracy.** Placeholders left in (`+60123456789`, `0123456789`-style mobile numbers, `example@`, `yourdomain`, `lorem`, `[INSERT`, `YOUR_`). Stats with no source ("15+ years", "10,000+ customers", "500 units sold"); say what would back each one, such as the founding date, CRM data, a developer press release or NAPIC data. Property claims with no in-page citation: tenure ("Freehold" must match the title), green certification (GBI, LEED), awards (need year and issuing body), proximity ("5 minutes to KLCC"; also flag an implausibly short time), "from RM…" prices with no price list. A testimonial with a name and photo is self-sourcing. Weak, to note but not block: anonymous testimonials, star ratings with no review count or platform link, press logos with no publication date.

**Social proof and exit.** No testimonials, ratings or press between the first and last CTA is a finding. So is no cross-sell to a sister project: a buyer who does not want this one leaves the developer's ecosystem with no attribution.
