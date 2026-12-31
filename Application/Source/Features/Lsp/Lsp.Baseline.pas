/// <summary>Befehl atlas.updateBaseline (#97): prüft alle Dateien des Projekts mit den Regeln des Editors und schreibt
/// die Treffer in atlas-baseline.json.</summary>
/// <remarks>
/// Befehl atlas.updateBaseline (#97) über workspace/executeCommand: prüft alle
/// Dateien des Projekts mit denselben Regeln wie der Editor, schreibt
/// atlas-baseline.json in den Ordner des Arbeitsbereichs neu (immer unter dem
/// neuen Namen, gelesen wird auch delphi-lsp-baseline.json) und antwortet mit
/// den Zählern.
///
/// Argumente: [uri] – Projekt (.dproj, .dpr, .dpk), Ordner, null (einziger
/// Arbeitsbereich) oder eine Datei (steht für ihren Arbeitsbereich).
/// Antwort:
///   {"format": 1, "file": "&lt;voller Pfad&gt;", "previous": "none|valid|invalid",
///    "setAside": "&lt;voller Pfad&gt;.defekt" (nur nach "invalid"),
///    "total": 120, "files": 40, "skipped": 0, "added": 3, "removed": 5,
///    "unchanged": 117, "completed": 0,
///    "orphaned": {"count": 2, "entries": [{"path": "Alt/U.pas", "count": 2}]}}
/// "added", "removed" und "unchanged" zählen Treffer gegenüber der bisherigen
/// Baseline, "completed" die davon aus Einträgen ohne Routine (ältere Datei).
/// "orphaned" sind Einträge, deren Datei nicht geprüft wurde und nicht mehr
/// existiert (umbenannt, verschoben, gelöscht); sie fallen heraus und zählen
/// zu "removed". "skipped" sind Projektdateien, die nicht lesbar waren.
/// War die bisherige Baseline unbrauchbar ("previous": "invalid"), legt der
/// Befehl sie vor dem Schreiben als &lt;Name&gt;.defekt beiseite und nennt den
/// vollen Pfad in "setAside", statt sie still zu ersetzen.
///
/// UpdateRule (#2602, Befehl atlas.baselineRule des Probelaufs, Lsp.RulePreview) schreibt dieselbe Datei nur für eine
/// Regel neu: Deren Einträge werden durch die Treffer aus der Prüfung ersetzt, alle übrigen bleiben. Die Antwort hat
/// dieselben Felder, dazu "rule".
///
/// Ohne Projektdateien (Projekt noch nicht geladen) schreibt der Befehl nichts
/// und antwortet mit einem Fehler, damit keine leere Baseline entsteht.
/// Der Arbeitsbereich liest die neue Datei beim nächsten Prüfen selbst
/// (Zeitstempel); OnWritten stößt die Neuprüfung der offenen Dokumente an.
/// Dateizugriffe und Prüfung kommen von außen (Tests ohne Platte und Server).</remarks>
unit Lsp.Baseline;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Baseline,
  Lsp.Metrics;

