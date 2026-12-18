---
title: "Tabletist 0.11: which rows point at this one?"
description: "Tabletist 0.11 counts the rows of other tables that point at the selected row, and one click opens them, already filtered."
layout: post
date: 2026-12-18 12:00:00 +0400
tags:
  - Tabletist
  - Rust
---

Tabletist 0.11 shipped with six new neat little features.
[The first one](/blog/tabletist-0-11-selection-totals) added up the cells
you select. Today I'll show you the second one.

<!--more-->

{% include video-caption.html videourl="/assets/images/posts/2026-12-18/references.mp4" poster="/assets/images/posts/2026-12-18/references-poster.png" title="The Tabletist row panel listing the tables that point at a book, then opening its order items" caption="A book from the Bookshop demo, its covers and order items, and the four order items opened" %}

Following a foreign key forward was always one click. Now you can go the
other way and ask: which rows point at this one?

The row panel counts them per table, and a click opens them, already
filtered.

Before, answering that meant knowing which tables have a key to this one,
then writing a query for each. Now a line at the foot of the row panel
says **Referenced by 2 tables**. Open it, and each foreign key that points
at the table gets a line: the table, the key's columns, and how many rows
point at the selected one. Choose a line and that table opens, filtered to
those rows.

From the keyboard it is ⌥⌘R on macOS, Ctrl+Alt+R on Windows and Linux, and
`gr` in the Omarchy look. The arrows move through the list, Enter opens a
line, and Esc goes back to the rows.

## Cheap on a big table

Listing the keys asks the database nothing, since they come with the
table's structure, which is already read. Counting rows does cost a query
per key, so Tabletist is careful with them:

- Rows are counted only while the list is open, and only once you stop on
  a row. Rows you pass over send nothing.
- Each count stops at 1,000 rows and shows **1,000+**.
- A count that takes longer than two seconds is cancelled and says **too
  slow to count**. On PostgreSQL that usually means a foreign key without
  an index. The line still opens the rows.
- Counts wait for everything else. A page you ask for goes first.
- The list starts closed on every connection, production included.

It works on PostgreSQL, MySQL, MariaDB and SQLite. A key to the same table
is listed too, and so is a table in another schema.

## Try it

Tabletist is a free database client for PostgreSQL, MySQL and MariaDB,
SQLite and BigQuery, and for CSV, Parquet and JSON files. It is written in
Rust and runs on Linux, macOS and Windows. Downloads are on
[the site](https://igor.works/tabletist/), and everything else in 0.11 is
in the
[release notes](https://github.com/igor-alexandrov/tabletist/releases/tag/v0.11.0).

That was the second neat little feature. I'll show you the third one next.
