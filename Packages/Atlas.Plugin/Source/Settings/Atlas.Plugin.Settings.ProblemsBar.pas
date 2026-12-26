/// <summary>Ausgeblendete Elemente der Werkzeugleiste und der Statuszeile im Fenster „Atlas-Prüfung“.</summary>
/// <remarks>
/// Ausgeblendete Elemente der Werkzeugleiste und der Statuszeile im Fenster „Atlas-Prüfung“ (#3541), ohne VCL und
/// OTA. Gehört zu den Einstellungen, weil der Parser problems.window.hiddenControls damit bereinigt.
/// - problems.window.hiddenControls ist die Liste der AUSgeblendeten Elemente, durch Komma getrennt: scope
///   (Bereich), newCode (Schalter „Nur neu“), error, warning, info (Umschalter je Art), category, groupBy,
///   openFirst, filter (Textfilter), source (Quelle, nur mit IDE-Fehlern), live (Anzeige „Live“), status
///   (Statuszeile). Leer = alles sichtbar; eine Ausblendliste, damit später dazukommende Elemente von selbst
///   sichtbar sind.
/// - Parse, Normalize und Toggle wie bei der Atlas-Statusleiste über Atlas.Plugin.Settings.ItemList: nur bekannte
///   Kennungen, jede einmal, immer in der Reihenfolge der Leiste.
/// </remarks>
unit Atlas.Plugin.Settings.ProblemsBar;

interface

uses
  System.SysUtils;

type
  TAtlasProblemsBar = class
  public const
    cScope = 'scope';
    cNewCode = 'newCode';
    cError = 'error';
    cWarning = 'warning';
    cInfo = 'info';
    cCategory = 'category';
    cGroupBy = 'groupBy';
    cOpenFirst = 'openFirst';
    cFilter = 'filter';
    cSource = 'source';
    cLive = 'live';
    cStatus = 'status';
  public
    /// <summary>Alle Elemente in der Reihenfolge von Leiste und Menü „Leiste anpassen“.</summary>
    class function All: TArray<string>; static;
    /// <summary>Ausgeblendete Elemente aus dem Text; Unbekanntes fällt weg.</summary>
    class function Parse(const AText: string): TArray<string>; static;
    /// <summary>Ausgeblendete Elemente AHidden als kommagetrennter Text.</summary>
    class function Format(const AHidden: TArray<string>): string; static;
    /// <summary>Format über Parse.</summary>
    class function Normalize(const AText: string): string; static;
    /// <summary>Ist das Element AId ausgeblendet?</summary>
    class function IsHidden(const AHidden: TArray<string>; const AId: string): Boolean; static;
    /// <summary>AId aus- bzw. wieder einblenden.</summary>
    class function Toggle(const AHidden: TArray<string>; const AId: string): TArray<string>; static;
  end;

implementation

uses
  Atlas.Plugin.Settings.ItemList;

{ TAtlasProblemsBar }

class function TAtlasProblemsBar.All: TArray<string>;
begin
  Result := TArray<string>.Create(cScope, cNewCode, cError, cWarning, cInfo, cCategory, cGroupBy, cOpenFirst,
    cFilter, cSource, cLive, cStatus);
end;

class function TAtlasProblemsBar.Parse(const AText: string): TArray<string>;
var
  mParsed: TArray<string>;
  mId: string;
begin
  // Eine Ausblendliste hat keine eigene Reihenfolge: immer in der Reihenfolge der Leiste.
  mParsed := TAtlasItemList.Parse(All, AText);
  Result := nil;
  for mId in All do
  begin
    if TAtlasItemList.Contains(mParsed, mId) then
    begin
      Result := Result + [mId];
    end;
  end;
end;

class function TAtlasProblemsBar.Format(const AHidden: TArray<string>): string;
begin
  Result := TAtlasItemList.Format(Parse(TAtlasItemList.Format(AHidden)));
end;

class function TAtlasProblemsBar.Normalize(const AText: string): string;
begin
  Result := TAtlasItemList.Format(Parse(AText));
end;

class function TAtlasProblemsBar.IsHidden(const AHidden: TArray<string>; const AId: string): Boolean;
begin
  Result := TAtlasItemList.Contains(AHidden, AId);
end;

class function TAtlasProblemsBar.Toggle(const AHidden: TArray<string>; const AId: string): TArray<string>;
begin
  Result := Parse(TAtlasItemList.Format(TAtlasItemList.Toggle(All, AHidden, AId)));
end;

end.
