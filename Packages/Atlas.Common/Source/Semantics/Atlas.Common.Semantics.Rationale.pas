/// <summary>Begründungen eines Symbols aus dem Index für Hover und MCP (#1123).</summary>
/// <remarks>
/// OfSymbol sammelt die Einträge eines Symbols aus dem Index, bei Routinen mit getrennter Implementierung auch die aus
/// dem Rumpf (der Index führt Deklaration und Implementierung als zwei Symbole). Select wählt nach TRationaleOptions
/// aus: hints.rationale, hints.rationaleMarkers und hints.adrFolder; die Marken der TODO-Übersicht (#68, Vorgabe TODO
/// und FIXME, Option keywords der Regel todo-comment) fallen immer weg, damit eine Marke nur in einer der beiden
/// Listen erscheint. Ausgabe als Markdown, Klartext und als Abschnitte "rationale" der strukturierten Doku (#654), je
/// Eintrag ein Abschnitt mit der Marke als Name:
///   - ADR-0007 mit passender Datei im ADR-Ordner wird ein Verweis (ref) mit
///     Fundort, den das Plugin in der IDE öffnet; ohne Datei bleibt er Text.
///   - #312 wird ein Link "issue:312"; das Plugin löst ihn über den Tracker
///     der Willkommensseite (#765) auf, ohne Tracker ist er nicht anklickbar.
///   - URLs werden Links.</remarks>
unit Atlas.Common.Semantics.Rationale;

interface

uses
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Rationale.Contract,
  Atlas.Common.Semantics.Hints.Settings;

type
  /// <summary>Einstellungen für Begründungen in Hover und MCP.</summary>
  TRationaleOptions = record
    /// <summary>hints.rationale: Begründungen in Hover und get_declaration.</summary>
    Enabled: Boolean;
    Markers: TArray<string>;
    /// <summary>Marken der TODO-Übersicht; erscheinen nie als Begründung.</summary>
    Excluded: TArray<string>;
    /// <summary>Ordner der ADR-Dateien als voller Pfad; '' ohne.</summary>
    AdrFolder: string;
    /// <summary>Vorgaben: an, Marken TRationale.DefaultMarkers, ohne TODO und FIXME, kein ADR-Ordner.</summary>
    class function Default: TRationaleOptions; static;
    /// <summary>Aus den Einstellungen eines Arbeitsbereichs mit der Wurzel ARoot ('' ohne).</summary>
    class function FromSettings(const ASettings: TServerSettings; const ARoot: string): TRationaleOptions; static;
  end;

  TRationaleSelection = class
  public const
    cSectionKind = 'rationale';
    /// <summary>Ziel eines Issue-Links: issue:312.</summary>
    cIssuePrefix = 'issue:';
  public
    /// <summary>Einträge von ASymbol aus AUnit samt denen der Implementierung bzw. Deklaration derselben
    /// Routine, nach Zeile; ohne Doppelte.</summary>
    class function OfSymbol(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol): TArray<TRationaleEntry>;
      static;
    /// <summary>Marken laut AHints; ohne Angabe TRationale.DefaultMarkers.</summary>
    class function Markers(const AHints: THintSettings): TArray<string>; static;
    /// <summary>Einträge mit einer Marke aus AOptions.Markers und keiner aus AOptions.Excluded, in Reihenfolge.
    /// </summary>
    class function ByMarkers(const AEntries: TArray<TRationaleEntry>; const AOptions: TRationaleOptions):
      TArray<TRationaleEntry>; static;
    /// <summary>Wie ByMarkers; leer, wenn hints.rationale aus ist (Hover, get_declaration).</summary>
    class function Select(const AEntries: TArray<TRationaleEntry>; const AOptions: TRationaleOptions):
      TArray<TRationaleEntry>; static;
    /// <summary>Ordner der ADR-Dateien: AFolder (hints.adrFolder, '' = TRationale.cDefaultAdrFolder) relativ zu
    /// ARoot; absolute Pfade bleiben. '' für einen relativen Ordner ohne ARoot.</summary>
    class function AdrFolder(const AFolder, ARoot: string): string; static;
    /// <summary>Dateien (voller Pfad) im Ordner AFolder; leer, wenn er fehlt oder nicht lesbar ist.</summary>
    class function AdrFiles(const AFolder: string): TArray<string>; static;
    /// <summary>Je Eintrag ein Abschnitt "rationale" an ASections; Verweise auf ADR-Dateien aus AAdrFiles.
    /// </summary>
    class procedure AddSections(ASections: TJSONArray; const AEntries: TArray<TRationaleEntry>;
      const AAdrFiles: TArray<string>); static;
    /// <summary>"**Begründung**" mit je einer Zeile "- **WHY:** Text"; '' ohne Einträge.</summary>
    class function ToMarkdown(const AEntries: TArray<TRationaleEntry>): string; static;
    /// <summary>"Begründung" mit je einer Zeile "WHY: Text"; '' ohne Einträge.</summary>
    class function ToPlainText(const AEntries: TArray<TRationaleEntry>): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Rationale.References,
  Atlas.Common.Todos.Contract,
  Atlas.Common.Todos.Keywords,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Rationale.Entries,
  Atlas.Text.Arrays,
  Atlas.Text.PathKeys;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TRationaleText = (Rationale, Rationale2);

