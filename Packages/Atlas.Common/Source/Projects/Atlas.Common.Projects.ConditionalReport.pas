/// <summary>Bericht „Bedingte Symbole“ (#572) als Markdown oder JSON für MCP, Serverbefehl und Fenster.</summary>
/// <remarks>
/// Bericht „Bedingte Symbole“ (#572) für get_conditional_symbols, den Serverbefehl atlas.server.conditionalSymbols und
/// das Fenster des Plugins.
///
/// Markdown: Überschrift mit der Zahl der Auffälligkeiten, ein Hinweis bei unlesbaren Include-Dateien, dann eine
/// Tabelle: Symbol, Befund, Zahl der Abfragen und woher das Symbol kommt (Compiler, Projektoptionen, {$DEFINE},
/// conditionals.external).
///
/// JSON (Format 1):
///   {"format": 1, "project": "C:\\P\\App.dproj", "columns": ["Basis", "Debug, Win32"], "files": 12,
///    "issueCount": 2, "uncertain": false,
///    "symbols": [{"name": "DEBUG", "status": "ok", "queries": 3, "unknownQueries": 0, "definitions": 1,
///                 "compiler": false, "external": false, "projectColumns": ["Debug, Win32"],
///                 "queryPlaces": [{"file": "C:\\P\\Main.pas", "line": 12, "column": 8}],
///                 "definitionPlaces": [{"file": "C:\\P\\Main.pas", "line": 3, "column": 10}]}]}
/// status: ok, unknown (mindestens eine Abfrage hat in ihrer Datei immer dasselbe Ergebnis: Regel undefined-
/// conditional) oder unused (gesetzt, aber nie abgefragt). line und column zählen ab 1; queryPlaces und
/// definitionPlaces nennen höchstens cMaxPlaces Stellen, queries und definitions die ganze Zahl.</remarks>
unit Atlas.Common.Projects.ConditionalReport;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Projects.ConditionalSymbols;

type
  /// <summary>Welche Symbole der Bericht nennt und wie viele Zeilen die Tabelle zeigt.</summary>
  TConditionalReportOptions = record
    /// <summary>Nur dieses Symbol (ohne Groß-/Kleinschreibung), auch ohne Befund; '' = nach All.</summary>
    Symbol: string;
    /// <summary>Auch Symbole ohne Befund; sonst nur unbekannte und ungenutzte.</summary>
    All: Boolean;
    /// <summary>Höchstzahl der Zeilen in der Markdown-Tabelle (0 = cDefaultLimit, kleiner als 0 = alle).</summary>
    Limit: Integer;
  end;

  TConditionalReports = class
  public const
    cFormat = 1;
    /// <summary>Höchstzahl der Zeilen in der Tabelle, wenn der Aufrufer nichts vorgibt.</summary>
    cDefaultLimit = 50;
    /// <summary>Höchstzahl der Stellen je Symbol im JSON.</summary>
    cMaxPlaces = 20;
  public
    /// <summary>Die Symbole, die der Bericht nennt, in der Reihenfolge der Übersicht.</summary>
    class function Selected(const AOverview: TConditionalOverview; const AOptions: TConditionalReportOptions):
      TArray<TConditionalEntry>; static;
    /// <summary>Zahl der Symbole mit Befund (unbekannt oder ungenutzt).</summary>
    class function IssueCount(const AOverview: TConditionalOverview): Integer; static;
    /// <summary>Markdown-Bericht.</summary>
    class function Markdown(const AOverview: TConditionalOverview; const AOptions: TConditionalReportOptions): string;
      static;
    /// <summary>Daten wie im Kopf der Unit; der Aufrufer übernimmt das Objekt.</summary>
    class function JsonObject(const AOverview: TConditionalOverview; const AOptions: TConditionalReportOptions):
      TJSONObject; static;
    /// <summary>Daten wie im Kopf der Unit als Text, Umlaute unmaskiert.</summary>
    class function Json(const AOverview: TConditionalOverview; const AOptions: TConditionalReportOptions): string;
      static;
    /// <summary>Kennung des Befunds im JSON ("unknown").</summary>
    class function StatusName(AStatus: TConditionalStatus): string; static;
    /// <summary>Der Befund in Worten, in der Sprache des Prozesses.</summary>
    class function StatusText(AStatus: TConditionalStatus): string; static;
  end;

