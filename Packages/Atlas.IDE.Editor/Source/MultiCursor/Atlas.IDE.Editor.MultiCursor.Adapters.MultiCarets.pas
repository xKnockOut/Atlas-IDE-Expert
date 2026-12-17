/// <summary>Mehrfachmarken als IAtlasMultiCarets für andere Module, etwa „Alle Treffer markieren“ der
/// Suchleiste.</summary>
/// <remarks>
/// Mehrfachmarken (#589) als IAtlasMultiCarets für andere Module, etwa „Alle Treffer markieren“ der Suchleiste
/// (#2284). Die Composition des Features reicht Einstellung und Setzen (TAtlasIdeMultiCursor) als Methodenreferenzen
/// herein und meldet den Adapter an und ab. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.MultiCursor.Adapters.MultiCarets;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.MultiCarets,
  Atlas.IDE.Editor.MultiCursor.Contract;

type
  TAtlasMultiCaretsAdapter = class(TInterfacedObject, IAtlasMultiCarets)
  private
    FAvailable: TFunc<Boolean>;
    FPlace: TAtlasMultiCursorPlace;
  public
    /// <summary>AAvailable meldet, ob Mehrfachmarken eingeschaltet sind; APlace setzt die Marken im Editor.</summary>
    constructor Create(const AAvailable: TFunc<Boolean>; const APlace: TAtlasMultiCursorPlace);
    /// <summary>Bereiche in Marken des Editors umsetzen; Reihenfolge bleibt, [0] = Hauptmarke.</summary>
    class function CaretsOf(const ASpans: TArray<TAtlasCaretSpan>): TAtlasCarets; static;
    /// <inheritdoc/>
    function Available: Boolean;
    /// <inheritdoc/>
    function Place(const AFileName: string; const ASpans: TArray<TAtlasCaretSpan>): Boolean;
  end;

implementation

constructor TAtlasMultiCaretsAdapter.Create(const AAvailable: TFunc<Boolean>; const APlace: TAtlasMultiCursorPlace);
begin
  inherited Create;
  FAvailable := AAvailable;
  FPlace := APlace;
end;

class function TAtlasMultiCaretsAdapter.CaretsOf(const ASpans: TArray<TAtlasCaretSpan>): TAtlasCarets;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ASpans));
  for mIndex := 0 to High(ASpans) do
  begin
    Result[mIndex] := TAtlasCaret.Range(ASpans[mIndex].AnchorLine, ASpans[mIndex].AnchorCharacter,
      ASpans[mIndex].Line, ASpans[mIndex].Character);
  end;
end;

function TAtlasMultiCaretsAdapter.Available: Boolean;
begin
  Result := FAvailable();
end;

function TAtlasMultiCaretsAdapter.Place(const AFileName: string; const ASpans: TArray<TAtlasCaretSpan>): Boolean;
begin
  Result := (Length(ASpans) > 0) and FAvailable() and FPlace(AFileName, CaretsOf(ASpans));
end;

end.
