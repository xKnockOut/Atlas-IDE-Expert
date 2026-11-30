### Behoben

- Vervollständigung: Eine Property, die ein Nachfahr ohne Typ neu deklariert (`property Enabled;` in TDBCheckBox, TButton …), passt wieder zum erwarteten Typ. Bei `CheckBox2.Enabled := CheckBox1.Enab` stand bisher nur der Getter `GetEnabled` unter „Passt zu Boolean“, die Property selbst unter „Weitere“ und ohne Typ in der Zeile.
