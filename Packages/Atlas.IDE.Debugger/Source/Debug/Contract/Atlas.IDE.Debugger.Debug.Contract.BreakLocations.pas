/// <summary>Haltestellen vorübergehender Haltepunkte als Datentyp für Logik und Hosting.</summary>
/// <remarks>
/// Haltestellen vorübergehender Haltepunkte (#856, #870) als Datentyp für Logik und Hosting (#3093): Datei, Zeile und
/// die Einträge an dieser Stelle.
/// Suchen und Anlegen rechnet Atlas.IDE.Debugger.Debug.BreakLocations.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.BreakLocations;

interface

uses
  System.SysUtils;

type
  TAtlasBreakLocation = record
    FileName: string;
    /// <summary>Zeile (ab 0) des Haltepunkts.</summary>
    Line: Integer;
    /// <summary>Indizes der Einträge an dieser Stelle.</summary>
    Items: TArray<Integer>;
  end;

implementation

end.