const
  cTexts: array[TRationaleText] of TAtlasText = (
    (De: '**Begründung**' + #10;
     En: '**Rationale**' + #10),
    (De: 'Begründung'; En: 'Rationale'));

{$SCOPEDENUMS OFF}

{ TRationaleOptions }

class function TRationaleOptions.Default: TRationaleOptions;
begin
  Result.Enabled := True;
  Result.Markers := TRationale.DefaultMarkers;
  Result.Excluded := TTodoKeywords.DefaultKeywords;
  Result.AdrFolder := '';
end;

class function TRationaleOptions.FromSettings(const ASettings: TServerSettings;
  const ARoot: string): TRationaleOptions;
var
  mHint: THintSettings;
begin
  mHint := THintSettings.From(ASettings);
  Result.Enabled := mHint.Rationale;
  Result.Markers := TRationaleSelection.Markers(mHint);
  Result.Excluded := TTodoKeywords.FromSettings(ASettings);
  Result.AdrFolder := TRationaleSelection.AdrFolder(mHint.AdrFolder, ARoot);
end;

{ TRationaleSelection }

function IsRoutine(AKind: TIndexSymbolKind): Boolean;
begin
  Result := AKind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
end;

/// <summary>Ist AOther eine weitere Deklaration derselben Routine wie ASymbol in der Datei AFile?</summary>
function IsCounterpart(const AUnit: TUnitIndex; const AOther, ASymbol: TIndexSymbol; const AFile: string): Boolean;
begin
  Result := (AOther.Kind = ASymbol.Kind) and SameText(AOther.Name, ASymbol.Name) and
    SameText(AOther.Container, ASymbol.Container) and
    not (AOther.SelectionRange.StartPos = ASymbol.SelectionRange.StartPos) and
    TPathKeys.Same(AUnit.SymbolFile(AOther), AFile);
end;

/// <summary>ASymbol und das Gegenstück derselben Routine in derselben Datei; bei Überladungen das mit gleichen
/// Parametertypen.</summary>
function PartsOf(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol): TArray<TIndexSymbol>;
var
  mCandidates: TArray<TIndexSymbol>;
  mOther: TIndexSymbol;
  mFile: string;
begin
  Result := [ASymbol];
  if not IsRoutine(ASymbol.Kind) then
  begin
    Exit;
  end;
  mFile := AUnit.SymbolFile(ASymbol);
  mCandidates := nil;
  for mOther in AUnit.Symbols do
  begin
    if IsCounterpart(AUnit, mOther, ASymbol, mFile) then
    begin
      mCandidates := mCandidates + [mOther];
    end;
  end;
  if Length(mCandidates) = 1 then
  begin
    Result := Result + mCandidates;
    Exit;
  end;
  for mOther in mCandidates do
  begin
    if TTextArrays.SameTexts(mOther.ParamTypes, ASymbol.ParamTypes) then
    begin
      Result := Result + [mOther];
      Exit;
    end;
  end;
end;

/// <summary>Steht in AEntries schon ein Eintrag mit Zeile und Marker von AEntry?</summary>
function HasEntry(const AEntries: TArray<TRationaleEntry>; const AEntry: TRationaleEntry): Boolean;
var
  mKnown: TRationaleEntry;
begin
  for mKnown in AEntries do
  begin
    if (mKnown.Line = AEntry.Line) and (mKnown.Marker = AEntry.Marker) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Nach Zeile; Einfügen hält gleiche Zeilen in ihrer Reihenfolge.</summary>
procedure SortByLine(var AEntries: TArray<TRationaleEntry>);
var
  mIndex, mInner: Integer;
  mSwap: TRationaleEntry;
begin
  for mIndex := 1 to High(AEntries) do
  begin
    mSwap := AEntries[mIndex];
    mInner := mIndex - 1;
    while (mInner >= 0) and (AEntries[mInner].Line > mSwap.Line) do
    begin
      AEntries[mInner + 1] := AEntries[mInner];
      Dec(mInner);
    end;
    AEntries[mInner + 1] := mSwap;
  end;
end;

{ TRationaleSelection }

class function TRationaleSelection.OfSymbol(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol):
  TArray<TRationaleEntry>;
var
  mPart: TIndexSymbol;
  mEntry: TRationaleEntry;
begin
  Result := nil;
  for mPart in PartsOf(AUnit, ASymbol) do
  begin
    for mEntry in TRationale.DecodeAll(mPart.Rationale) do
    begin
      if not HasEntry(Result, mEntry) then
      begin
        Result := Result + [mEntry];
      end;
    end;
  end;
  SortByLine(Result);
end;

class function TRationaleSelection.Markers(const AHints: THintSettings): TArray<string>;
begin
  Result := AHints.RationaleMarkers;
  if Length(Result) = 0 then
  begin
    Result := TRationale.DefaultMarkers;
  end;
end;

class function TRationaleSelection.ByMarkers(const AEntries: TArray<TRationaleEntry>;
  const AOptions: TRationaleOptions): TArray<TRationaleEntry>;
begin
  Result := TRationale.Filter(AEntries, AOptions.Markers, AOptions.Excluded);
end;

class function TRationaleSelection.Select(const AEntries: TArray<TRationaleEntry>;
  const AOptions: TRationaleOptions): TArray<TRationaleEntry>;
begin
  Result := nil;
  if AOptions.Enabled then
  begin
    Result := ByMarkers(AEntries, AOptions);
  end;
end;

class function TRationaleSelection.AdrFolder(const AFolder, ARoot: string): string;
begin
  Result := Trim(AFolder);
  if Result = '' then
  begin
    Result := TRationale.cDefaultAdrFolder;
  end;
  Result := StringReplace(StringReplace(Result, '/', PathDelim, [rfReplaceAll]), '\', PathDelim, [rfReplaceAll]);
  if TPath.IsPathRooted(Result) then
  begin
    Exit;
  end;
  if ARoot = '' then
  begin
    Exit('');
  end;
  Result := ExcludeTrailingPathDelimiter(TPath.Combine(ARoot, Result));
end;

class function TRationaleSelection.AdrFiles(const AFolder: string): TArray<string>;
var
  mFile: string;
begin
  Result := nil;
  if (AFolder = '') or not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  try
    for mFile in TDirectory.GetFiles(AFolder) do
    begin
      Result := Result + [mFile];
    end;
  except
    // Ordner nicht lesbar: Verweise bleiben Text.
    // EInOutError schließt EDirectoryNotFoundException ein.
    on EInOutError do
      Result := nil;
  end;
end;

function TextRun(const AText: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', 'text');
  Result.AddPair('text', AText);
end;

function LinkRun(const ALink: TRationaleLink; const AText: string; const AAdrFiles: TArray<string>): TJSONObject;
var
  mFile: string;
begin
  case ALink.Kind of
    TRationaleLinkKind.Adr:
      begin
        mFile := TRationaleReferences.AdrFile(ALink.Key, AAdrFiles);
        if mFile = '' then
        begin
          Exit(TextRun(AText));
        end;
        Result := TJSONObject.Create;
        Result.AddPair('kind', 'ref');
        Result.AddPair('text', AText);
        Result.AddPair('target', AText);
        Result.AddPair('name', AText);
        Result.AddPair('file', mFile);
        Result.AddPair('line', TJSONNumber.Create(0));
        Result.AddPair('character', TJSONNumber.Create(0));
      end;
    TRationaleLinkKind.Issue:
      begin
        Result := TJSONObject.Create;
        Result.AddPair('kind', 'link');
        Result.AddPair('text', AText);
        Result.AddPair('target', TRationaleSelection.cIssuePrefix + ALink.Key);
      end;
  else
    Result := TJSONObject.Create;
    Result.AddPair('kind', 'link');
    Result.AddPair('text', AText);
    Result.AddPair('target', ALink.Key);
  end;
end;

class procedure TRationaleSelection.AddSections(ASections: TJSONArray; const AEntries: TArray<TRationaleEntry>;
  const AAdrFiles: TArray<string>);
var
  mEntry: TRationaleEntry;
  mLink: TRationaleLink;
  mSection: TJSONObject;
  mRuns: TJSONArray;
  mPos: Integer;
begin
  for mEntry in AEntries do
  begin
    mSection := TJSONObject.Create;
    mSection.AddPair('kind', cSectionKind);
    mSection.AddPair('name', mEntry.Marker);
    mSection.AddPair('line', TJSONNumber.Create(mEntry.Line));
    mRuns := TJSONArray.Create;
    mPos := 0;
    for mLink in TRationaleReferences.Find(mEntry.Text) do
    begin
      if mLink.Start > mPos then
      begin
        mRuns.AddElement(TextRun(Copy(mEntry.Text, mPos + 1, mLink.Start - mPos)));
      end;
      mRuns.AddElement(LinkRun(mLink, Copy(mEntry.Text, mLink.Start + 1, mLink.Length), AAdrFiles));
      mPos := mLink.Start + mLink.Length;
    end;
    if mPos < Length(mEntry.Text) then
    begin
      mRuns.AddElement(TextRun(Copy(mEntry.Text, mPos + 1, MaxInt)));
    end;
    mSection.AddPair('runs', mRuns);
    ASections.AddElement(mSection);
  end;
end;

class function TRationaleSelection.ToMarkdown(const AEntries: TArray<TRationaleEntry>): string;
var
  mEntry: TRationaleEntry;
begin
  Result := '';
  if Length(AEntries) = 0 then
  begin
    Exit;
  end;
  Result := cTexts[TRationaleText.Rationale].Text;
  for mEntry in AEntries do
  begin
    Result := Result + #10 + '- **' + mEntry.Marker + ':** ' + mEntry.Text;
  end;
end;

class function TRationaleSelection.ToPlainText(const AEntries: TArray<TRationaleEntry>): string;
var
  mEntry: TRationaleEntry;
begin
  Result := '';
  if Length(AEntries) = 0 then
  begin
    Exit;
  end;
  Result := cTexts[TRationaleText.Rationale2].Text;
  for mEntry in AEntries do
  begin
    Result := Result + #10 + mEntry.Marker + ': ' + mEntry.Text;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Semantics.Rationale', cTexts);

end.
