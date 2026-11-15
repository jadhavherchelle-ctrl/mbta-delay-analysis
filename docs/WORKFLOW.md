# Team Git workflow

- Never commit directly to `main` (after the first commit).
- One branch per task: `git checkout -b feature/<short-description>`
- Commit small and often with clear messages ("Add NOAA download script").
- Push your branch, open a Pull Request, get one teammate review, then merge.
- Before starting new work: `git checkout main && git pull`
- Never commit `.env`, passwords, or raw data files.

## Ownership
| Person | Focus |
|---|---|
| Santiago | LAMP performance data + schedule matching |
| Arnav | GTFS schedules + alerts |
| Alexander | Ridership, slow zones, NOAA weather |
| Herchelle | MySQL schema, ER diagram, loading scripts |

(Rename/reassign as you like. Everyone shares queries and visualizations.)
