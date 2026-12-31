/// <summary>Suche im Verlauf (#2289) für die Suchleiste des Plugins: Commits, in denen ein Text dazukam oder
/// verschwand, und der Unterschied einer Datei in einem Commit.</summary>
/// <remarks>
/// Befehle der Suche im Verlauf (#2289), nebenläufig im Arbeitsthread; dieselbe Suche wie das MCP-Werkzeug
/// search_history (Atlas.Common.History.TextScan).
///
/// atlas.server.searchHistory
///   Argument: {"text": "ProcessMessages", "uri": "file:///…", "scope": "unit" (Vorgabe: die Datei uri) | "project"
///     (das ganze Repository, in dem uri liegt), "mode": "text" (Vorgabe) | "word" | "regex", "ignoreCase": false,
///     "firstParent": false, "limit": 1–200, "start": Commit, "skip": geprüfte Commits, "part": Commits im
///     ersten Stück, "timeLimitMs": Zeitscheibe}. Eine lange Suche läuft in Zeitscheiben: Der Aufrufer setzt mit
///     "start", "checked" und "part" der Antwort fort, seine Liste wächst dabei, und ein Abbruch ist einfach keine
///     weitere Scheibe. Alle Aufrufe von git einer Scheibe enden nach vier Fünfteln von requestTimeoutMs, damit die
///     Antwort noch ankommt; kam sie dabei nicht voran, nennt "part" ein kleineres Stück.
///   Antwort: {"vcs": true, "root": Wurzel der Arbeitskopie} mit den Feldern aus TTextHistoryReport.JsonObject; ohne
///     Git {"vcs": false, "message": Grund}.
/// atlas.server.historyChange
///   Argument: {"revision": Commit, "path": Datei relativ zur Wurzel, "uri", "text", "mode", "ignoreCase": wie oben}.
///   Antwort: {"vcs": true, "found": Datei gelesen, "path", "oldPath": Name davor nach einer Umbenennung, "lines":
///     vereinigter Diff der Datei, "line": Index der ersten geänderten Zeile mit dem Suchtext darin, ohne ihn der
///     ersten geänderten Zeile}.</remarks>
unit Lsp.Adapters.HistorySearch;

interface

uses
  System.JSON,
  Atlas.Common.History.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Search;

