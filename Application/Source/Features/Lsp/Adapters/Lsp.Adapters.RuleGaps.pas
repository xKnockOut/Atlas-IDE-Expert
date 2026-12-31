/// <summary>Befehl atlas.server.ruleGaps (#3933): Regellücken nach einem Delphi-Bau vergleichen, speichern, nennen und
/// löschen, für den Dialog „Atlas-Regellücken“.</summary>
/// <remarks>
/// Befehl atlas.server.ruleGaps (#3933) über workspace/executeCommand: hält Compilermeldungen fest, zu denen Atlas
/// keinen passenden Befund hat. Argumente [{"action": …, …}]:
///   "collect": Meldungen eines Baus vergleichen und die Lücken speichern: "messages": [{"code", "message", "file",
///     "line", "column"}, …] (ab 1), "delphiVersion": "37.0" (optional). Der Lauf endet nach MaxMilliseconds, damit
///     der Server zwischendurch andere Anfragen beantwortet; die Antwort {"new", "skipped", "unchecked", "count",
///     "compared", "next", "files", "date"} sagt mit "next" &lt; "files", dass er mit "from": next und demselben "date"
///     weitergeht.
///     "skipped" zählt Meldungen außerhalb des Arbeitsordners (RTL), "unchecked" solche, deren Regeln in der Datei
///     nicht laufen (Atlas-Prüfung aus, Regel aus, Projekte oder Index laden noch): Sie sind nicht verglichen.
///     "compared" zählt die verglichenen Codes je Datei; fehlt es, ist nichts verglichen. Folgefehler und Meldungen,
///     die nie eine Lücke sind (F2063), stehen in keiner der Zahlen. Alle drei gelten für diesen Lauf.
///   "add": Meldungen ohne Vergleich festhalten, auch solche außerhalb des Arbeitsordners (Argumente wie bei
///     "collect", Antwort wie bei "list").
///   "list": {"count", "builds", "groups": [{"code", "count", "last", "delphi", "example", "draft", "caseDraft",
///     "sites": [{"file", "line", "message", "snippet", "delphi", "date"}, …]}, …]}; "draft" ist der Issue-Entwurf
///     (Markdown), "caseDraft" der für einen neutralisierten Minimalfall (ohne Meldung, Dateien und Quellzeilen),
///     "builds" die Zahl der Bauten hinter den Lücken.
///   "remove": die Lücken von "code", mit "file", "line" und "message" nur diese Stelle; Antwort wie bei "list".
///   "clear": alle löschen; Antwort wie bei "list".
/// Zahlen, die 0 sind, fehlen in den Antworten. Lässt sich der Speicher nicht lesen oder schreiben, ist die Antwort
/// {"error": Grund}, damit der Dialog ihn zeigt; "collect" scheitert dann als Befehl.
/// Der Speicher ist die Datei StoreFile (TRuleGapReport.Json, dasselbe Format wie --rule-gaps-store), Einträge bleiben
/// 90 Tage; Zugriffe laufen nacheinander (GStoreLock). Ist sie unlesbar, kommt sie beiseite (.defekt). Nichts wird
/// gesendet. Prüfung, Quelltexte, Dateizugriffe und Uhr kommen vom Host (Tests ohne Platte und Server).</remarks>
unit Lsp.Adapters.RuleGaps;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.RuleGaps,
  Atlas.Common.Compiler.RuleGapScan,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Baseline,
  Lsp.Internals.CompilerMessages;