implementation

uses
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TConditionalReportText = (Heading, HeadingNone, Uncertain, ColumnSymbol, ColumnStatus, ColumnQueries, ColumnSetBy,
    StatusOk, StatusUnknown, StatusUnused, SourceCompiler, SourceOptions, AllConfigurations, SourceDefine,
    SourceExternal, NotSet, More, NoSymbol);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TConditionalReportText] of TAtlasText = (
    (De: 'Bedingte Symbole: %d Auffälligkeiten in %d Dateien (%s)';
     En: 'Conditional symbols: %d findings in %d files (%s)'),
    (De: 'Bedingte Symbole: keine Auffälligkeiten in %d Dateien (%s)';
     En: 'Conditional symbols: no findings in %d files (%s)'),
    (De: 'Unsicher: Mindestens eine Include-Datei war nicht lesbar; was sie definiert, ist unbekannt, und die ' +
      'Abfragen der Dateien, die sie einbinden, gelten nicht als unbekannt.';
     En: 'Uncertain: at least one include file could not be read; what it defines is unknown, and the tests in ' +
      'the files that include it are not counted as unknown.'),
    (De: 'Symbol'; En: 'Symbol'),
    (De: 'Befund'; En: 'Finding'),
    (De: 'Abfragen'; En: 'Tests'),
    (De: 'Gesetzt durch'; En: 'Set by'),
    (De: 'in Ordnung'; En: 'ok'),
    (De: 'unbekannt'; En: 'unknown'),
    (De: 'nie abgefragt'; En: 'never tested'),
    (De: 'Compiler'; En: 'compiler'),
    (De: 'Projektoptionen: %s'; En: 'project options: %s'),
    (De: 'alle Konfigurationen'; En: 'all configurations'),
    (De: '{$DEFINE} in %s'; En: '{$DEFINE} in %s'),
    (De: 'conditionals.external'; En: 'conditionals.external'),
    (De: '–'; En: '–'),
    (De: '… %d weitere'; En: '… %d more'),
    (De: 'Das Symbol %s kommt im Projekt nicht vor.'; En: 'The symbol %s does not occur in the project.'));

  cStatusNames: array[TConditionalStatus] of string = ('ok', 'unknown', 'unused');
  cStatusTexts: array[TConditionalStatus] of TConditionalReportText = (TConditionalReportText.StatusOk,
    TConditionalReportText.StatusUnknown, TConditionalReportText.StatusUnused);

function Limited(ACount, ALimit: Integer): Integer;
begin
  Result := ALimit;
  if ALimit = 0 then
  begin
    Result := TConditionalReports.cDefaultLimit;
  end;
  if (Result < 0) or (Result > ACount) then
  begin
    Result := ACount;
  end;
end;

