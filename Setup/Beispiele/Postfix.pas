/// <summary>Beispieldatei zur Karte „Neu in Atlas“ (#756) zum Ausprobieren der Postfix-Vorlagen (#188).</summary>
unit Postfix;

// Der Cursor steht in Tue. Hinter einen Ausdruck tippen und die Vervollständigung (Strg+Leer) wählen:
//   Liste.for     -> for-in-Schleife über die Liste
//   Liste.notnil  -> if Liste <> nil then
//   TStringList.Create.try -> Variable, try … finally Free
// Die Datei gehört zur Installation; Änderungen hier speichert man besser unter einem anderen Namen.

interface

uses
  System.Classes;

/// <summary>Leere Übungsroutine: Liste ist der Ausdruck, hinter den man eine Postfix-Vorlage tippt; Tue selbst
/// tut nichts.</summary>
procedure Tue(Liste: TStrings);

implementation

procedure Tue(Liste: TStrings);
begin
  // Hier eine der Vorlagen von oben ausprobieren, z. B. Liste.for
end;

end.
