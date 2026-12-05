"""Draw the ER diagram from the live mbta_delays database (needs Graphviz: brew install graphviz).

Reads tables, columns, keys and foreign keys from information_schema, so the diagram always
matches the schema. Writes docs/er_diagram.png, .svg and .pdf.
Run: python -m src.make_er_diagram
"""
import subprocess
from collections import defaultdict

from src.config import ROOT
from src.load.db import get_connection

# Table groups (colored panels) in the order they are drawn
GROUPS = {
    "Reference (Finch)": ["line", "station", "line_station", "direction",
                          "service_date", "time_period", "weather_daily"],
    "Performance (Santi)": ["performance_hourly"],
    "Ridership and alerts (Herchelle)": ["ridership_hourly", "alert_cause", "alert",
                                         "alert_line_station"],
    "Slow zones (Arnav)": ["slow_zone", "slow_zone_detail"],
}
COLORS = {"Reference (Finch)": "#DCE9F5", "Performance (Santi)": "#FDE6CF",
          "Ridership and alerts (Herchelle)": "#DFF0DA", "Slow zones (Arnav)": "#EFE3F3"}
HEADER = {"Reference (Finch)": "#3E6FA3", "Performance (Santi)": "#C46A1B",
          "Ridership and alerts (Herchelle)": "#3F8A3A", "Slow zones (Arnav)": "#7D4C91"}


def fetch(cur, sql):
    cur.execute(sql)
    return cur.fetchall()


def main():
    conn = get_connection()
    cur = conn.cursor()
    cols = fetch(cur, """SELECT table_name, column_name, column_type, is_nullable, column_key
                         FROM information_schema.columns WHERE table_schema = DATABASE()
                         ORDER BY table_name, ordinal_position""")
    fks = fetch(cur, """SELECT constraint_name, table_name, column_name, referenced_table_name
                        FROM information_schema.key_column_usage
                        WHERE table_schema = DATABASE() AND referenced_table_name IS NOT NULL
                        ORDER BY constraint_name, ordinal_position""")
    pk_cols = {(t, c) for t, c in fetch(cur, """SELECT table_name, column_name
                        FROM information_schema.key_column_usage
                        WHERE table_schema = DATABASE() AND constraint_name = 'PRIMARY'""")}
    conn.close()

    table_cols = defaultdict(list)
    for t, c, typ, nullable, _key in cols:
        table_cols[t].append((c, typ.upper(), nullable == "YES"))
    fk_cols = {(t, c) for _n, t, c, _r in fks}

    # One edge per foreign key constraint (composite keys become one edge)
    edges = {}
    for name, t, c, ref in fks:
        edges.setdefault(name, [t, ref, []])[2].append(c)

    out = ['digraph ER {',
           '  graph [rankdir=LR, splines=ortho, nodesep=0.5, ranksep=1.1, fontname="Helvetica",'
           ' label="MBTA Subway Delays: ER diagram (mbta_delays, MySQL 8)", labelloc=t, fontsize=20];',
           '  node [shape=plain, fontname="Helvetica"];',
           '  edge [color="#555555", arrowsize=0.9];']
    for gi, (group, tables) in enumerate(GROUPS.items()):
        out.append(f'  subgraph cluster_{gi} {{ label="{group}"; style="rounded,filled"; '
                   f'color="#BBBBBB"; fillcolor="{COLORS[group]}"; fontsize=14;')
        for t in tables:
            rows = [f'<TR><TD BGCOLOR="{HEADER[group]}" COLSPAN="2"><FONT COLOR="white">'
                    f'<B>{t}</B></FONT></TD></TR>']
            for c, typ, nullable in table_cols[t]:
                tag = ("PK " if (t, c) in pk_cols else "") + ("FK" if (t, c) in fk_cols else "")
                name = f"<B>{c}</B>" if (t, c) in pk_cols else c
                if nullable:
                    name = f"<I>{name}</I>"
                tag_cell = (f'<FONT COLOR="#AA3333"><B>{tag.strip()}</B></FONT>'
                            if tag.strip() else " ")
                rows.append(f'<TR><TD ALIGN="LEFT" PORT="{c}">{name}  <FONT COLOR="#777777">'
                            f'{typ}</FONT></TD><TD ALIGN="LEFT">{tag_cell}</TD></TR>')
            out.append(f'    {t} [label=<<TABLE BORDER="1" CELLBORDER="0" CELLSPACING="0" '
                       f'CELLPADDING="4" BGCOLOR="white">{"".join(rows)}</TABLE>>];')
        out.append('  }')
    # Crow's foot: many on the child (referencing) side, one on the parent side
    # A foreign key that is the whole primary key (weather_daily -> service_date) is 1 : 0..1
    for child, parent, fk in edges.values():
        child_pk = {c for t, c in pk_cols if t == child}
        head = "teeodot" if set(fk) == child_pk else "crowodot"
        out.append(f'  {parent} -> {child} [dir=both, arrowtail=teetee, arrowhead={head}];')
    out.append('  legend [label=<<TABLE BORDER="0" CELLBORDER="1" CELLSPACING="0" CELLPADDING="4">'
               '<TR><TD ALIGN="LEFT"><B>bold</B> = primary key column; PK/FK marked at right</TD></TR>'
               '<TR><TD ALIGN="LEFT"><I>italic</I> = column may be NULL</TD></TR>'
               '<TR><TD ALIGN="LEFT">||——o&lt; = one parent row, zero or more child rows</TD></TR>'
               '<TR><TD ALIGN="LEFT">||——o| = one parent row, zero or one child row</TD></TR>'
               '</TABLE>>];')
    out.append('}')

    docs = ROOT / "docs"
    dot_file = docs / "er_diagram.dot"
    dot_file.write_text("\n".join(out))
    for fmt in ("png", "svg", "pdf"):
        args = ["dot", f"-T{fmt}", str(dot_file), "-o", str(docs / f"er_diagram.{fmt}")]
        if fmt == "png":
            args.insert(1, "-Gdpi=200")
        subprocess.run(args, check=True)
    print("Wrote docs/er_diagram.png, .svg, .pdf:", len(table_cols), "tables,", len(edges),
          "foreign keys")


if __name__ == "__main__":
    main()
