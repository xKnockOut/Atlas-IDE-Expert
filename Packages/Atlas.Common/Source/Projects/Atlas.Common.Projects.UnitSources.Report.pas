/// <summary>Bericht „Suchpfad-Doktor“ (#2624) als Markdown oder JSON für MCP, Serverbefehl und Fenster.</summary>
/// <remarks>
/// Bericht „Suchpfad-Doktor“ (#2624) für get_unit_sources, den Serverbefehl atlas.server.unitSources und das Fenster
/// des Plugins.
///
/// Markdown: Überschrift mit der Zahl der Auffälligkeiten, ein Hinweis zu Ordnern mit offenem Makro (Bericht
/// „unsicher“), dann eine Tabelle: Unit, die gewinnende Fassung, die weiteren Fundorte und was auffällt.
///
/// JSON (Format 1):
///   {"format": 1, "project": "C:\\P\\App.dproj", "config": "Debug", "platform": "Win64", "examined": 120,
///    "issueCount": 3, "uncertain": false, "openFolders": ["$(Lib)\\Source"],
///    "units": [{"unit": "DUnitX.TestFramework", "issues": ["multiple"],
///               "hits": [{"origin": "searchPath", "folder": "C:\\Libs\\DUnitX\\Source", "unit":
///               "DUnitX.TestFramework",
///                         "source": {"file": "C:\\Libs\\DUnitX\\Source\\DUnitX.TestFramework.pas",
///                                    "stamp": "2026-10-02T07:12:00Z", "size": 120345},
///                         "compiled": null}]}]}
/// Der erste Fund einer Unit gewinnt. origin: projectFile, projectFolder, searchPath, dcuOutput, library; issues:
/// multiple, compiledWithoutSource, compiledOlder; stamp in UTC (fehlt, wenn Datum und Größe nicht zu lesen
/// waren).</remarks>
unit Atlas.Common.Projects.UnitSources.Report;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Projects.Contract.UnitSources;

type
  TUnitSourceReports = class
  public const
    cFormat = 1;
    /// <summary>Höchstzahl der Zeilen in der Tabelle, wenn der Aufrufer nichts vorgibt.</summary>
    cDefaultLimit = 50;
  public
    /// <summary>Markdown-Bericht; ALimit = Höchstzahl der Zeilen (0 = cDefaultLimit, kleiner als 0 = alle).</summary>
    class function Markdown(const AReport: TUnitSourceReport; ALimit: Integer = 0): string; static;
    /// <summary>Daten wie im Kopf der Unit; der Aufrufer übernimmt das Objekt.</summary>
    class function JsonObject(const AReport: TUnitSourceReport): TJSONObject; static;
    /// <summary>Daten wie im Kopf der Unit als Text, Umlaute unmaskiert.</summary>
    class function Json(const AReport: TUnitSourceReport): string; static;
    /// <summary>Kennung der Herkunft im JSON ("searchPath").</summary>
    class function OriginName(AOrigin: TUnitHitOrigin): string; static;
    /// <summary>Kennung der Auffälligkeit im JSON ("multiple").</summary>
    class function IssueName(AIssue: TUnitSourceIssue): string; static;
    /// <summary>Die Auffälligkeiten einer Unit in Worten, in der Sprache des Prozesses.</summary>
    class function IssueText(const AIssues: TUnitSourceIssues): string; static;
  end;

implementation

uses
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TUnitSourcesText = (Heading, HeadingNone, Uncertain, ColumnUnit, ColumnWins, ColumnAlso, ColumnNote, IssueMultiple,
    IssueCompiledWithoutSource, IssueCompiledOlder, NoSource, More, Kilobytes);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TUnitSourcesText] of TAtlasText = (
    (De: 'Suchpfad-Doktor: %d Auffälligkeiten in %d geprüften Units (%s)';
     En: 'Search path doctor: %d findings in %d checked units (%s)'),
    (De: 'Suchpfad-Doktor: keine Auffälligkeiten in %d geprüften Units (%s)';
     En: 'Search path doctor: no findings in %d checked units (%s)'),
    (De: 'Unsicher: Diese Ordner enthalten ein offenes Makro und wurden nicht gelesen, Funde dort fehlen: %s';
     En: 'Uncertain: these folders contain an open macro and were not read, finds there are missing: %s'),
    (De: 'Unit'; En: 'Unit'),
    (De: 'Gewinnt'; En: 'Wins'),
    (De: 'Außerdem'; En: 'Also'),
    (De: 'Hinweis'; En: 'Note'),
    (De: 'mehrfach gefunden'; En: 'found more than once'),
    (De: 'keine .pas im Pfad'; En: 'no .pas on the path'),
    (De: '.pas ist neuer'; En: '.pas is newer'),
    (De: 'keine .pas'; En: 'no .pas'),
    (De: '… %d weitere'; En: '… %d more'),
    (De: '%d KB'; En: '%d KB'));

  cOriginNames: array[TUnitHitOrigin] of string = ('projectFile', 'projectFolder', 'searchPath', 'dcuOutput', 'library');
  cIssueNames: array[TUnitSourceIssue] of string = ('multiple', 'compiledWithoutSource', 'compiledOlder');
  cIssueTexts: array[TUnitSourceIssue] of TUnitSourcesText = (TUnitSourcesText.IssueMultiple,
    TUnitSourcesText.IssueCompiledWithoutSource, TUnitSourcesText.IssueCompiledOlder);
  cStampFormat = 'yyyy"-"mm"-"dd" "hh":"nn';
  cKilobyte = 1024;

