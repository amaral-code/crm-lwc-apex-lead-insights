# Lead score on the rep's screen: LWC + Apex · NovaTech

[![CI](https://github.com/amaral-code/crm-lwc-apex-lead-insights/actions/workflows/ci.yml/badge.svg)](https://github.com/amaral-code/crm-lwc-apex-lead-insights/actions/workflows/ci.yml) [![Release](https://img.shields.io/github/v/release/amaral-code/crm-lwc-apex-lead-insights)](https://github.com/amaral-code/crm-lwc-apex-lead-insights/releases)

[Português](README.md)

A Lightning Web Component on the Lead and Opportunity pages that shows the score from the [lead scoring model](https://github.com/amaral-code/lead-scoring-ml) (project 14), the 3 factors that weighed most and the suggested next step. Logic lives in Apex with user-mode SOQL, and a trigger keeps the lead's priority in sync when the score changes. Same org as the [CRM](https://github.com/amaral-code/crm-sales-cloud-b2b) (project 02); NovaTech is fictional and the leads are synthetic. Project 21 of the series.

## Explain it in 1 minute

1. **Problem:** project 14's score sat in loose fields on the lead page. Reps saw "68" with no next action, and `Rating` did not follow the score.
2. **Decision:**
   - Apex with user-mode SOQL;
   - cutoffs in Custom Metadata, so retraining needs no Apex deploy;
   - a query-free trigger;
   - an LWC with score, 3 factors, and the next step.
3. **Engineering:**
   - 17 Apex tests with batches of 200, and 99% coverage;
   - 8 Jest tests that run without an org;
   - a dry-run deploy on every metadata push;
   - CPU cost measured in the org, inside a rolled-back savepoint.
4. **Proof:**
   - 1 query serves the insights for 200 leads.
   - The trigger takes 3 ms for 200 leads.
   - Priority matches the model's band for 695 of 697 leads.
5. **What went wrong:** demo and webinar flags first arrived empty in the org, because project 03's load file had blank columns. Once fixed there, "book the demo" started to appear.

## Problem

Project 14 wrote score, band and reasons into 697 open leads, but as loose fields in the middle of the page. Reps saw "68" and "+ requested demo" with no next action, and the standard `Rating` field did not follow the score.

## Solution

| Piece | What it does |
| --- | --- |
| `LeadScoreService` | priority from score, and insights for any batch with **1 query**, `WITH USER_MODE` |
| `LeadTrigger` | before save, no SOQL and no DML: `Rating` changes only when the score changes |
| `Corte_de_Score__mdt` | cutoffs 32 and 17 in Custom Metadata, changeable without an Apex deploy |
| `leadInsights` (LWC) | score, band, priority, 3 factors with arrows and next step; on Opportunity, the originating lead |
| `NovaTech_Lead_Insights` | permission set: 2 classes and read on 7 fields; without it, a "no access" message instead of the data |

## Result

| Measure | Value |
| --- | ---: |
| Apex tests in the org | **17 of 17** |
| Apex coverage (2 classes + trigger) | **99%** (102 of 103 lines) |
| Queries for 200 leads' insights | **1** |
| Jest tests | 8 of 8, 97% of lines |
| Leads with priority written in the org | 697 of 697 |
| Priority equal to the model's band | **695 of 697** after project 14 v1.1.0 was reloaded (689 at first load) |

After project 14 v1.1.0 started discounting old open leads (reloaded 2026-12-11), the trigger re-prioritized all 697 by itself: Hot 20, Warm 40, Cold 637 (was 87, 209, 401). The model's band is decided on the probability; the trigger only sees the rounded score. Rounding the cutoffs up (32/17) matches 689 of 697 leads; rounding to nearest, 678. The 8 mismatches sit on the boundary, so the component shows the model's band when present.

**What the data showed:** demo and webinar flags first arrived empty in the org (0 of 6,347 leads); the [migration](https://github.com/amaral-code/crm-data-migration) (project 03) load file had both columns blank. After the fix there, 64 of the 697 scored open leads have a demo request, and 46 hot leads now get "book the demo within 24 h" instead of "call by tomorrow".

## Cost and provoked failures

Measured in the org inside a savepoint that is rolled back; 0 test leads were left behind.

- **Insert cost.** Inserting 200 leads used 444 ms of CPU, but the trigger logic alone used **3 ms**, and 129 ms for 10,000 leads in memory. The rest is other Lead automation in the org.
- **Opening the component** uses **2 ms** of CPU at the median and 3 ms at p95.
- **Out-of-range scores** (150 and -5) are rejected by project 02's validation rule before any priority is written.
- **An opportunity with no originating lead** returns null instead of an invented score.

## Limits

- **2 of 697 leads** (8 at first load) on the boundary get a priority that differs from the model's band.
- **The next step is a fixed rule,** not a model.
- **There is no warning** when the score gets old.
- **Missing permission on 1 of the 7 fields** fails the whole query.
- **The only uncovered line** is the missing-Custom-Metadata error.
- **Measured on a Developer Edition org.** See the [runbook](docs/runbook.md).

## Tech

Salesforce DX · Apex · Lightning Web Components · user-mode SOQL · Custom Metadata · Jest · GitHub Actions

## License

MIT
