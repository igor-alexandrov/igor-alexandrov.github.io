---
title: "Tabletist 0.11: add up the cells you select"
description: "Select a few numbers in Tabletist 0.11 and the footer adds them up: sum, average, min and max. Exact to the cent, since it adds decimal digits, not floats."
layout: post
tags:
  - Tabletist
  - Rust
---

I've always enjoyed when software has neat little features that make your
daily routines easier.

Tabletist 0.11 shipped with six new neat little features. Today I'll show
you the first one.

<!--more-->

{% include video-caption.html videourl="/assets/images/posts/2026-12-18/selection-totals.mp4" poster="/assets/images/posts/2026-12-18/selection-totals-poster.png" title="Selecting a column of prices in Tabletist, with the sum, average, min and max in the footer" caption="Twelve prices from the Bookshop demo, added up in the footer" %}

Select a few numbers and the footer adds them up: sum, average, min and
max. Exact to the cent, since it adds decimal digits, not floats.

Click a total to copy it.

Adding up a few cells used to mean pasting them into a spreadsheet. Now
it works in a table's grid and in a SQL result's grid. With two or more
numbers selected, the footer says the selection's size, then the totals:

```
12 rows × 1 column selected   Sum 229.17   Avg 19.0975   Min 9.99   Max 30
```

## Exact to the cent

Money in decimal columns and integers past 2^53 come out whole. Only the
average is rounded. A float counts as the text the grid shows for it, so
`0.1 + 0.2` is `0.3`, not `0.30000000000000004`.

## What counts

Only numbers. NULLs, text, dates and booleans are skipped. When some of the
selected cells didn't count, the footer says how many did: `3 of 4 cells`.

A table's primary key and foreign keys are left out too, since a sum of ids
says nothing. A SQL result doesn't say which of its columns are keys, so
there every numeric column counts.

In the Omarchy look, the status line shows the totals while a visual
selection is on (`v`, `Ctrl+V` or `V`). Clicking a total to copy it works
in the macOS, Windows and Linux looks.

## Try it

Tabletist is a free database client for PostgreSQL, MySQL and MariaDB,
SQLite and BigQuery, and for CSV, Parquet and JSON files. It is written in
Rust and runs on Linux, macOS and Windows. Downloads are on
[the site](https://igor.works/tabletist/), and everything else in 0.11 is
in the
[release notes](https://github.com/igor-alexandrov/tabletist/releases/tag/v0.11.0).

That was the first neat little feature. I'll show you the second one next.
