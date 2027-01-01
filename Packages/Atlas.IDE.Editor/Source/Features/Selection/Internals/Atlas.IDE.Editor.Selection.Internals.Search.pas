/// <summary>Markierung suchen: nächstes bzw. vorheriges Vorkommen des markierten Textes (F3, Umschalt+F3).</summary>
/// <remarks>
/// Ohne Open Tools API; der Befehl steht in Atlas.IDE.Editor.Selection.Hosting.Commands. Gesucht wird ohne
/// Beachtung der Groß-/Kleinschreibung; am Dateiende bzw. -anfang geht es von der anderen Seite weiter.</remarks>
unit Atlas.IDE.Editor.Selection.Internals.Search;

interface

uses
  Atlas.Plugin.Lsp.TextChanges;

type
  /// <summary>Suche nach der Markierung im Text der Datei.</summary>
  TAtlasSelectionSearch = class
  public
    /// <summary>Nächstes (ABackward: vorheriges) Vorkommen von ANeedle ab AFrom, ohne Groß-/Kleinschreibung,
    /// über das Dateiende hinweg; vorwärts ab AFrom, rückwärts endend vor AFrom. False ohne Treffer.</summary>
    class function Find(const ALines: TArray<string>; const ANeedle: string; const AFrom: TLspTextPosition;
      ABackward: Boolean; out AFound: TLspRange): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

/// <summary>Zeile des Schritts AStep ab ALine, vorwärts oder rückwärts im Kreis über ACount Zeilen.</summary>
function RowOfStep(ALine, AStep, ACount: Integer; ABackward: Boolean): Integer;
begin
  if ABackward then
  begin
    Result := ((ALine - AStep) mod ACount + ACount) mod ACount;
  end
  else
  begin
    Result := (ALine + AStep) mod ACount;
  end;
end;

/// <summary>Letztes Vorkommen von ANeedle in ALine, das bis ALimit endet (1-basiert); 0 ohne.</summary>
function LastIndexBefore(const ANeedle, ALine: string; ALimit: Integer): Integer;
var
  mLast: Integer;
begin
  Result := 0;
  mLast := Pos(ANeedle, ALine);
  while (mLast > 0) and (mLast - 1 + Length(ANeedle) <= ALimit) do
  begin
    Result := mLast;
    mLast := PosEx(ANeedle, ALine, mLast + 1);
  end;
end;

/// <summary>Treffer in ALine (großgeschrieben) für Schritt AStep; in der Ausgangszeile (AStep = 0) ab bzw. vor
/// ACharacter. 1-basiert, 0 ohne.</summary>
function IndexInLine(const ANeedle, ALine: string; AStep, ACharacter: Integer; ABackward: Boolean): Integer;
begin
  if ABackward and (AStep = 0) then
  begin
    // Letztes Vorkommen, das vor AFrom endet.
    Result := LastIndexBefore(ANeedle, ALine, ACharacter);
  end
  else if ABackward then
  begin
    Result := LastIndexBefore(ANeedle, ALine, Length(ALine));
  end
  else if AStep = 0 then
  begin
    Result := PosEx(ANeedle, ALine, ACharacter + 1);
  end
  else
  begin
    Result := Pos(ANeedle, ALine);
  end;
end;

{ TAtlasSelectionSearch }

class function TAtlasSelectionSearch.Find(const ALines: TArray<string>; const ANeedle: string;
  const AFrom: TLspTextPosition; ABackward: Boolean; out AFound: TLspRange): Boolean;
var
  mNeedle: string;
  mCount, mStep, mRow, mIndex: Integer;
begin
  Result := False;
  AFound := TLspRange.Create(AFrom.Line, AFrom.Character, AFrom.Line, AFrom.Character);
  mCount := Length(ALines);
  mNeedle := AnsiUpperCase(ANeedle);
  mStep := 0;
  // Einmal um die Datei; die Ausgangszeile kommt am Ende noch einmal ganz dran.
  while (ANeedle <> '') and not Result and (mStep <= mCount) and (mCount > 0) do
  begin
    mRow := RowOfStep(AFrom.Line, mStep, mCount, ABackward);
    mIndex := IndexInLine(mNeedle, AnsiUpperCase(ALines[mRow]), mStep, AFrom.Character, ABackward);
    if mIndex > 0 then
    begin
      AFound := TLspRange.Create(mRow, mIndex - 1, mRow, mIndex - 1 + Length(ANeedle));
      Result := True;
    end;
    Inc(mStep);
  end;
end;

end.