function Limited(ACount, ALimit: Integer): Integer;
begin
  Result := ALimit;
  if ALimit = 0 then
  begin
    Result := TUnitSourceReports.cDefaultLimit;
  end;
  if (Result < 0) or (Result > ACount) then
  begin
    Result := ACount;
  end;
end;

/// <summary>Eine Fassung in Worten: ".pas 2026-10-02 07:12 UTC, 118 KB".</summary>
function FactsText(const AExtension: string; const AFacts: TUnitFileFacts): string;
begin
  Result := AExtension;
  if AFacts.Known then
  begin
    Result := Result + ' ' + FormatDateTime(cStampFormat, AFacts.Stamp) + ' UTC, ' +
      cTexts[TUnitSourcesText.Kilobytes].Fmt([(AFacts.Size + cKilobyte - 1) div cKilobyte]);
  end;
end;

function HitText(const AHit: TUnitHit): string;
var
  mFiles: string;
begin
  mFiles := '';
  if AHit.Source.Exists then
  begin
    mFiles := FactsText('.pas', AHit.Source);
  end;
  if AHit.Compiled.Exists then
  begin
    if mFiles <> '' then
    begin
      mFiles := mFiles + '; ';
    end;
    mFiles := mFiles + FactsText('.dcu', AHit.Compiled);
  end;
  if (mFiles <> '') and not AHit.Source.Exists then
  begin
    mFiles := mFiles + '; ' + cTexts[TUnitSourcesText.NoSource].Text;
  end;
  Result := '`' + AHit.Folder + '` (' + mFiles + ')';
end;

function OthersText(const AHits: TUnitHits): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 1 to High(AHits) do
  begin
    if Result <> '' then
    begin
      Result := Result + '<br>';
    end;
    Result := Result + HitText(AHits[mIndex]);
  end;
end;

function Description(const AReport: TUnitSourceReport): string;
begin
  // Nach dem letzten Trenner beider Schreibweisen abschneiden: ExtractFileName trennt unter Windows nur an '\'
  // (#115).
  Result := Copy(AReport.ProjectFile, LastDelimiter('\/:', AReport.ProjectFile) + 1, MaxInt);

  if AReport.Config <> '' then
  begin
    Result := Result + ', ' + AReport.Config;
  end;
  if AReport.Platform <> '' then
  begin
    Result := Result + ', ' + AReport.Platform;
  end;
end;

function Heading(const AReport: TUnitSourceReport): string;
begin
  if AReport.IssueCount = 0 then
  begin
    Exit(cTexts[TUnitSourcesText.HeadingNone].Fmt([AReport.Examined, Description(AReport)]));
  end;
  Result := cTexts[TUnitSourcesText.Heading].Fmt([AReport.IssueCount, AReport.Examined, Description(AReport)]);
end;

function Table(const AEntries: TUnitSourceEntries; ALimit: Integer): string;
var
  mShown, mIndex: Integer;
  mEntry: TUnitSourceEntry;
begin
  Result := '';
  if Length(AEntries) = 0 then
  begin
    Exit;
  end;
  Result := Format('| %s | %s | %s | %s |', [cTexts[TUnitSourcesText.ColumnUnit].Text,
    cTexts[TUnitSourcesText.ColumnWins].Text, cTexts[TUnitSourcesText.ColumnAlso].Text,
    cTexts[TUnitSourcesText.ColumnNote].Text]) + sLineBreak + '|---|---|---|---|' + sLineBreak;
  mShown := Limited(Length(AEntries), ALimit);
  for mIndex := 0 to mShown - 1 do
  begin
    mEntry := AEntries[mIndex];
    Result := Result + Format('| `%s` | %s | %s | %s |', [mEntry.UnitName, HitText(mEntry.Hits[0]),
      OthersText(mEntry.Hits), TUnitSourceReports.IssueText(mEntry.Issues)]) + sLineBreak;
  end;
  if Length(AEntries) > mShown then
  begin
    Result := Result + sLineBreak + cTexts[TUnitSourcesText.More].Fmt([Length(AEntries) - mShown]) + sLineBreak;
  end;
