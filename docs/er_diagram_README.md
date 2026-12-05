The ER diagram (`er_diagram.png`, `.svg`, `.pdf`) is drawn from the live `mbta_delays` database,
so it always matches the schema. To redraw it after a schema change:

    brew install graphviz        # once
    python -m src.make_er_diagram

`frozenMBTAGraphic.png` and `final_mbta_delay.mwb` are the Nov 22 Workbench version and are out of
date: their `performance_hourly` columns are the old ones.