type
  /// <summary>Argument von atlas.server.searchHistory.</summary>
  TLspHistoryRequest = record
    /// <summary>Anfrage ohne Pfad (Path füllt die Suche nach der Wurzel der Arbeitskopie).</summary>
    Query: TTextHistoryQuery;
    /// <summary>Datei oder Ordner, der die Arbeitskopie bestimmt.</summary>
    FileName: string;
    /// <summary>Ganzes Repository statt der Datei.</summary>
    Everywhere: Boolean;
    /// <summary>Aus dem ersten Argument; der Suchtext ist nicht geprüft.</summary>
    class function From(const AArguments: TJSONArray): TLspHistoryRequest; static;
  end;

  TLspHistorySearch = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.searchHistory';
    cChangeCommand = 'atlas.server.historyChange';
  private
    FSource: TLspHistorySource;
    FRequestTimeout: TLspHistoryTimeout;
  public
    /// <summary>Suche mit der Versionsverwaltung aus ASource; ARequestTimeout gibt das Zeitlimit, nach dem der
    /// Server eine Anfrage abbricht.</summary>
    constructor Create(const ASource: TLspHistorySource; const ARequestTimeout: TLspHistoryTimeout);
    /// <summary>Meldet beide Befehle nebenläufig an: git läuft im Arbeitsthread, der Editor wartet nicht.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>atlas.server.searchHistory; das Ergebnis gehört dem Aufrufer.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
    /// <summary>atlas.server.historyChange; das Ergebnis gehört dem Aufrufer.</summary>
    function Change(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Documents.Uris,
  Atlas.Common.History.TextReport,
  Atlas.Common.History.TextScan,
  Atlas.Common.History.TextSearch,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Diff,
  Atlas.Text.Json,
  Atlas.Text.Lines;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  THistorySearchText = (TextMissing, NeedsGit, Outside);
{$SCOPEDENUMS OFF}

const
  /// <summary>Unveränderte Zeilen um jede Änderung im Diff.</summary>
  cContextLines = 3;
  cTexts: array[THistorySearchText] of TAtlasText = (
    (De: '"text" fehlt oder ist kein Text einer Zeile'; En: '"text" is missing or not the text of a single line'),
    (De: 'Die Suche im Verlauf braucht Git, hier liegt eine SVN-Arbeitskopie.';
     En: 'The search in the history needs Git, this is an SVN working copy.'),
    (De: '%s liegt nicht in der Arbeitskopie %s'; En: '%s is not in the working copy %s'));

/// <summary>Erstes Argument als Objekt; nil ohne.</summary>
function FirstObject(const AArguments: TJSONArray): TJSONObject;
begin
  Result := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    Result := TJsonRead.AsObject(AArguments.Items[0]);
  end;
end;

/// <summary>Suchart aus "mode"; unbekannt oder ohne Angabe = Text.</summary>
function ModeOf(const AText: string): TTextHistoryMode;
var
  mMode: TTextHistoryMode;
begin
  Result := TTextHistoryMode.Text;
  for mMode := Low(TTextHistoryMode) to High(TTextHistoryMode) do
  begin
    if SameText(AText, TTextHistoryReport.ModeKey(mMode)) then
    begin
      Result := mMode;
    end;
  end;
end;

/// <summary>Antwort ohne Git mit dem Grund AMessage.</summary>
function NoVcs(const AMessage: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('vcs', TJSONBool.Create(False));
  TJsonBuild.AddText(Result, 'message', AMessage);
end;

/// <summary>Git-Arbeitskopie zu AFileName aus ASource; False mit AError bei SVN und ohne
/// Versionsverwaltung.</summary>
function GitOf(const ASource: TLspHistorySource; const AFileName: string; out AVcs: ISymbolHistoryVcs;
  out AError: string): Boolean;
begin
  Result := ASource(AFileName, AVcs, AError);
  if Result and (AVcs.Kind <> THotspotVcsKind.Git) then
  begin
    AError := cTexts[THistorySearchText.NeedsGit].Text;
    Result := False;
  end;
end;

{ TLspHistoryRequest }

class function TLspHistoryRequest.From(const AArguments: TJSONArray): TLspHistoryRequest;
var
  mObject: TJSONObject;
begin
  Result := Default(TLspHistoryRequest);
  mObject := FirstObject(AArguments);
  Result.Query.Text := TJsonRead.Text(mObject, 'text');
  Result.Query.Mode := ModeOf(TJsonRead.Text(mObject, 'mode'));
  Result.Query.IgnoreCase := TJsonRead.Flag(mObject, 'ignoreCase');
  Result.Query.FirstParent := TJsonRead.Flag(mObject, 'firstParent');
  Result.Query.Limit := EnsureRange(TJsonRead.IntOr(mObject, 'limit', TTextHistory.cDefaultLimit), 1,
    TTextHistory.cMaxLimit);
  Result.Query.Start := TJsonRead.Text(mObject, 'start');
  Result.Query.Skip := Max(TJsonRead.Int(mObject, 'skip'), 0);
  Result.Query.PartSize := EnsureRange(TJsonRead.Int(mObject, 'part'), 0, TTextHistoryScan.cMaxPart);
  Result.Query.TimeLimitMs := Max(TJsonRead.Int(mObject, 'timeLimitMs'), 0);
  Result.FileName := TDocumentUris.PathOrSelf(TJsonRead.Text(mObject, 'uri'));
  Result.Everywhere := SameText(TJsonRead.Text(mObject, 'scope'), 'project');
end;

{ TLspHistorySearch }

constructor TLspHistorySearch.Create(const ASource: TLspHistorySource; const ARequestTimeout: TLspHistoryTimeout);
begin
  inherited Create;
  FSource := ASource;
  FRequestTimeout := ARequestTimeout;
end;

procedure TLspHistorySearch.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
  ARegistrar.RegisterConcurrent(cChangeCommand, Change);
end;

function TLspHistorySearch.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mRequest: TLspHistoryRequest;
  mVcs: ISymbolHistoryVcs;
  mTexts: ITextHistoryVcs;
  mResult: TTextHistoryResult;
  mAnswer: TJSONObject;
  mError: string;
  mFound: Boolean;
begin
  mRequest := TLspHistoryRequest.From(AArguments);
  if not TTextHistory.Valid(mRequest.Query) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[THistorySearchText.TextMissing].Text);
  end;
  if not GitOf(FSource, mRequest.FileName, mVcs, mError) then
  begin
    Exit(NoVcs(mError));
  end;
  if not mRequest.Everywhere and
    not TTextHistory.RepositoryPath(mVcs.Root, mVcs.Root, mRequest.FileName, mRequest.Query.Path) then
  begin
    Exit(NoVcs(cTexts[THistorySearchText.Outside].Fmt([mRequest.FileName, mVcs.Root])));
  end;
  mRequest.Query.Cancelled := TJsonRpcCurrentRequest.Cancelled();
  // Vier Fünftel des Zeitlimits der Anfrage: Danach bräche der Watchdog sie ohne Ergebnis ab.
  mRequest.Query.RequestLimitMs := Integer(FRequestTimeout() div 5 * 4);
  mResult := Default(TTextHistoryResult);
  mFound := Supports(mVcs, ITextHistoryVcs, mTexts) and mTexts.TextLog(mRequest.Query, mResult);
  mAnswer := TTextHistoryReport.JsonObject(mRequest.Query, mResult, not mFound);
  mAnswer.AddPair('vcs', TJSONBool.Create(True));
  TJsonBuild.AddText(mAnswer, 'root', mVcs.Root);
  Result := mAnswer;
end;

/// <summary>Name der Datei APath vor dem Commit ARevision nach einer Umbenennung; '' ohne.</summary>
function OldPathOf(const AVcs: ISymbolHistoryVcs; const ARevision, APath: string): string;
var
  mFiles: TArray<THotspotFileChange>;
  mFile: THotspotFileChange;
begin
  Result := '';
  if not AVcs.CommitFiles(ARevision, mFiles) then
  begin
    Exit;
  end;
  for mFile in mFiles do
  begin
    if mFile.Path = APath then
    begin
      Exit(mFile.OldPath);
    end;
  end;
end;

/// <summary>Index der ersten geänderten Zeile des Diffs ALines, die den Text von AQuery enthält; ohne eine solche der
/// ersten geänderten Zeile, 0 ohne Änderung.</summary>
function LineOf(const ALines: TArray<string>; const AQuery: TTextHistoryQuery): Integer;
const
  /// <summary>Davor stehen die Dateinamen ("--- alt", "+++ neu").</summary>
  cFirstLine = 2;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := cFirstLine to High(ALines) do
  begin
    if (ALines[mIndex] = '') or not CharInSet(ALines[mIndex][1], ['+', '-']) then
    begin
      Continue;
    end;
    if Result = 0 then
    begin
      Result := mIndex;
    end;
    if (AQuery.Text <> '') and (TTextHistory.Count(ALines[mIndex].Substring(1), AQuery) > 0) then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Liest APath vor und nach dem Commit ARevision, nach einer Umbenennung davor unter dem alten Namen
/// AOldPath. False, wenn es die Datei in keinem der beiden Stände gibt.</summary>
function ReadChange(const AVcs: ISymbolHistoryVcs; const ARevision, APath: string; out AOldPath, ABefore,
  AAfter: string): Boolean;
var
  mHasFile, mHadFile: Boolean;
begin
  AOldPath := '';
  mHasFile := AVcs.TextAt(APath, ARevision, False, AAfter) = THotspotTextState.Found;
  mHadFile := AVcs.TextAt(APath, ARevision, True, ABefore) = THotspotTextState.Found;
  if mHasFile and not mHadFile then
  begin
    AOldPath := OldPathOf(AVcs, ARevision, APath);
    if AOldPath <> '' then
    begin
      AVcs.TextAt(AOldPath, ARevision, True, ABefore);
    end;
  end;
  Result := mHasFile or mHadFile;
end;

function TLspHistorySearch.Change(const AArguments: TJSONArray): TJSONValue;
var
  mRequest: TLspHistoryRequest;
  mObject, mAnswer: TJSONObject;
  mVcs: ISymbolHistoryVcs;
  mPath, mOldPath, mBefore, mAfter, mError: string;
  mLines: TArray<string>;
  mFound: Boolean;
begin
  mRequest := TLspHistoryRequest.From(AArguments);
  if not GitOf(FSource, mRequest.FileName, mVcs, mError) then
  begin
    Exit(NoVcs(mError));
  end;
  mObject := FirstObject(AArguments);
  mPath := TJsonRead.Text(mObject, 'path');
  mFound := ReadChange(mVcs, TJsonRead.Text(mObject, 'revision'), mPath, mOldPath, mBefore, mAfter);
  mLines := TTextDiff.Unified(IfThen(mOldPath = '', mPath, mOldPath), mPath, TTextLines.SplitLines(mBefore),
    TTextLines.SplitLines(mAfter), cContextLines);
  mAnswer := TJSONObject.Create;
  mAnswer.AddPair('vcs', TJSONBool.Create(True));
  mAnswer.AddPair('found', TJSONBool.Create(mFound));
  TJsonBuild.AddText(mAnswer, 'path', mPath);
  TJsonBuild.AddText(mAnswer, 'oldPath', mOldPath);
  mAnswer.AddPair('lines', TJsonBuild.Strings(mLines));
  TJsonBuild.AddNumber(mAnswer, 'line', LineOf(mLines, mRequest.Query));
  Result := mAnswer;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.HistorySearch', cTexts);

end.