end;

function OpenFoldersText(const AFolders: TArray<string>): string;
var
  mFolder: string;
begin
  Result := '';
  for mFolder in AFolders do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + '`' + mFolder + '`';
  end;
end;

class function TUnitSourceReports.OriginName(AOrigin: TUnitHitOrigin): string;
begin
  Result := cOriginNames[AOrigin];
end;

class function TUnitSourceReports.IssueName(AIssue: TUnitSourceIssue): string;
begin
  Result := cIssueNames[AIssue];
end;

class function TUnitSourceReports.IssueText(const AIssues: TUnitSourceIssues): string;
var
  mIssue: TUnitSourceIssue;
begin
  Result := '';
  for mIssue := Low(TUnitSourceIssue) to High(TUnitSourceIssue) do
  begin
    if mIssue in AIssues then
    begin
      if Result <> '' then
      begin
        Result := Result + ', ';
      end;
      Result := Result + cTexts[cIssueTexts[mIssue]].Text;
    end;
  end;
end;

class function TUnitSourceReports.Markdown(const AReport: TUnitSourceReport; ALimit: Integer): string;
begin
  Result := '# ' + Heading(AReport) + sLineBreak + sLineBreak;
  if AReport.IsUncertain then
  begin
    Result := Result + cTexts[TUnitSourcesText.Uncertain].Fmt([OpenFoldersText(AReport.OpenFolders)]) + sLineBreak +
      sLineBreak;
  end;
  Result := Result + Table(AReport.Entries, ALimit);
  Result := TrimRight(Result) + sLineBreak;
end;

/// <summary>Datei, Änderungszeit (UTC) und Größe; JSON null ohne die Fassung.</summary>
function FactsJson(const AFacts: TUnitFileFacts): TJSONValue;
var
  mObject: TJSONObject;
begin
  if not AFacts.Exists then
  begin
    Exit(TJSONNull.Create);
  end;
  mObject := TJSONObject.Create;
  mObject.AddPair('file', AFacts.FileName);
  if AFacts.Known then
  begin
    mObject.AddPair('stamp', TJsonBuild.IsoTime(AFacts.Stamp));
    mObject.AddPair('size', TJSONNumber.Create(AFacts.Size));
  end;
  Result := mObject;
end;

function HitJson(const AHit: TUnitHit): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('origin', TUnitSourceReports.OriginName(AHit.Origin));
  Result.AddPair('folder', AHit.Folder);
  Result.AddPair('unit', AHit.UnitName);
  Result.AddPair('source', FactsJson(AHit.Source));
  Result.AddPair('compiled', FactsJson(AHit.Compiled));
end;

function EntryJson(const AEntry: TUnitSourceEntry): TJSONObject;
var
  mIssues, mHits: TJSONArray;
  mIssue: TUnitSourceIssue;
  mHit: TUnitHit;
begin
  mIssues := TJSONArray.Create;
  for mIssue := Low(TUnitSourceIssue) to High(TUnitSourceIssue) do
  begin
    if mIssue in AEntry.Issues then
    begin
      mIssues.Add(TUnitSourceReports.IssueName(mIssue));
    end;
  end;
  mHits := TJSONArray.Create;
  for mHit in AEntry.Hits do
  begin
    mHits.AddElement(HitJson(mHit));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('unit', AEntry.UnitName);
  Result.AddPair('issues', mIssues);
  Result.AddPair('hits', mHits);
end;

class function TUnitSourceReports.JsonObject(const AReport: TUnitSourceReport): TJSONObject;
var
  mUnits: TJSONArray;
  mEntry: TUnitSourceEntry;
begin
  mUnits := TJSONArray.Create;
  for mEntry in AReport.Entries do
  begin
    mUnits.AddElement(EntryJson(mEntry));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('format', TJSONNumber.Create(cFormat));
  Result.AddPair('project', AReport.ProjectFile);
  Result.AddPair('config', AReport.Config);
  Result.AddPair('platform', AReport.Platform);
  Result.AddPair('examined', TJSONNumber.Create(AReport.Examined));
  Result.AddPair('issueCount', TJSONNumber.Create(AReport.IssueCount));
  Result.AddPair('uncertain', TJSONBool.Create(AReport.IsUncertain));
  Result.AddPair('openFolders', TJsonBuild.Strings(AReport.OpenFolders));
  Result.AddPair('units', mUnits);
end;

class function TUnitSourceReports.Json(const AReport: TUnitSourceReport): string;
begin
  Result := TJsonBuild.TextAndFree(JsonObject(AReport));
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Projects.UnitSources.Report', cTexts);

end.
