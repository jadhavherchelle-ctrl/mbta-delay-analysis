# Q3 findings: how weather affects delays (Finch)

Queries: `sql/queries/q3_weather_effect.sql` (Q3a–Q3f). Outputs: `docs/q3*.csv`.
Data: 4.27M hourly rows over 710 service days (2024–2025), joined with NOAA weather at Logan.
"Long gap" = a train arriving more than 1.5× the scheduled headway after the one before it.

**Headline: cold hurts more than snow, and rain has no effect.**

| Finding | Evidence |
|---|---|
| **Extreme cold is the worst weather for schedule delay.** | On the 13 days with a low of 15°F or below, trains averaged **162 s late vs. 41 s** on mild days, and **29% vs. 20%** of arrivals were over 5 min late. Hot days (high 90°F+) were in between: 99 s, 24% (Q3d). |
| **Heavy snow raises long gaps, light snow does not.** | 1 in or more of snow: **19.1%** of arrivals after a long gap, vs. **17.4%** on dry days. Under 1 in: 17.1% (Q3b). |
| **Rain makes no difference.** | Rain days had 17.1% long gaps vs. 17.4% dry, whether the rain was heavy or light (Q3a, Q3b). |
| **Snow's effect lasts into the next day.** | Dry days right after 1 in or more of snow had **18.9%** long gaps, worse than the snow days themselves (18.0%) (Q3f). |
| **The Red Line and Green E are hit hardest by snow.** | Snow days vs. dry days: Red **+2.5 points**, Green E **+2.3**, Green B +1.5. Orange and Blue did not change (Q3c). |
| **Snow is no worse at rush hour.** | Off-peak and peak differ by under 0.5 points in every weather type (Q3e). |

Caveats: only 14 days had 1 in or more of snow and 13 had very cold lows, so those
groups are small. Weather is daily, so a storm that starts at night is counted for the whole day.
These numbers show patterns, not proof of cause (for example, cold days are also winter days,
when other things change too).