type
  /// <summary>Was der Befehl vom Host braucht.</summary>
  TLspRuleGapServices = record
    /// <summary>Quelltext einer Datei des Arbeitsordners (Editor vor Platte); False außerhalb.</summary>
    ReadText: TDocumentReadText;
    /// <summary>Befunde einer Datei wie im Editor; False, wenn für sie keine Regeln laufen.</summary>
    Findings: TRuleGapFindingsFunc;
    Rules: TCompilerExplainRules;
    /// <summary>Fallen des Projekts zu einer Datei; nil = keine.</summary>
    TrapsFor: TLspTrapCatalogFunc;
    Files: TLspBaselineFiles;
    /// <summary>Datei des Speichers (Atlas-Datenordner).</summary>
    StoreFile: string;
    /// <summary>Jetzt in UTC.</summary>
    Now: TFunc<TDateTime>;
    /// <summary>Zeit eines Laufs von "collect"; 0 = unbegrenzt.</summary>
    MaxMilliseconds: Integer;
  end;

  TLspRuleGaps = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.ruleGaps';
  private
    FServices: TLspRuleGapServices;
    /// <summary>Gespeicherte Lücken; nur unter GStoreLock. Einen beschädigten Speicher legt es beiseite; geht das nicht
    /// oder lässt er sich nicht lesen (gesperrt), EInOutError, damit ihn nichts überschreibt.</summary>
    function Stored: TArray<TRuleGap>;
    /// <summary>Ersetzt den Speicher durch AGaps; nur unter GStoreLock.</summary>
    procedure Save(const AGaps: TArray<TRuleGap>);
    /// <summary>Abgleich zu "messages", "delphiVersion" und "date"; EJsonRpcError ohne Meldungen.</summary>
    function RequestOf(const AArguments: TJSONObject): TRuleGapScanRequest;
    /// <summary>„collect“: vergleichen und die Lücken dieses Abschnitts speichern.</summary>
    function Collect(const AArguments: TJSONObject): TJSONObject;
    /// <summary>„add“: Meldungen ohne Vergleich festhalten.</summary>
    function Add(const AArguments: TJSONObject): TJSONObject;
    /// <summary>„remove“: alle Stellen eines Codes oder eine davon löschen; EJsonRpcError ohne „code“.</summary>
    function Remove(const AArguments: TJSONObject): TJSONObject;
    /// <summary>„clear“: den Speicher leeren.</summary>
    function Clear: TJSONObject;
    /// <summary>„list“: die gespeicherten Lücken.</summary>
    function List: TJSONObject;
  public
    /// <summary>Meldet den Befehl nebenläufig an: Er blockiert Vervollständigung und Hover nicht.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Befehl über die Dienste AServices; der Record wird kopiert.</summary>
    constructor Create(const AServices: TLspRuleGapServices);
    /// <summary>Befehl atlas.server.ruleGaps; der Aufrufer übernimmt das Ergebnis. EJsonRpcError (InvalidParams) bei
    /// unbekannter Aktion oder fehlenden Argumenten.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.Classes,
  System.StrUtils,
  // Inline-Funktionen von TJSONArray und TJSONObject (H2443).
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.Locked,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Compiler.ExplainJson,
  Atlas.Common.Compiler.RuleGapReport;

{$SCOPEDENUMS ON}

type
  TRuleGapsText = (Arguments, StoreUnreadable, StoreNotRead);
  TRuleGapsAction = (Collect, Add, List, Remove, Clear);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TRuleGapsText] of TAtlasText = (
    (De: 'Argumente: [{"action": "collect" oder "add" (mit "messages"), "list", "remove" (mit "code") oder "clear"}]';
    En: 'Arguments: [{"action": "collect" or "add" (with "messages"), "list", "remove" (with "code") or "clear"}]'),
    (De: 'Der Speicher der Regellücken %s ist unlesbar und lässt sich nicht beiseitelegen';
    En: 'The store of the rule gaps %s is unreadable and cannot be set aside'),
    (De: 'Der Speicher der Regellücken %s lässt sich nicht lesen: %s';
    En: 'The store of the rule gaps %s cannot be read: %s'));
  cActionNames: array[TRuleGapsAction] of string = ('collect', 'add', 'list', 'remove', 'clear');

var
  /// <summary>Sperrt Lesen, Ändern und Schreiben des Speichers: Der Befehl läuft nebenläufig, und ein Abgleich in
  /// Abschnitten darf ein „remove“ dazwischen nicht überschreiben. Der Abgleich selbst läuft ohne Sperre.</summary>
  GStoreLock: TObject;

function WrongArguments: EJsonRpcError;
begin
  Result := EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TRuleGapsText.Arguments].Text);
end;

function ArgumentsOf(const AArguments: TJSONArray): TJSONObject;
begin
  if (AArguments = nil) or (AArguments.Count = 0) or not (AArguments.Items[0] is TJSONObject) then
  begin
    raise WrongArguments;
  end;
  Result := TJSONObject(AArguments.Items[0]);
end;

function ActionOf(const AArguments: TJSONObject): TRuleGapsAction;
var
  mIndex: Integer;
begin
  mIndex := IndexStr(TJsonRead.Text(AArguments, 'action'), cActionNames);
  if mIndex < 0 then
  begin
    raise WrongArguments;
  end;
  Result := TRuleGapsAction(mIndex);
end;

/// <summary>Meldungen aus "messages"; EJsonRpcError ohne.</summary>
function MessagesOf(const AArguments: TJSONObject): TArray<TCompilerExplainMessage>;
begin
  Result := nil;
  if TJsonRead.Items(AArguments, 'messages') <> nil then
  begin
    Result := TCompilerExplainJson.MessagesOf(AArguments);
  end;
  if Result = nil then
  begin
    raise WrongArguments;
  end;
end;

function SiteJson(const AGap: TRuleGap): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', AGap.FileName);
  TJsonBuild.AddNumber(Result, 'line', AGap.Line);
  Result.AddPair('message', AGap.Text);
  TJsonBuild.AddText(Result, 'snippet', AGap.Snippet);
  TJsonBuild.AddText(Result, 'delphi', AGap.DelphiVersion);
  Result.AddPair('date', TJsonBuild.IsoTime(AGap.Date));