type
  /// <summary>Eine geprüfte Datei: Pfad relativ zum Arbeitsbereich wie im Editor, Text und Regeltreffer ohne
  /// Baseline.</summary>
  TLspBaselineCheck = record
    RelativePath: string;
    Text: string;
    Findings: TArray<TRuleFinding>;
  end;

  /// <summary>Prüft AFileName wie der Editor; False, wenn die Datei nicht lesbar ist.</summary>
  TLspBaselineCheckFunc = reference to function(const AFileName: string; out ACheck: TLspBaselineCheck): Boolean;

  TLspBaselineExists = reference to function(const AFileName: string): Boolean;
  TLspBaselineRead = reference to function(const AFileName: string; out AText: string): Boolean;
  TLspBaselineWrite = reference to procedure(const AFileName, AText: string);
  /// <summary>Benennt AFileName in AFileName + '.defekt' um (eine ältere wird ersetzt); ATarget = neuer Name.
  /// False, wenn es nicht ging.</summary>
  TLspBaselineSetAside = reference to function(const AFileName: string; out ATarget: string): Boolean;

  /// <summary>Dateizugriffe des Befehls; volle Pfade.</summary>
  TLspBaselineFiles = record
    Exists: TLspBaselineExists;
    Read: TLspBaselineRead;
    /// <summary>Soll atomar ersetzen: Der Arbeitsbereich liest die Datei, sobald sich ihr Zeitstempel ändert.
    /// </summary>
    Write: TLspBaselineWrite;
    /// <summary>Unbrauchbare bisherige Baseline beiseitelegen. nil: Sie wird ersetzt.</summary>
    SetAside: TLspBaselineSetAside;
  end;

  TLspBaseline = class
  public const
    cCommand = 'atlas.updateBaseline';
    cFormat = 1;
  private
    FSourceFor: TLspMetricsSourceFunc;
    FCheck: TLspBaselineCheckFunc;
    FFiles: TLspBaselineFiles;
    FOnWritten: TProc<string>;
    /// <summary>Pfad von AName im Ordner ARoot (Pfadtrenner wird ergänzt).</summary>
    function FileIn(const ARoot, AName: string): string;
    /// <summary>Zustand der bisherigen Baseline in ARoot: 'none', 'valid' oder 'invalid'. AOld: gelesene Baseline
    /// oder nil; ASetAsideFile: wohin eine unbrauchbare kam, sonst ''.</summary>
    function ReadPrevious(const ARoot: string; out AOld: IRuleBaseline; out ASetAsideFile: string): string;
    /// <summary>Prüft AFiles mit ACheck; ASkipped zählt die nicht lesbaren.</summary>
    function CheckedSources(const AFiles: TArray<string>; const ACheck: TLspBaselineCheckFunc;
      out ASkipped: Integer): TArray<TBaselineSource>;
    /// <summary>Prüft ASource.Files mit ACheck und schreibt die Baseline neu: ganz (ARuleId = '') oder nur für die
    /// Regel ARuleId; liefert die Antwort als JSON-Text.</summary>
    function Rewrite(const ASource: TLspMetricsSource; const ARuleId: string;
      const ACheck: TLspBaselineCheckFunc): string;
    /// <summary>Antwort des Befehls: Kopf, optional "rule", Zähler.</summary>
    class function AnswerText(const AFileName, APrevious, ASetAside, ARuleId: string; ASkipped: Integer;
      const AOutcome: TBaselineUpdate): string; static;
  public
    /// <summary>Befehl mit ASourceFor (Projekt und Dateien zu einer URI), ACheck (Prüfung einer Datei) und AFiles
    /// (Dateien lesen und schreiben).</summary>
    constructor Create(const ASourceFor: TLspMetricsSourceFunc; const ACheck: TLspBaselineCheckFunc;
      const AFiles: TLspBaselineFiles);
    /// <summary>Führt den Befehl aus; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Prüft ASource.Files, schreibt die Baseline in ASource.Root und liefert die Antwort als JSON-Text.
    /// Löst EJsonRpcError aus, wenn es keine Dateien gibt.</summary>
    function Update(const ASource: TLspMetricsSource): string;
    /// <summary>Wie Update nur für ARuleId (#2602): ACheck liefert die Treffer dieser Regel (z. B. unter einem
    /// überlagerten Eintrag); ihre bisherigen Einträge werden ersetzt, alle übrigen bleiben. Löst EJsonRpcError aus,
    /// wenn es keine Dateien gibt.</summary>
    function UpdateRule(const ASource: TLspMetricsSource; const ARuleId: string;
      const ACheck: TLspBaselineCheckFunc): string;
    /// <summary>Nach dem Schreiben mit dem vollen Pfad der Datei.</summary>
    property OnWritten: TProc<string> read FOnWritten write FOnWritten;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TBaselineText = (NoProjectFilesBaselineNot, NoWorkspaceFoundForThe, AnswerOfTheBaselineIs);

const
  cTexts: array[TBaselineText] of TAtlasText = (
    (De: 'Keine Projektdateien: Baseline nicht geschrieben (Projekt noch nicht geladen?)';
     En: 'No project files: baseline not written (project not loaded yet?)'),
    (De: 'Kein Arbeitsbereich für die Baseline gefunden'; En: 'No workspace found for the baseline'),
    (De: 'Antwort der Baseline ist kein gültiges JSON'; En: 'Answer of the baseline is not valid JSON'));

{$SCOPEDENUMS OFF}

{ TLspBaseline }

constructor TLspBaseline.Create(const ASourceFor: TLspMetricsSourceFunc; const ACheck: TLspBaselineCheckFunc;
  const AFiles: TLspBaselineFiles);
begin
  inherited Create;
  FSourceFor := ASourceFor;
  FCheck := ACheck;
  FFiles := AFiles;
end;

function TLspBaseline.FileIn(const ARoot, AName: string): string;
begin
  Result := IncludeTrailingPathDelimiter(ARoot) + AName;
end;

function TLspBaseline.ReadPrevious(const ARoot: string; out AOld: IRuleBaseline; out ASetAsideFile: string): string;
var
  mFileName, mText: string;
begin
  AOld := nil;
  ASetAsideFile := '';
  Result := 'none';
  // Bisherige Baseline: neuer Name, sonst der frühere (#403); nur für die Zähler.
  mFileName := FileIn(ARoot, cBaselineFileName);
  if not FFiles.Exists(mFileName) and FFiles.Exists(FileIn(ARoot, cLegacyBaselineFileName)) then
  begin
    mFileName := FileIn(ARoot, cLegacyBaselineFileName);
  end;
  if not (FFiles.Exists(mFileName) and FFiles.Read(mFileName, mText)) then
  begin
    Exit;
  end;
  try
    AOld := TRuleBaseline.FromJson(mText);
    Result := 'valid';
  except
    // Unbrauchbar: Die Zähler gelten wie ohne Baseline.
    on ERuleBaseline do
      Result := 'invalid';
    on EJSONException do
      Result := 'invalid';
  end;
  // Nicht still ersetzen: Die alte Datei bleibt als .defekt zum Nachsehen, die Antwort nennt sie.
  if (Result = 'invalid') and Assigned(FFiles.SetAside) and not FFiles.SetAside(mFileName, ASetAsideFile) then
  begin
    ASetAsideFile := '';
  end;
