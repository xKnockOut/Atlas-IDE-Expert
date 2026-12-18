/// <summary>Ausgeblendete Elemente der Leisten aller Andockfenster als ein Text
/// (ui.windowBars.hiddenControls).</summary>
/// <remarks>
/// Ausgeblendete Elemente der Leisten aller Andockfenster als ein Text (ui.windowBars.hiddenControls), ohne VCL und
/// OTA. Form: je Fenster „fenster:element,element“, Fenster durch Semikolon getrennt, z. B.
/// „atlas.tests:refresh,flaky;debugger.breakpoints:tag“. Gemerkt werden die AUSgeblendeten Elemente, damit neue
/// Elemente eines Fensters sichtbar dazukommen. Welche Elemente ein Fenster kennt, weiß nur das Fenster
/// (TAtlasBarCustomizer); hier gilt jede Kennung aus Buchstaben, Ziffern, Punkt, Binde- und Unterstrich.
/// - Normalize liest jede Kennung höchstens einmal je Fenster (ohne Groß-/Kleinschreibung, erste Schreibweise
///   bleibt), führt doppelte Fenster zusammen, lässt leere Fenster und ungültige Kennungen weg und ordnet die
///   Fenster nach Namen, damit gleiche Einstellungen gleich aussehen.
/// - HiddenOf liest die Liste eines Fensters, WithHidden ersetzt sie (leer = Fenster fällt weg).
/// </remarks>
unit Atlas.Plugin.Settings.WindowBars;

interface

type
  TAtlasWindowBars = class
  public const
    cWindowDelimiter = ';';
    cNameDelimiter = ':';
    cItemDelimiter = ',';
  public
    /// <summary>Gültige Kennung eines Fensters oder Elements (nicht leer, nur a–z, A–Z, 0–9, Punkt, -, _).</summary>
    class function IsValidId(const AId: string): Boolean; static;
    /// <summary>Text AText zerlegt und in Normalform wieder zusammengesetzt.</summary>
    class function Normalize(const AText: string): string; static;
    /// <summary>Ausgeblendete Elemente von AWindow in ihrer Reihenfolge; leer, wenn das Fenster fehlt.</summary>
    class function HiddenOf(const AText, AWindow: string): TArray<string>; static;
    /// <summary>AText mit AHidden als Liste von AWindow; die übrigen Fenster bleiben.</summary>
    class function WithHidden(const AText, AWindow: string; const AHidden: TArray<string>): string; static;
    /// <summary>Fenster mit mindestens einem ausgeblendeten Element.</summary>
    class function Windows(const AText: string): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.ItemList;

type
  TWindowEntry = record
    Window: string;
    Items: TArray<string>;
  end;

function IndexOfWindow(const AEntries: TArray<TWindowEntry>; const AWindow: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AEntries) do
  begin
    if SameText(AEntries[mIndex].Window, AWindow) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Gültige Kennungen aus AText (durch Komma getrennt), jede einmal, an AItems angehängt.</summary>
function AddItems(const AItems: TArray<string>; const AText: string): TArray<string>;
var
  mPart, mId: string;
begin
  Result := Copy(AItems);
  for mPart in AText.Split([TAtlasWindowBars.cItemDelimiter]) do
  begin
    mId := Trim(mPart);
    if TAtlasWindowBars.IsValidId(mId) and not TAtlasItemList.Contains(Result, mId) then
    begin
      Result := Result + [mId];
    end;
  end;
end;

function ParseEntries(const AText: string): TArray<TWindowEntry>;
var
  mPart, mWindow: string;
  mColon, mIndex: Integer;
  mEntry: TWindowEntry;
