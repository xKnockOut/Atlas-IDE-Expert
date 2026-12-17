/// <summary>Liste bekannter Elemente einer Leiste als Text, für „Leiste anpassen“ mit Häkchen.</summary>
/// <remarks>
/// Liste bekannter Elemente einer Leiste als Text, ohne VCL und OTA (#3541). Gemeinsame Grundlage für
/// „Leiste anpassen“ mit Häkchen: Atlas-Statusleiste (editor.statusBar.items, sichtbare Elemente) und
/// Werkzeugleiste des Fensters „Atlas-Prüfung“ (problems.window.hiddenControls, ausgeblendete Elemente).
/// - AKnown sind alle Kennungen in der Vorgabe-Reihenfolge, in ihrer Schreibweise.
/// - Parse liest nur bekannte Kennungen (ohne Groß-/Kleinschreibung, in der Schreibweise aus AKnown), jede
///   höchstens einmal, in der Reihenfolge des Textes; Normalize schreibt die Liste in dieser Form, durch Komma
///   getrennt. Eine leere Liste bleibt leer.
/// - Toggle nimmt eine vorhandene Kennung heraus bzw. setzt eine fehlende an ihre Stelle nach der Vorgabe (vor die
///   erste vorhandene, die in AKnown nach ihr steht); eine eigene Reihenfolge der übrigen bleibt.
/// </remarks>
unit Atlas.Plugin.Settings.ItemList;

interface

uses
  System.SysUtils;

type
  TAtlasItemList = class
  public const
    cDelimiter = ',';
  public
    /// <summary>Kennung aus AKnown in ihrer Schreibweise; '' für Unbekanntes.</summary>
    class function Canonical(const AKnown: TArray<string>; const AId: string): string; static;
    /// <summary>Bekannte Kennungen in Reihenfolge, jede einmal; Unbekanntes und Leerraum fallen weg.</summary>
    class function Parse(const AKnown: TArray<string>; const AText: string): TArray<string>; static;
    /// <summary>Elemente AItems als kommagetrennter Text.</summary>
    class function Format(const AItems: TArray<string>): string; static;
    /// <summary>Format über Parse.</summary>
    class function Normalize(const AKnown: TArray<string>; const AText: string): string; static;
    /// <summary>Steht AId in AItems (ohne Groß-/Kleinschreibung)?</summary>
    class function Contains(const AItems: TArray<string>; const AId: string): Boolean; static;
    /// <summary>AId herausnehmen bzw. an seiner Vorgabe-Stelle einsetzen.</summary>
    class function Toggle(const AKnown, AItems: TArray<string>; const AId: string): TArray<string>; static;
  end;

implementation

function RankOf(const AKnown: TArray<string>; const AId: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AKnown) do
  begin
    if SameText(AKnown[mIndex], AId) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

{ TAtlasItemList }

class function TAtlasItemList.Canonical(const AKnown: TArray<string>; const AId: string): string;
var
  mRank: Integer;
begin
  mRank := RankOf(AKnown, Trim(AId));
  if mRank < 0 then
  begin
    Exit('');
  end;
  Result := AKnown[mRank];
end;

class function TAtlasItemList.Parse(const AKnown: TArray<string>; const AText: string): TArray<string>;
var
  mPart, mId: string;
begin
  Result := nil;
  for mPart in AText.Split([cDelimiter]) do
  begin
    mId := Canonical(AKnown, mPart);
    if (mId <> '') and not Contains(Result, mId) then
    begin
      Result := Result + [mId];
    end;
  end;
end;

class function TAtlasItemList.Format(const AItems: TArray<string>): string;
begin
  Result := string.Join(cDelimiter, AItems);
end;

class function TAtlasItemList.Normalize(const AKnown: TArray<string>; const AText: string): string;
begin
  Result := Format(Parse(AKnown, AText));
end;

class function TAtlasItemList.Contains(const AItems: TArray<string>; const AId: string): Boolean;
var
  mItem: string;
begin
  for mItem in AItems do
  begin
    if SameText(mItem, AId) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasItemList.Toggle(const AKnown, AItems: TArray<string>; const AId: string): TArray<string>;
var
  mId: string;
  mIndex, mRank: Integer;
begin
  Result := Parse(AKnown, Format(AItems));
  mId := Canonical(AKnown, AId);
  if mId = '' then
  begin
    Exit;
  end;
  for mIndex := 0 to High(Result) do
  begin
    if Result[mIndex] = mId then
    begin
      Delete(Result, mIndex, 1);
      Exit;
    end;
  end;
  mRank := RankOf(AKnown, mId);
  mIndex := 0;
  while (mIndex <= High(Result)) and (RankOf(AKnown, Result[mIndex]) < mRank) do
  begin
    Inc(mIndex);
  end;
  Insert(mId, Result, mIndex);
end;

end.