end;

function TLspBaseline.CheckedSources(const AFiles: TArray<string>; const ACheck: TLspBaselineCheckFunc;
  out ASkipped: Integer): TArray<TBaselineSource>;
var
  mFileName: string;
  mCheck: TLspBaselineCheck;
  mSource: TBaselineSource;
begin
  Result := nil;
  ASkipped := 0;
  for mFileName in AFiles do
  begin
    if not ACheck(mFileName, mCheck) then
    begin
      Inc(ASkipped);
      Continue;
    end;
    mSource.Path := mCheck.RelativePath;
    mSource.Text := mCheck.Text;
    mSource.Findings := mCheck.Findings;
    Result := Result + [mSource];
  end;
end;

function TLspBaseline.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mFileName, mText: string;
  mSource: TLspMetricsSource;
begin
  mFileName := '';
  if (AArguments <> nil) and (AArguments.Count > 0) and (AArguments.Items[0] is TJSONString) then
  begin
    mFileName := TDocumentUris.ToPath(AArguments.Items[0].Value);
  end;
  // Auch für eine Quelltextdatei die Dateien ihres Arbeitsbereichs: Die Baseline gilt immer für alle.
  if not (Assigned(FSourceFor) and FSourceFor(mFileName, True, mSource)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TBaselineText.NoWorkspaceFoundForThe].Text);
  end;
  mText := Update(mSource);
  Result := TJSONObject.ParseJSONValue(mText);
  if Result = nil then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInternalError, cTexts[TBaselineText.AnswerOfTheBaselineIs].Text);
  end;
end;

function TLspBaseline.Update(const ASource: TLspMetricsSource): string;
begin
  Result := Rewrite(ASource, '', FCheck);
end;

function TLspBaseline.Rewrite(const ASource: TLspMetricsSource; const ARuleId: string;
  const ACheck: TLspBaselineCheckFunc): string;
var
  mFileName, mPrevious, mSetAsideFile, mRoot: string;
  mOld: IRuleBaseline;
  mSources: TArray<TBaselineSource>;
  mSkipped: Integer;
  mOutcome: TBaselineUpdate;
begin
  if Length(ASource.Files) = 0 then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TBaselineText.NoProjectFilesBaselineNot].Text);
  end;
  mRoot := ASource.Root;
  mPrevious := ReadPrevious(mRoot, mOld, mSetAsideFile);
  mSources := CheckedSources(ASource.Files, ACheck, mSkipped);
  if ARuleId = '' then
  begin
    mOutcome := TRuleBaseline.Update(mOld, mSources,
      function(const APath: string): Boolean
      begin
        Result := FFiles.Exists(FileIn(mRoot, StringReplace(APath, '/', PathDelim, [rfReplaceAll])));
      end);
  end
  else
  begin
    mOutcome := TRuleBaseline.ReplaceRule(mOld, ARuleId, mSources);
  end;
  mFileName := FileIn(mRoot, cBaselineFileName);
  FFiles.Write(mFileName, mOutcome.Json);
  if Assigned(FOnWritten) then
  begin
    FOnWritten(mFileName);
  end;
  Result := AnswerText(mFileName, mPrevious, mSetAsideFile, ARuleId, mSkipped, mOutcome);
end;

class function TLspBaseline.AnswerText(const AFileName, APrevious, ASetAside, ARuleId: string; ASkipped: Integer;
  const AOutcome: TBaselineUpdate): string;
begin
  // Die Zähler stehen in CountersJson als eigenes Objekt; hier mit Kopf zusammengesetzt.
  Result := '{"format": ' + IntToStr(cFormat) + ', "file": ' + TJsonText.Quote(AFileName) +
    ', "previous": ' + TJsonText.Quote(APrevious) + ', ';
  if ASetAside <> '' then
  begin
    Result := Result + '"setAside": ' + TJsonText.Quote(ASetAside) + ', ';
  end;
  if ARuleId <> '' then
  begin
    Result := Result + '"rule": ' + TJsonText.Quote(ARuleId) + ', ';
  end;
  Result := Result + '"skipped": ' + IntToStr(ASkipped) + ', ' + Copy(AOutcome.CountersJson, 2, MaxInt);
end;

function TLspBaseline.UpdateRule(const ASource: TLspMetricsSource; const ARuleId: string;
  const ACheck: TLspBaselineCheckFunc): string;
begin
  Result := Rewrite(ASource, ARuleId, ACheck);
end;

initialization
  TAtlasTextTables.Add('Lsp.Baseline', cTexts);

end.
