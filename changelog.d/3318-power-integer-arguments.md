### Neu
- Prüfregel `power-integer-arguments` (#3318): `Power(10, N)` mit zwei ganzzahligen Argumenten nimmt in Delphi die Single-Fassung (aus 0,5 wird 0,500000007), unter Free Pascal rechnet es genauer. Sichere Korrektur setzt beide Argumente in `Double(...)`.
