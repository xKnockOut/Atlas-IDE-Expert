/// <summary>Prüfung der nicht eingecheckten Änderungen für das IDE-Plugin (atlas.server.checkChanges, #2585, „Atlas:
/// Änderungen prüfen“ im Commit-Dialog).</summary>
/// <remarks>
/// Befehl atlas.server.checkChanges über workspace/executeCommand:
///   Argumente [{"folder": Ordner oder Datei in der Arbeitskopie (Pfad oder URI), "changedLines": nur Befunde in
///   geänderten Zeilen (Vorgabe false), "from": "next" aus der letzten Antwort (Vorgabe 0 = neuer Lauf), "budgetMs":
///   Zeitgrenze der Scheibe (Vorgabe 2500, höchstens 5000), "run": Kennung des Laufs aus der ersten Antwort (mit
///   "from" 0: diesen Lauf ersetzen), "texts": [{"file": Pfad oder URI, "text": Text im Editor}] nur mit "from" 0,
///   "release": nur den Lauf "run" freigeben, ohne zu prüfen (abgebrochen; die Antwort ist leer und "done")}].
///   Ein Lauf ermittelt zuerst die geänderten Dateien (git gegen HEAD samt Index und neuen Dateien, svn gegen BASE) und
///   prüft dann eine nach der anderen; jeder Aufruf führt ihn fort, bis die Zeitgrenze erreicht ist. Befunde wie bei
///   --check &lt;Wurzel&gt; --diff HEAD --include-uncommitted [--changed-lines], ohne die der Baseline; Ablauf und
///   Abweichungen beschreibt Core.ChangesCheck.Run.
///   Antwort {"run", "vcs": "git" oder "svn", "root": Wurzel der Arbeitskopie, "total": Dateien des Laufs (0, solange
///   er sie noch ermittelt), "from", "next": "from" des nächsten Aufrufs, "done": true nach der letzten Datei (der Lauf
///   ist dann freigegeben), "widened": geänderte Projekt- und Konfigurationsdateien relativ zu "root", wegen derer
///   --check alle Dateien prüfen würde,
///   "files": [{"file": voller Pfad, "kind": "modified", "added", "renamed" oder "deleted", "checked": geprüft?,
///   "findings": [{"rule", "severity": "error", "warning", "info" oder "hint", "line", "character", "endLine",
///   "endCharacter" (Zeilen und Zeichen ab 0), "message"}]}] mit den Dateien dieser Scheibe}.
///   Fehler als Antwort {"error", "message"}: "noWorkingCopy", "toolMissing" (git bzw. svn fehlt), "indexLoading"
///   (später noch einmal, der Lauf bleibt), "expired" (von vorn beginnen), "failed" (alles andere).
///
/// Die Prüfung liefert der Host über TChangesCheckFunc; die Unit liest und schreibt nur JSON.</remarks>
unit Lsp.Adapters.ChangesCheck;

interface