/// <summary>Dateiname ohne Ordner, auch bei Pfaden mit dem jeweils anderen Trenner: ExtractFileName trennt unter
/// Windows nur an "\" und "/" bliebe im Namen.</summary>
function NameOnly(const APath: string): string;
begin
  Result := ExtractFileName(StringReplace(StringReplace(APath, '\', PathDelim, [rfReplaceAll]), '/', PathDelim,
    [rfReplaceAll]));
end;

function Description(const AOverview: TConditionalOverview): string;
begin
  Result := NameOnly(AOverview.Project);
end;

/// <summary>Datei und Zeile einer Stelle für den Text: "Main.pas:12".</summary>
function PlaceText(const APlace: TConditionalPlace): string;
begin
  Result := NameOnly(APlace.FileName) + ':' +
    IntToStr(APlace.Range.StartPos.Line + 1);
end;

function ProjectColumnsText(const AEntry: TConditionalEntry; const AOverview: TConditionalOverview): string;
var
  mColumn: string;
begin
  if Length(AEntry.Columns) >= Length(AOverview.Columns) then
  begin
    Exit(cTexts[TConditionalReportText.AllConfigurations].Text);
  end;
  Result := '';
  for mColumn in AEntry.Columns do
  begin
    if Result <> '' then
    begin
      Result := Result + '; ';
    end;
    Result := Result + mColumn;
  end;
end;

procedure Append(var AText: string; const APart: string);
begin
  if AText <> '' then
  begin
    AText := AText + '<br>';
  end;
  AText := AText + APart;
end;

/// <summary>Woher das Symbol kommt, eine Quelle je Zeile; "–", wenn nirgends.</summary>
function SetByText(const AEntry: TConditionalEntry; const AOverview: TConditionalOverview): string;
begin
  Result := '';
  if AEntry.Compiler then
  begin
    Append(Result, cTexts[TConditionalReportText.SourceCompiler].Text);
  end;
  if Length(AEntry.Columns) > 0 then
  begin
    Append(Result, cTexts[TConditionalReportText.SourceOptions].Fmt([ProjectColumnsText(AEntry, AOverview)]));
  end;
  if Length(AEntry.Definitions) > 0 then
  begin
    Append(Result, cTexts[TConditionalReportText.SourceDefine].Fmt([PlaceText(AEntry.Definitions[0])]));
  end;
  if AEntry.External then
  begin
    Append(Result, cTexts[TConditionalReportText.SourceExternal].Text);
  end;
  if Result = '' then
  begin
    Result := cTexts[TConditionalReportText.NotSet].Text;
  end;
end;

function Table(const AOverview: TConditionalOverview; const AEntries: TArray<TConditionalEntry>; ALimit: Integer):
  string;
var
  mShown, mIndex: Integer;
  mEntry: TConditionalEntry;
begin
  Result := '';
  if Length(AEntries) = 0 then
  begin
    Exit;
  end;
  Result := Format('| %s | %s | %s | %s |', [cTexts[TConditionalReportText.ColumnSymbol].Text,
    cTexts[TConditionalReportText.ColumnStatus].Text, cTexts[TConditionalReportText.ColumnQueries].Text,
    cTexts[TConditionalReportText.ColumnSetBy].Text]) + sLineBreak + '|---|---|---|---|' + sLineBreak;
  mShown := Limited(Length(AEntries), ALimit);
  for mIndex := 0 to mShown - 1 do
  begin
    mEntry := AEntries[mIndex];
    Result := Result + Format('| `%s` | %s | %d | %s |', [mEntry.Name, TConditionalReports.StatusText(mEntry.Status),
      Length(mEntry.Queries), SetByText(mEntry, AOverview)]) + sLineBreak;
  end;
  if Length(AEntries) > mShown then
  begin
    Result := Result + sLineBreak + cTexts[TConditionalReportText.More].Fmt([Length(AEntries) - mShown]) + sLineBreak;
  end;
end;

{ TConditionalReports }

class function TConditionalReports.StatusName(AStatus: TConditionalStatus): string;
begin
  Result := cStatusNames[AStatus];
end;

class function TConditionalReports.StatusText(AStatus: TConditionalStatus): string;
begin
  Result := cTexts[cStatusTexts[AStatus]].Text;
end;

class function TConditionalReports.IssueCount(const AOverview: TConditionalOverview): Integer;
var
  mEntry: TConditionalEntry;
begin
  Result := 0;
  for mEntry in AOverview.Entries do
  begin
    if mEntry.Status <> TConditionalStatus.Ok then
    begin
      Inc(Result);
    end;
  end;
end;

class function TConditionalReports.Selected(const AOverview: TConditionalOverview;
  const AOptions: TConditionalReportOptions): TArray<TConditionalEntry>;
var
  mEntry: TConditionalEntry;
  mName: string;
begin
  Result := nil;
  mName := UpperCase(Trim(AOptions.Symbol));
  for mEntry in AOverview.Entries do
  begin
    if ((mName <> '') and (mEntry.Name = mName)) or
      ((mName = '') and (AOptions.All or (mEntry.Status <> TConditionalStatus.Ok))) then
    begin
      Result := Result + [mEntry];
    end;
  end;
end;

class function TConditionalReports.Markdown(const AOverview: TConditionalOverview;
  const AOptions: TConditionalReportOptions): string;
var
  mEntries: TArray<TConditionalEntry>;
begin
  mEntries := Selected(AOverview, AOptions);
  if IssueCount(AOverview) = 0 then
  begin
    Result := '# ' + cTexts[TConditionalReportText.HeadingNone].Fmt([AOverview.Files, Description(AOverview)]);
  end
  else
  begin
    Result := '# ' + cTexts[TConditionalReportText.Heading].Fmt([IssueCount(AOverview), AOverview.Files,
      Description(AOverview)]);
  end;
  Result := Result + sLineBreak + sLineBreak;
  if AOverview.Uncertain then
  begin
    Result := Result + cTexts[TConditionalReportText.Uncertain].Text + sLineBreak + sLineBreak;
  end;
  if (Trim(AOptions.Symbol) <> '') and (Length(mEntries) = 0) then
  begin
    Result := Result + cTexts[TConditionalReportText.NoSymbol].Fmt([UpperCase(Trim(AOptions.Symbol))]) + sLineBreak;
  end;
  Result := TrimRight(Result + Table(AOverview, mEntries, AOptions.Limit)) + sLineBreak;
end;

function PlaceJson(const APlace: TConditionalPlace): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', APlace.FileName);
  Result.AddPair('line', TJSONNumber.Create(APlace.Range.StartPos.Line + 1));
  Result.AddPair('column', TJSONNumber.Create(APlace.Range.StartPos.Character + 1));
end;

function PlacesJson(const APlaces: TArray<TConditionalPlace>): TJSONArray;
var
  mIndex: Integer;
begin
  Result := TJSONArray.Create;
  for mIndex := 0 to High(APlaces) do
  begin
    if mIndex >= TConditionalReports.cMaxPlaces then
    begin
      Break;
    end;
    Result.AddElement(PlaceJson(APlaces[mIndex]));
  end;
end;

function EntryJson(const AEntry: TConditionalEntry): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AEntry.Name);
  Result.AddPair('status', TConditionalReports.StatusName(AEntry.Status));
  Result.AddPair('queries', TJSONNumber.Create(Length(AEntry.Queries)));
  Result.AddPair('unknownQueries', TJSONNumber.Create(Length(AEntry.Unknown)));
  Result.AddPair('definitions', TJSONNumber.Create(Length(AEntry.Definitions)));
  Result.AddPair('compiler', TJSONBool.Create(AEntry.Compiler));
  Result.AddPair('external', TJSONBool.Create(AEntry.External));
  Result.AddPair('projectColumns', TJsonBuild.Strings(AEntry.Columns));
  Result.AddPair('queryPlaces', PlacesJson(AEntry.Queries));
  Result.AddPair('definitionPlaces', PlacesJson(AEntry.Definitions));
end;

class function TConditionalReports.JsonObject(const AOverview: TConditionalOverview;
  const AOptions: TConditionalReportOptions): TJSONObject;
var
  mSymbols: TJSONArray;
  mEntry: TConditionalEntry;
begin
  mSymbols := TJSONArray.Create;
  for mEntry in Selected(AOverview, AOptions) do
  begin
    mSymbols.AddElement(EntryJson(mEntry));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('format', TJSONNumber.Create(cFormat));
  Result.AddPair('project', AOverview.Project);
  Result.AddPair('columns', TJsonBuild.Strings(AOverview.Columns));
  Result.AddPair('files', TJSONNumber.Create(AOverview.Files));
  Result.AddPair('issueCount', TJSONNumber.Create(IssueCount(AOverview)));
  Result.AddPair('uncertain', TJSONBool.Create(AOverview.Uncertain));
  Result.AddPair('symbols', mSymbols);
end;

class function TConditionalReports.Json(const AOverview: TConditionalOverview;
  const AOptions: TConditionalReportOptions): string;
begin
  Result := TJsonBuild.TextAndFree(JsonObject(AOverview, AOptions));
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Projects.ConditionalReport', cTexts);

end.
