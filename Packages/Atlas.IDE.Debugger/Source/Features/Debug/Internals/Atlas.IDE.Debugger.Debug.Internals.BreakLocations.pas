/// <summary>Haltestellen vorübergehender Haltepunkte für „Beim nächsten Ereignis anhalten“ und „Anhalten bei
/// Datenzugriff“.</summary>
/// <remarks>
/// Haltestellen vorübergehender Haltepunkte, gemeinsam für „Beim nächsten
/// Ereignis anhalten“ (#856) und „Anhalten bei Datenzugriff“ (#870): je Datei
/// und Zeile ein Haltepunkt, dazu die Indizes der Einträge (Handler bzw.
/// Aufrufstellen), die dort liegen.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.BreakLocations;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.BreakLocations;

type
  TAtlasBreakLocations = class
  public
    /// <summary>Haltestelle an AFileName/ALine (Datei ohne Rücksicht auf Groß-/Kleinschreibung); -1 ohne.</summary>
    class function IndexOf(const ALocations: TArray<TAtlasBreakLocation>; const AFileName: string;
      ALine: Integer): Integer; static;
    /// <summary>Eintrag AItem an AFileName/ALine: an die bestehende Haltestelle oder als neue hinten an.</summary>
    class procedure Add(var ALocations: TArray<TAtlasBreakLocation>; const AFileName: string;
      ALine, AItem: Integer); static;
  end;

implementation

uses
  Atlas.Text.PathKeys;

{ TAtlasBreakLocations }

class function TAtlasBreakLocations.IndexOf(const ALocations: TArray<TAtlasBreakLocation>; const AFileName: string;
  ALine: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ALocations) do
  begin
    if (ALocations[mIndex].Line = ALine) and TPathKeys.Same(ALocations[mIndex].FileName, AFileName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

class procedure TAtlasBreakLocations.Add(var ALocations: TArray<TAtlasBreakLocation>; const AFileName: string;
  ALine, AItem: Integer);
var
  mFound: Integer;
  mLocation: TAtlasBreakLocation;
begin
  mFound := IndexOf(ALocations, AFileName, ALine);
  if mFound >= 0 then
  begin
    ALocations[mFound].Items := ALocations[mFound].Items + [AItem];
    Exit;
  end;
  mLocation := Default(TAtlasBreakLocation);
  mLocation.FileName := AFileName;
  mLocation.Line := ALine;
  mLocation.Items := [AItem];
  ALocations := ALocations + [mLocation];
end;

end.