end;

function GroupJson(const AGroup: TRuleGapGroup): TJSONObject;
var
  mSites: TJSONArray;
  mGap: TRuleGap;
begin
  Result := TJSONObject.Create;
  Result.AddPair('code', AGroup.Code);
  TJsonBuild.AddNumber(Result, 'count', AGroup.Count);
  Result.AddPair('last', TJsonBuild.IsoTime(AGroup.Last));
  TJsonBuild.AddText(Result, 'delphi', AGroup.DelphiVersion);
  Result.AddPair('example', AGroup.Example);
  Result.AddPair('draft', TRuleGapReport.IssueDraft(AGroup));
  Result.AddPair('caseDraft', TRuleGapReport.CaseDraft(AGroup));
  mSites := TJSONArray.Create;
  Result.AddPair('sites', mSites);
  for mGap in AGroup.Gaps do
  begin
    mSites.AddElement(SiteJson(mGap));
  end;
end;

/// <summary>Zahl der Bauten hinter AGaps: Alle Lücken eines Baus tragen seinen Zeitpunkt.</summary>
function BuildsOf(const AGaps: TArray<TRuleGap>): Integer;
var
  mDates: TDictionary<string, Boolean>;
  mGap: TRuleGap;
begin
  mDates := TDictionary<string, Boolean>.Create;
  try
    for mGap in AGaps do
    begin
      mDates.AddOrSetValue(TJsonBuild.IsoTime(mGap.Date), True);
    end;
    Result := mDates.Count;
  finally
    mDates.Free;
  end;
end;

/// <summary>Antwort von "list".</summary>
function ListJson(const AGaps: TArray<TRuleGap>): TJSONObject;
var
  mGroups: TJSONArray;
  mGroup: TRuleGapGroup;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddNumber(Result, 'count', Length(AGaps));
  TJsonBuild.AddNumber(Result, 'builds', BuildsOf(AGaps));
  mGroups := TJSONArray.Create;
  Result.AddPair('groups', mGroups);
  for mGroup in TRuleGaps.Groups(AGaps) do
  begin
    mGroups.AddElement(GroupJson(mGroup));
  end;
end;

{ TLspRuleGaps }

procedure TLspRuleGaps.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