begin
  Result := nil;
  for mPart in AText.Split([TAtlasWindowBars.cWindowDelimiter]) do
  begin
    mColon := Pos(TAtlasWindowBars.cNameDelimiter, mPart);
    if mColon = 0 then
    begin
      Continue;
    end;
    mWindow := Trim(Copy(mPart, 1, mColon - 1));
    if not TAtlasWindowBars.IsValidId(mWindow) then
    begin
      Continue;
    end;
    mIndex := IndexOfWindow(Result, mWindow);
    if mIndex < 0 then
    begin
      mEntry.Window := mWindow;
      mEntry.Items := nil;
      Result := Result + [mEntry];
      mIndex := High(Result);
    end;
    Result[mIndex].Items := AddItems(Result[mIndex].Items, Copy(mPart, mColon + 1, MaxInt));
  end;
end;

function FormatEntries(const AEntries: TArray<TWindowEntry>): string;
var
  mSorted: TArray<TWindowEntry>;
  mEntry, mSwap: TWindowEntry;
  mIndex, mInner: Integer;
  mParts: TArray<string>;
begin
  mSorted := nil;
  for mEntry in AEntries do
  begin
    if Length(mEntry.Items) > 0 then
    begin
      mSorted := mSorted + [mEntry];
    end;
  end;
  // Wenige Fenster: Einfügen genügt; Namen sind eindeutig (ParseEntries führt zusammen).
  for mIndex := 1 to High(mSorted) do
  begin
    mInner := mIndex;
    while (mInner > 0) and (CompareText(mSorted[mInner - 1].Window, mSorted[mInner].Window) > 0) do
    begin
      mSwap := mSorted[mInner - 1];
      mSorted[mInner - 1] := mSorted[mInner];
      mSorted[mInner] := mSwap;
      Dec(mInner);
    end;
  end;
  mParts := nil;
  for mEntry in mSorted do
  begin
    mParts := mParts + [mEntry.Window + TAtlasWindowBars.cNameDelimiter +
      string.Join(TAtlasWindowBars.cItemDelimiter, mEntry.Items)];
  end;
  Result := string.Join(TAtlasWindowBars.cWindowDelimiter, mParts);
end;

{ TAtlasWindowBars }

class function TAtlasWindowBars.IsValidId(const AId: string): Boolean;
var
  mChar: Char;
begin
  if AId = '' then
  begin
    Exit(False);
  end;
  for mChar in AId do
  begin
    if not CharInSet(mChar, ['a'..'z', 'A'..'Z', '0'..'9', '.', '-', '_']) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

class function TAtlasWindowBars.Normalize(const AText: string): string;
begin
  Result := FormatEntries(ParseEntries(AText));
end;

class function TAtlasWindowBars.HiddenOf(const AText, AWindow: string): TArray<string>;
var
  mEntries: TArray<TWindowEntry>;
  mIndex: Integer;
begin
  mEntries := ParseEntries(AText);
  mIndex := IndexOfWindow(mEntries, Trim(AWindow));
  if mIndex < 0 then
  begin
    Result := nil;
    Exit;
  end;
  Result := mEntries[mIndex].Items;
end;

class function TAtlasWindowBars.WithHidden(const AText, AWindow: string; const AHidden: TArray<string>): string;
var
  mEntries: TArray<TWindowEntry>;
  mIndex: Integer;
  mEntry: TWindowEntry;
begin
  mEntries := ParseEntries(AText);
  if not IsValidId(Trim(AWindow)) then
  begin
    Exit(FormatEntries(mEntries));
  end;
  mIndex := IndexOfWindow(mEntries, Trim(AWindow));
  if mIndex < 0 then
  begin
    mEntry.Window := Trim(AWindow);
    mEntry.Items := nil;
    mEntries := mEntries + [mEntry];
    mIndex := High(mEntries);
  end;
  mEntries[mIndex].Items := AddItems(nil, string.Join(cItemDelimiter, AHidden));
  Result := FormatEntries(mEntries);
end;

class function TAtlasWindowBars.Windows(const AText: string): TArray<string>;
var
  mEntry: TWindowEntry;
begin
  Result := nil;
  for mEntry in ParseEntries(Normalize(AText)) do
  begin
    Result := Result + [mEntry.Window];
  end;
end;

end.
