/// <summary>Vertrag von „neu zugewiesene Variablen unterstreichen“: Antwort des Servers, Bereich und Linie.</summary>
/// <remarks>
/// Vertrag von „neu zugewiesene Variablen unterstreichen“ (#712): Daten der Antwort von atlas.server.reassigned,
/// gefragter Bereich, Strecken der Linie und die Rechnungen, die der Editorteil
/// (Atlas.IDE.Editor.Reassigned.Hosting.Painter) braucht. Gerechnet wird in
/// Atlas.IDE.Editor.Reassigned.Internals.Marks; Atlas.IDE.Editor.Reassigned.Providers.Marks stellt das als
/// IAtlasReassignedMarks bereit.</remarks>
unit Atlas.IDE.Editor.Reassigned.Contract;

interface

uses
  System.JSON,
  Atlas.Plugin.Settings.Contract;

type
  TAtlasReassignedUse = record
    Line: Integer;
    Character: Integer;
    EndCharacter: Integer;
    Write: Boolean;
    /// <summary>Index des Namens in TAtlasReassignedSet.Symbols.</summary>
    Symbol: Integer;
  end;

  TAtlasReassignedSymbol = record
    Name: string;
    Kind: string;
    Writes: Integer;
    Routine: string;
  end;

  TAtlasReassignedSet = record
  public
    Symbols: TArray<TAtlasReassignedSymbol>;
    /// <summary>Stellen je Zeile (ab 0), nach Zeichen sortiert.</summary>
    ByLine: TArray<TArray<TAtlasReassignedUse>>;
    /// <summary>Die Antwort war lesbar (auch ohne Namen).</summary>
    Valid: Boolean;
    /// <summary>Gibt es Stellen zum Unterstreichen?</summary>
    function HasUses: Boolean;
    /// <summary>Stellen in Zeile ALine (ab 0), nach Zeichen sortiert.</summary>
    function UsesAt(ALine: Integer): TArray<TAtlasReassignedUse>;
  end;

  /// <summary>Strecke von (X1, Y1) nach (X2, Y2).</summary>
  TAtlasUnderlineSegment = record
    X1, Y1, X2, Y2: Integer;
  end;

  /// <summary>Gefragte Zeilen (ab 0, beide eingeschlossen); First &lt; 0: die ganze Datei.</summary>
  TAtlasReassignedRange = record
    First: Integer;
    Last: Integer;
    /// <summary>Die ganze Datei.</summary>
    class function Whole: TAtlasReassignedRange; static;
    /// <summary>Liegen die Zeilen AFirstVisible bis ALastVisible ganz im Bereich?</summary>
    function Contains(AFirstVisible, ALastVisible: Integer): Boolean;
  end;

  /// <summary>Rechnungen des Features für den Editorteil.</summary>
  IAtlasReassignedMarks = interface
    ['{FE765234-131F-4559-B5B8-08960BA3A3AA}']
    /// <summary>Liest die Antwort des Servers; Valid = False bei unbekanntem Format.</summary>
    function ReadSet(AValue: TJSONValue): TAtlasReassignedSet;
    /// <summary>Die sichtbaren Zeilen mit einer Bildschirmhöhe Rand oben und unten.</summary>
    function Around(AFirstVisible, ALastVisible: Integer): TAtlasReassignedRange;
    /// <summary>Argumente [uri, {targets: [...], range: {start, end}}] als JSON-Text.</summary>
    function Arguments(const AUri: string; ATargets: TAtlasReassignedTargets;
      const ARange: TAtlasReassignedRange): string;
    /// <summary>Strecken der Linie von ALeft bis ARight auf der Grundlinie ABaseline; AUnit ist ein Pixel in der
    /// Bildschirmskalierung.</summary>
    function Segments(AStyle: TAtlasReassignedStyle; ALeft, ARight, ABaseline,
      AUnit: Integer): TArray<TAtlasUnderlineSegment>;
  end;

implementation

{ TAtlasReassignedSet }

function TAtlasReassignedSet.HasUses: Boolean;
begin
  Result := Length(ByLine) > 0;
end;

function TAtlasReassignedSet.UsesAt(ALine: Integer): TArray<TAtlasReassignedUse>;
begin
  Result := nil;
  if (ALine >= 0) and (ALine < Length(ByLine)) then
  begin
    Result := ByLine[ALine];
  end;
end;

{ TAtlasReassignedRange }

class function TAtlasReassignedRange.Whole: TAtlasReassignedRange;
begin
  Result.First := -1;
  Result.Last := -1;
end;

function TAtlasReassignedRange.Contains(AFirstVisible, ALastVisible: Integer): Boolean;
begin
  Result := (First < 0) or ((AFirstVisible >= First) and (ALastVisible <= Last));
end;

end.