constructor TLspRuleGaps.Create(const AServices: TLspRuleGapServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TLspRuleGaps.Stored: TArray<TRuleGap>;
var
  mText: string;
  mAside: string;
begin
  Result := nil;
  if not FServices.Files.Exists(FServices.StoreFile) then
  begin
    Exit;
  end;
  try
    if FServices.Files.Read(FServices.StoreFile, mText) and (TJsonRead.FormatOf(mText) = TRuleGapReport.cFormat) then
    begin
      Exit(TRuleGapReport.Parse(mText));
    end;
  except
    // Ein anderer Prozess hält die Datei: Der Inhalt ist in Ordnung, also nicht beiseitelegen.
    on E: EStreamError do
    begin
      Exception.RaiseOuterException(EInOutError.Create(cTexts[TRuleGapsText.StoreNotRead].Fmt([FServices.StoreFile,
        E.Message])));
    end;
  end;
  if not FServices.Files.SetAside(FServices.StoreFile, mAside) then
  begin
    raise EInOutError.Create(cTexts[TRuleGapsText.StoreUnreadable].Fmt([FServices.StoreFile]));
  end;
end;

procedure TLspRuleGaps.Save(const AGaps: TArray<TRuleGap>);
begin
  FServices.Files.Write(FServices.StoreFile, TRuleGapReport.Json(AGaps));
end;

function TLspRuleGaps.RequestOf(const AArguments: TJSONObject): TRuleGapScanRequest;
begin
  Result := Default(TRuleGapScanRequest);
  Result.Messages := MessagesOf(AArguments);
  Result.ReadText := FServices.ReadText;
  Result.Findings := FServices.Findings;
  Result.Rules := FServices.Rules;
  if Assigned(FServices.TrapsFor) then
  begin
    Result.ProjectTraps := FServices.TrapsFor(Result.Messages[0].FileName).Traps;
  end;
  Result.DelphiVersion := TJsonRead.Text(AArguments, 'delphiVersion');
  Result.Date := TJsonRead.IsoTime(AArguments, 'date', True);
  if Result.Date = 0 then
  begin
    Result.Date := FServices.Now();
  end;
end;

function TLspRuleGaps.Collect(const AArguments: TJSONObject): TJSONObject;
var
  mRequest: TRuleGapScanRequest;
  mScan: TRuleGapScanResult;
  mStored, mGaps: TArray<TRuleGap>;
begin
  mRequest := RequestOf(AArguments);
  mRequest.FirstFile := TJsonRead.IntOr(AArguments, 'from', 0);
  mRequest.MaxMilliseconds := FServices.MaxMilliseconds;
  mScan := TRuleGapScan.Run(mRequest);
  System.TMonitor.Enter(GStoreLock);
  try
    mStored := Stored;
    mGaps := TRuleGaps.Merge(mStored, mScan.Gaps, mScan.Compared, FServices.Now());
    // Ein Bau ohne Lücken schreibt nur, wenn alte Einträge ablaufen oder jetzt gedeckt sind.
    if (mScan.Gaps <> nil) or (Length(mGaps) <> Length(mStored)) then
    begin
      Save(mGaps);
    end;
  finally
    System.TMonitor.Exit(GStoreLock);
  end;
  Result := TJSONObject.Create;
  TJsonBuild.AddNumber(Result, 'new', Length(mScan.Gaps));
  TJsonBuild.AddNumber(Result, 'skipped', mScan.Skipped);
  TJsonBuild.AddNumber(Result, 'unchecked', mScan.Unchecked);
  TJsonBuild.AddNumber(Result, 'compared', Length(mScan.Compared));
  TJsonBuild.AddNumber(Result, 'count', Length(mGaps));
  TJsonBuild.AddNumber(Result, 'next', mScan.NextFile);
  TJsonBuild.AddNumber(Result, 'files', mScan.Files);
  Result.AddPair('date', TJsonBuild.IsoTime(mRequest.Date));
end;

function TLspRuleGaps.Add(const AArguments: TJSONObject): TJSONObject;
var
  mGaps, mNew: TArray<TRuleGap>;
begin
  mNew := TRuleGapScan.Unconditional(RequestOf(AArguments));
  System.TMonitor.Enter(GStoreLock);
  try
    mGaps := TRuleGaps.Without(Stored, mNew) + mNew;
    Save(mGaps);
  finally
    System.TMonitor.Exit(GStoreLock);
  end;
  Result := ListJson(mGaps);
end;

function TLspRuleGaps.Remove(const AArguments: TJSONObject): TJSONObject;
var
  mSite: TRuleGap;
  mGaps: TArray<TRuleGap>;
begin
  mSite := Default(TRuleGap);
  mSite.Code := TJsonRead.Text(AArguments, 'code');
  mSite.FileName := TJsonRead.Text(AArguments, 'file');
  mSite.Line := TJsonRead.IntOr(AArguments, 'line', 0);
  mSite.Text := TJsonRead.Text(AArguments, 'message');
  if mSite.Code = '' then
  begin
    raise WrongArguments;
  end;
  System.TMonitor.Enter(GStoreLock);
  try
    mGaps := TRuleGaps.Without(Stored, TArray<TRuleGap>.Create(mSite));
    Save(mGaps);
  finally
    System.TMonitor.Exit(GStoreLock);
  end;
  Result := ListJson(mGaps);
end;

function TLspRuleGaps.Clear: TJSONObject;
begin
  System.TMonitor.Enter(GStoreLock);
  try
    Save(nil);
  finally
    System.TMonitor.Exit(GStoreLock);
  end;
  Result := ListJson(nil);
end;

function TLspRuleGaps.List: TJSONObject;
var
  mGaps: TArray<TRuleGap>;
begin
  // Auch das Lesen: Einen unlesbaren Speicher legt es beiseite.
  System.TMonitor.Enter(GStoreLock);
  try
    mGaps := Stored;
  finally
    System.TMonitor.Exit(GStoreLock);
  end;
  Result := ListJson(mGaps);
end;

function TLspRuleGaps.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mArguments: TJSONObject;
  mAction: TRuleGapsAction;
  mError: TJSONObject;
begin
  mArguments := ArgumentsOf(AArguments);
  mAction := ActionOf(mArguments);
  try
    case mAction of
      TRuleGapsAction.Collect:
        Result := Collect(mArguments);
      TRuleGapsAction.Add:
        Result := Add(mArguments);
      TRuleGapsAction.Remove:
        Result := Remove(mArguments);
      TRuleGapsAction.Clear:
        Result := Clear;
    else
      Result := List;
    end;
  except
    // Den Text eines gescheiterten Befehls bekommt der Dialog nicht; nach einem Bau genügt, dass er gescheitert ist.
    on E: EInOutError do
    begin
      if mAction = TRuleGapsAction.Collect then
      begin
        raise;
      end;
      mError := TJSONObject.Create;
      mError.AddPair('error', E.Message);
      Result := mError;
    end;
  end;
end;

initialization
  GStoreLock := TAtlasSharedLock.New;
  TAtlasTextTables.Add('Lsp.Adapters.RuleGaps', cTexts);

finalization
  FreeAndNil(GStoreLock);

end.