uses
  System.JSON,
  Atlas.Common.Checks.Contract.Changes,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TLspChangesCheck = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.checkChanges';
    /// <summary>Zeitgrenze einer Scheibe, wenn die Argumente keine nennen.</summary>
    cDefaultBudgetMs = 2500;
    /// <summary>Höchste Zeitgrenze: weit unter dem Zeitlimit des Servers (requestTimeoutMs, Vorgabe 10 s).</summary>
    cMaxBudgetMs = 5000;
  private
    FCheck: TChangesCheckFunc;
    /// <summary>Anfrage aus dem Argumentobjekt; EJsonRpcError (InvalidParams) ohne Objekt oder Ordner.</summary>
    function RequestOf(const AArguments: TJSONArray): TChangesCheckRequest;
  public
    /// <summary>ACheck prüft eine Scheibe.</summary>
    constructor Create(const ACheck: TChangesCheckFunc);
    /// <summary>Meldet den Befehl an; er läuft in der Reihenfolge der Nachrichten.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Führt den Befehl aus; der Aufrufer übernimmt das Ergebnis. ACancellation darf nil sein.</summary>
    function Execute(const AArguments: TJSONArray; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  end;

implementation

uses
  System.Math,
  System.Generics.Collections,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Severity.Names,
  Atlas.Text.Json;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspChangesCheckText = (Arguments);

const
  cTexts: array[TLspChangesCheckText] of TAtlasText = (
    (De: 'Argumente: [{"folder": "...", "changedLines": false, "from": 0, "budgetMs": 2500, "run": "", "texts": []}]';
     En: 'Arguments: [{"folder": "...", "changedLines": false, "from": 0, "budgetMs": 2500, "run": "", "texts": []}]'));

{$SCOPEDENUMS OFF}

  /// <summary>Namen in der Antwort; None kommt nicht vor.</summary>
  cErrorNames: array[TChangesCheckError] of string = ('', 'noWorkingCopy', 'toolMissing', 'indexLoading', 'failed',
    'expired');
  cVcsNames: array[THotspotVcsKind] of string = ('', 'git', 'svn');
  cKindNames: array[THotspotChangeKind] of string = ('modified', 'added', 'deleted', 'renamed');

function FindingJson(const AFinding: TRuleFinding): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('rule', AFinding.RuleId);
  Result.AddPair('severity', SeverityName(AFinding.Severity));
  Result.AddPair('line', TJSONNumber.Create(AFinding.Range.StartPos.Line));
  Result.AddPair('character', TJSONNumber.Create(AFinding.Range.StartPos.Character));
  Result.AddPair('endLine', TJSONNumber.Create(AFinding.Range.EndPos.Line));
  Result.AddPair('endCharacter', TJSONNumber.Create(AFinding.Range.EndPos.Character));
  Result.AddPair('message', AFinding.Message);
end;

function FileJson(const AFile: TChangesCheckFile): TJSONObject;
var
  mFindings: TJSONArray;
  mFinding: TRuleFinding;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', AFile.FileName);
  Result.AddPair('kind', cKindNames[AFile.Kind]);
  Result.AddPair('checked', TJSONBool.Create(AFile.Checked));
  mFindings := TJSONArray.Create;
  Result.AddPair('findings', mFindings);
  for mFinding in AFile.Findings do
  begin
    mFindings.AddElement(FindingJson(mFinding));
  end;
end;

/// <summary>Antwort einer geprüften Scheibe.</summary>
function AnswerJson(const AAnswer: TChangesCheckAnswer): TJSONObject;
var
  mFiles: TJSONArray;
  mFile: TChangesCheckFile;
begin
  Result := TJSONObject.Create;
  Result.AddPair('run', AAnswer.Run);
  Result.AddPair('vcs', cVcsNames[AAnswer.Vcs]);
  Result.AddPair('root', AAnswer.Root);
  Result.AddPair('total', TJSONNumber.Create(AAnswer.Total));
  Result.AddPair('from', TJSONNumber.Create(AAnswer.From));
  Result.AddPair('next', TJSONNumber.Create(AAnswer.Next));
  Result.AddPair('done', TJSONBool.Create(AAnswer.Done));
  Result.AddPair('widened', TJsonBuild.Strings(AAnswer.Widened));
  mFiles := TJSONArray.Create;
  Result.AddPair('files', mFiles);
  for mFile in AAnswer.Files do
  begin
    mFiles.AddElement(FileJson(mFile));
  end;
end;

/// <summary>Texte des Editors aus "texts"; Einträge ohne Datei zählen nicht.</summary>
function TextsOf(AArguments: TJSONObject): TArray<TChangesCheckText>;
var
  mItem: TJSONObject;
  mText: TChangesCheckText;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(AArguments, 'texts') do
  begin
    mText.FileName := TDocumentUris.PathOrSelf(TJsonRead.TrimmedText(mItem, 'file'));
    mText.Text := TJsonRead.Text(mItem, 'text');
    if mText.FileName <> '' then
    begin
      Result := Result + [mText];
    end;
  end;
end;

{ TLspChangesCheck }

procedure TLspChangesCheck.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterCancellable(cCommand, Execute);
end;

constructor TLspChangesCheck.Create(const ACheck: TChangesCheckFunc);
begin
  inherited Create;
  FCheck := ACheck;
end;

function TLspChangesCheck.RequestOf(const AArguments: TJSONArray): TChangesCheckRequest;
var
  mArguments: TJSONObject;
begin
  Result := Default(TChangesCheckRequest);
  mArguments := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mArguments := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  Result.Folder := TDocumentUris.PathOrSelf(TJsonRead.TrimmedText(mArguments, 'folder'));
  if Result.Folder = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspChangesCheckText.Arguments].Text);
  end;
  Result.ChangedLines := TJsonRead.Flag(mArguments, 'changedLines');
  Result.From := Max(0, TJsonRead.IntOr(mArguments, 'from', 0));
  Result.BudgetMs := Max(0, Min(TJsonRead.IntOr(mArguments, 'budgetMs', cDefaultBudgetMs), cMaxBudgetMs));
  Result.Run := TJsonRead.TrimmedText(mArguments, 'run');
  Result.Release := TJsonRead.Flag(mArguments, 'release');
  if (Result.From = 0) and not Result.Release then
  begin
    Result.Texts := TextsOf(mArguments);
  end;
end;

function TLspChangesCheck.Execute(const AArguments: TJSONArray;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mAnswer: TChangesCheckAnswer;
  mFailure: TJSONObject;
begin
  mAnswer := FCheck(RequestOf(AArguments), ACancellation);
  if mAnswer.Error = TChangesCheckError.None then
  begin
    Exit(AnswerJson(mAnswer));
  end;
  mFailure := TJSONObject.Create;
  mFailure.AddPair('error', cErrorNames[mAnswer.Error]);
  mFailure.AddPair('message', mAnswer.Message);
  Result := mFailure;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.ChangesCheck', cTexts);

end.
