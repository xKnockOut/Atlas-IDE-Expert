/// <summary>Begründungen nach Marken filtern und für den Index als Zeichenkette schreiben und lesen (#1123).</summary>
unit Atlas.Common.Rationale.Entries;

interface

uses
  Atlas.Common.Rationale.Contract;

type
  /// <summary>Begründungen nach Marken filtern und für den Index als Zeichenkette schreiben und lesen (#1123).</summary>
  TRationale = class abstract
  public const
    /// <summary>Höchstens so viele Zeichen des Texts; der Rest fällt weg.</summary>
    cMaxText = 300;
    /// <summary>Höchstens so viele Einträge je Symbol bzw. Unit im Index.</summary>
    cMaxEntries = 20;
    /// <summary>Ordner der Architekturentscheidungen, wenn hints.adrFolder fehlt.</summary>
    cDefaultAdrFolder = 'docs/adr';
  public
    /// <summary>NOTE, WHY, HACK, IMPORTANT, RATIONALE.</summary>
    class function DefaultMarkers: TArray<string>; static;
    /// <summary>Steht AMarker in AMarkers (Groß-/Kleinschreibung egal)?</summary>
    class function HasMarker(const AMarkers: TArray<string>; const AMarker: string): Boolean; static;
    /// <summary>Einträge, deren Marke in AMarkers und nicht in AExcluded (TODO-Marken) steht, in Reihenfolge.
    /// </summary>
    class function Filter(const AEntries: TArray<TRationaleEntry>; const AMarkers,
      AExcluded: TArray<string>): TArray<TRationaleEntry>; static;
    /// <summary>Eintrag als eine Zeichenkette für den Index: Marke, Zeile und Text durch Tabulatoren getrennt.
    /// </summary>
    class function Encode(const AEntry: TRationaleEntry): string; static;
    /// <summary>Liest einen mit Encode geschriebenen Eintrag; False, wenn AValue nicht „Marke Tab Zeile Tab Text“
    /// ist.</summary>
    class function TryDecode(const AValue: string; out AEntry: TRationaleEntry): Boolean; static;
    /// <summary>Encode für jeden Eintrag, Reihenfolge bleibt.</summary>
    class function EncodeAll(const AEntries: TArray<TRationaleEntry>): TArray<string>; static;
    /// <summary>TryDecode für jeden Wert; ungültige Werte fallen weg.</summary>
    class function DecodeAll(const AValues: TArray<string>): TArray<TRationaleEntry>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

{ TRationale }

class function TRationale.DefaultMarkers: TArray<string>;
begin
  Result := TArray<string>.Create('NOTE', 'WHY', 'HACK', 'IMPORTANT', 'RATIONALE');
end;

class function TRationale.HasMarker(const AMarkers: TArray<string>; const AMarker: string): Boolean;
var
  mMarker: string;
begin
  for mMarker in AMarkers do
  begin
    if SameText(Trim(mMarker), AMarker) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TRationale.Filter(const AEntries: TArray<TRationaleEntry>; const AMarkers,
  AExcluded: TArray<string>): TArray<TRationaleEntry>;
var
  mEntry: TRationaleEntry;
begin
  Result := nil;
  for mEntry in AEntries do
  begin
    if HasMarker(AMarkers, mEntry.Marker) and not HasMarker(AExcluded, mEntry.Marker) then
    begin
      Result := Result + [mEntry];
    end;
  end;
end;

class function TRationale.Encode(const AEntry: TRationaleEntry): string;
begin
  Result := AEntry.Marker + #9 + IntToStr(AEntry.Line) + #9 + AEntry.Text;
end;

class function TRationale.TryDecode(const AValue: string; out AEntry: TRationaleEntry): Boolean;
var
  mFirst, mSecond, mLine: Integer;
begin
  AEntry := Default(TRationaleEntry);
  mFirst := Pos(#9, AValue);
  mSecond := PosEx(#9, AValue, mFirst + 1);
  Result := (mFirst > 1) and (mSecond > mFirst) and
    TryStrToInt(Copy(AValue, mFirst + 1, mSecond - mFirst - 1), mLine);
  if Result then
  begin
    AEntry := TRationaleEntry.Create(Copy(AValue, 1, mFirst - 1), Copy(AValue, mSecond + 1, MaxInt), mLine);
  end;
end;

class function TRationale.EncodeAll(const AEntries: TArray<TRationaleEntry>): TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AEntries));
  for mIndex := 0 to High(AEntries) do
  begin
    Result[mIndex] := Encode(AEntries[mIndex]);
  end;
end;

class function TRationale.DecodeAll(const AValues: TArray<string>): TArray<TRationaleEntry>;
var
  mValue: string;
  mEntry: TRationaleEntry;
begin
  Result := nil;
  for mValue in AValues do
  begin
    if TryDecode(mValue, mEntry) then
    begin
      Result := Result + [mEntry];
    end;
  end;
end;

end.
