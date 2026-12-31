/// <summary>Zeilen, Filter, Gruppen und Trefferzahlen des Haltepunktfensters als Vertrag für das Hosting (#863).
/// </summary>
/// <remarks>
/// TAtlasBreakpointRow ist ein Quelltext-Haltepunkt, wie ihn das Hosting aus IOTADebuggerServices liest, ergänzt um
/// Methode, Trefferzahl dieser Sitzung, Etiketten, „greift nicht“ (#577), Satz (#586) und Regeln (#864). Filtern,
/// Gruppieren und Zählen tut Atlas.IDE.Debugger.Debug.Internals.BreakpointList; das Hosting erreicht es über
/// IAtlasBreakpointTagsLogic.List. Zeilen zählen ab 1 (wie im Editor).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.BreakpointList;

interface

type
  {$SCOPEDENUMS ON}
  /// <summary>Filterchips: Active (eingeschaltet), WithCondition (mit Bedingung), NeverHit (in dieser
  /// Sitzung nicht gehalten), NotEffective (greift nicht, #577).</summary>
  TAtlasBreakpointFilter = (Active, WithCondition, NeverHit, NotEffective);
  /// <summary>Gruppierung der Zeilen: keine, nach Etikett, Datei oder Haltepunktgruppe der IDE.</summary>
  TAtlasBreakpointGrouping = (None, ByTag, ByFile, ByGroup);
  {$SCOPEDENUMS OFF}
  /// <summary>Gewählte Filterchips.</summary>
  TAtlasBreakpointFilters = set of TAtlasBreakpointFilter;

  /// <summary>Ein Quelltext-Haltepunkt als Zeile des Haltepunktfensters.</summary>
  TAtlasBreakpointRow = record
    FileName: string;
    /// <summary>Ab 1.</summary>
    Line: Integer;
    /// <summary>Voller Name der Methode wie TKunde.Speichern; '' außerhalb einer Methode.</summary>
    Method: string;
    Condition: string;
    PassCount: Integer;
    Group: string;
    /// <summary>Sätze (#586), in denen der Haltepunkt steht, mit Komma getrennt.</summary>
    SetName: string;
    /// <summary>Regeln (#864) als kurzer Text; '' ohne.</summary>
    Rules: string;
    Enabled: Boolean;
    /// <summary>Greift nicht (#577); Reason sagt, warum.</summary>
    NotEffective: Boolean;
    Reason: string;
    /// <summary>Trefferzahl dieser Sitzung.</summary>
    Hits: Integer;
    Tags: TArray<string>;
    /// <summary>Neue Zeile für AFileName, Zeile ALine, eingeschaltet.</summary>
    class function Create(const AFileName: string; ALine: Integer): TAtlasBreakpointRow; static;
    /// <summary>Dateiname ohne Ordner; trennt an "\" und "/" (auch unter Linux, wo ExtractFileName nur "/"
    /// kennt).</summary>
    function ShortName: string;
    /// <summary>Datei ohne Pfad und Endung, wie die Unit heißt.</summary>
    function UnitName: string;
    /// <summary>Unit, Methode und Zeile, etwa "Kunde · TKunde.Speichern · 42".</summary>
    function Location: string;
    /// <summary>Trägt die Zeile das Etikett ATag (ohne Groß- und Kleinschreibung)?</summary>
    function HasTag(const ATag: string): Boolean;
  end;

  /// <summary>Eine Gruppe von Zeilen im Haltepunktfenster.</summary>
  TAtlasBreakpointGroupEntry = record
    /// <summary>Etikett, Dateiname oder Gruppe; '' für „ohne“.</summary>
    Caption: string;
    /// <summary>Indizes in die Zeilen, nach Datei und Zeile sortiert.</summary>
    Rows: TArray<Integer>;
  end;

  /// <summary>Trefferzahl je Datei und Zeile (ab 1) in dieser Sitzung.</summary>
  IAtlasBreakpointHits = interface
    ['{1D0A1320-4698-431C-A516-0E6C7DCC7C64}']
    /// <summary>Neue Debug-Sitzung: alle Zähler auf 0.</summary>
    procedure Start;
    /// <summary>„Zähler zurücksetzen“ während der Sitzung.</summary>
    procedure Reset;
    /// <summary>Halt an AFileName/ALine; liefert die neue Zahl.</summary>
    function Hit(const AFileName: string; ALine: Integer): Integer;
    /// <summary>Treffer des Haltepunkts in AFileName, Zeile ALine; 0 ohne.</summary>
    function Count(const AFileName: string; ALine: Integer): Integer;
    /// <summary>Lief seit dem Laden schon eine Sitzung? Vorher heißt „nie getroffen“ nichts.</summary>
    function HasRun: Boolean;
  end;

  /// <summary>Filter, Gruppen und Zähler des Haltepunktfensters.</summary>
  IAtlasBreakpointListLogic = interface
    ['{77FF5A67-86A7-4FF0-A169-6FF9C3552C6F}']
    /// <summary>Indizes der Zeilen, die zu Suchtext ASearch und Filtern AFilters passen, in der Reihenfolge von
    /// ARows.</summary>
    function Filter(const ARows: TArray<TAtlasBreakpointRow>; const ASearch: string;
      AFilters: TAtlasBreakpointFilters): TArray<Integer>;
    /// <summary>Gruppen der Zeilen AIndices; bei None genau eine Gruppe mit leerer Überschrift (auch ohne
    /// Zeilen).</summary>
    function Group(const ARows: TArray<TAtlasBreakpointRow>; const AIndices: TArray<Integer>;
      AGrouping: TAtlasBreakpointGrouping): TArray<TAtlasBreakpointGroupEntry>;
    /// <summary>Leere Zählung.</summary>
    function NewHits: IAtlasBreakpointHits;
  end;

implementation

uses
  System.SysUtils;

const
  cLocationSeparator = ' · ';

{ TAtlasBreakpointRow }

class function TAtlasBreakpointRow.Create(const AFileName: string; ALine: Integer): TAtlasBreakpointRow;
begin
  Result := Default(TAtlasBreakpointRow);
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Enabled := True;
end;

function TAtlasBreakpointRow.ShortName: string;
begin
  Result := FileName.Substring(LastDelimiter('\/', FileName));
end;

function TAtlasBreakpointRow.UnitName: string;
begin
  Result := ChangeFileExt(ShortName, '');
end;

function TAtlasBreakpointRow.Location: string;
begin
  Result := UnitName;
  if Method <> '' then
  begin
    Result := Result + cLocationSeparator + Method;
  end;
  Result := Result + cLocationSeparator + IntToStr(Line);
end;

function TAtlasBreakpointRow.HasTag(const ATag: string): Boolean;
var
  mTag: string;
begin
  for mTag in Tags do
  begin
    if SameText(mTag, ATag) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
