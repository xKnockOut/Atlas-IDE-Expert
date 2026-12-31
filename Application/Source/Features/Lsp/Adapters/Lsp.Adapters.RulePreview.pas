/// <summary>Probelauf einer Regel für das IDE-Plugin (atlas.server.rulePreview, #2602, „Folgen prüfen“) und Baseline
/// nur für diese Regel.</summary>
/// <remarks>
/// Probelauf einer Regel für das IDE-Plugin (#2602, Regel-Editor „Folgen prüfen“) und Baseline nur für diese Regel.
///
/// Befehl atlas.server.rulePreview über workspace/executeCommand:
///   Argumente [{"rule": "metric-method-length", "file": Projekt, Ordner oder Datei (Pfad oder URI),
///   "entry": Eintrag der Regel wie unter "rules" der Konfiguration (Schweregrad als Text oder Objekt mit Optionen;
///   fehlt oder null: Eintrag entfernt, die Regel gilt wie ohne Eintrag), "from": Nummer der ersten Datei (Vorgabe
///   0), "budgetMs": Zeitgrenze der Scheibe (Vorgabe 2500, höchstens 5000)}].
///   Prüft die Dateien des Arbeitsbereichs ab "from" nur mit dieser Regel, einmal unter den bisherigen Einstellungen
///   und einmal unter denen mit dem Eintrag (die Einstellungen des Servers bleiben unberührt), und hört nach der
///   Datei auf, bei der die Zeitgrenze erreicht ist: mindestens eine Datei je Scheibe, damit jede Anfrage
///   vorankommt. So bleibt jede Anfrage unter dem Zeitlimit des Servers, und das Plugin kann zwischen den Scheiben
///   abbrechen; die Scheiben rechnet es zusammen (Summen, die ersten drei Stellen).
///   Antwort {"rule", "total": Dateien des Arbeitsbereichs, "from", "next": Nummer der nächsten Datei, "done":
///   true, wenn alle geprüft sind, "checked": geprüfte Dateien dieser Scheibe, "skipped": nicht lesbare oder ohne
///   Umfeld, "before": {"findings", "files"}, "after": {"findings", "files"}, "fixable": sicher korrigierbar (wie
///   die Sammelkorrektur), "inTests": in Testunits (testUnits.pattern), "inBaseline": in der Baseline (die Prüfung
///   meldet sie nicht), "samples": [{"file", "line", "character", "endLine", "endCharacter", "message"}] höchstens
///   drei, Zeilen ab 0}.
///
/// Befehl atlas.baselineRule: Argumente wie oben ohne from und budgetMs. Schreibt atlas-baseline.json nur für diese
/// Regel neu (TLspBaseline.UpdateRule): Deren Einträge werden durch die Treffer unter dem Eintrag ersetzt, alle
/// übrigen bleiben. Antwort wie atlas.updateBaseline, dazu "rule". Das Plugin ruft ihn für „Einschalten und Baseline
/// anlegen“, nachdem es die Regel in die Konfiguration geschrieben hat; der Eintrag kommt noch einmal mit, damit der
/// Befehl nicht auf das Neuladen der Einstellungen warten muss.
/// Die Prüfregeln liefern den Probelauf über ILspRulePreview (der Host verbindet sie); Tests ohne Platte und Server.
/// </remarks>
unit Lsp.Adapters.RulePreview;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract,
  Lsp.Contract.Metrics,
  Lsp.Contract.Baseline;

type
  TLspRulePreview = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.rulePreview';
    cBaselineCommand = 'atlas.baselineRule';
    /// <summary>Zeitgrenze einer Scheibe, wenn die Argumente keine nennen.</summary>
    cDefaultBudgetMs = 2500;
    /// <summary>Höchste Zeitgrenze: weit unter dem Zeitlimit des Servers (requestTimeoutMs, Vorgabe 10 s).</summary>
    cMaxBudgetMs = 5000;
    /// <summary>Stellen in der Antwort.</summary>
    cMaxSamples = 3;
  private type
    /// <summary>Gelesene Argumente beider Befehle.</summary>
    TRequest = record
      Rule: string;
      File_: string;
      Entry: string;
      From: Integer;
      BudgetMs: Integer;
    end;
  private
    FSourceFor: TLspMetricsSourceFunc;
    FPreview: ILspRulePreview;
    FBaseline: ILspBaseline;
    /// <summary>Anfrage aus dem Argumentobjekt (rule, file, Regeleintrag); EJsonRpcError (InvalidParams) ohne Objekt
    /// oder Regel.</summary>
    function RequestOf(const AArguments: TJSONArray): TRequest;
    /// <summary>Projekt zur Datei der Anfrage; EJsonRpcError (InvalidParams), wenn kein Arbeitsbereich passt.</summary>
    function SourceOf(const ARequest: TRequest): TLspMetricsSource;
    /// <summary>Prüffunktion je Datei, die nur die Regel der Anfrage mit ihrem Eintrag rechnet; Fehler der Regel lösen
    /// EJsonRpcError aus.</summary>
    function CheckFor(const ARequest: TRequest): TLspBaselineCheckFunc;
  public
    /// <summary>ASourceFor liefert die Dateien des Arbeitsbereichs, APreview den Probelauf (nil = nicht
    /// verfügbar), ABaseline schreibt die Baseline für atlas.baselineRule.</summary>
    constructor Create(const ASourceFor: TLspMetricsSourceFunc; const APreview: ILspRulePreview;
      const ABaseline: ILspBaseline);
    /// <summary>Meldet den Probelauf mit Abbruchsignal und das Schreiben der Baseline an; beide laufen in der
    /// Reihenfolge der
    /// Nachrichten.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Befehl atlas.server.rulePreview; der Aufrufer übernimmt das Ergebnis. ACancellation darf nil sein.
    /// </summary>
    function Execute(const AArguments: TJSONArray; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Befehl atlas.baselineRule; der Aufrufer übernimmt das Ergebnis.</summary>
    function ExecuteBaseline(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.Math,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TRulePreviewText = (Arguments, NoWorkspace, NotAvailable, AnswerNotJson);

const
  cTexts: array[TRulePreviewText] of TAtlasText = (
    (De: 'Argumente: [{"rule": "...", "file": "...", "entry": ..., "from": 0, "budgetMs": 2500}]';
     En: 'Arguments: [{"rule": "...", "file": "...", "entry": ..., "from": 0, "budgetMs": 2500}]'),
    (De: 'Kein Arbeitsbereich für den Probelauf gefunden'; En: 'No workspace found for the trial run'),
    (De: 'Probelauf nicht verfügbar'; En: 'Trial run not available'),
    (De: 'Antwort der Baseline ist kein gültiges JSON'; En: 'Answer of the baseline is not valid JSON'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Summen über die Dateien einer Scheibe.</summary>
  TSliceTotals = record
    Checked: Integer;
    Skipped: Integer;
    BeforeFindings: Integer;
    BeforeFiles: Integer;
    AfterFindings: Integer;
    AfterFiles: Integer;
    Fixable: Integer;
    InTests: Integer;
    InBaseline: Integer;
    Samples: TArray<TLspRulePreviewSample>;
    procedure Add(const AFile: TLspRulePreviewFile);
  end;

procedure TSliceTotals.Add(const AFile: TLspRulePreviewFile);
var
  mSample: TLspRulePreviewSample;
begin
  if not AFile.Checked then
  begin
    Inc(Skipped);
    Exit;
  end;
  Inc(Checked);
  Inc(BeforeFindings, AFile.Before);
  Inc(AfterFindings, AFile.After);
  Inc(Fixable, AFile.Fixable);
  Inc(InTests, AFile.InTests);
  Inc(InBaseline, AFile.InBaseline);
  if AFile.Before > 0 then
  begin
    Inc(BeforeFiles);
  end;
  if AFile.After > 0 then
  begin
    Inc(AfterFiles);
  end;
  for mSample in AFile.Samples do
  begin
    if Length(Samples) < TLspRulePreview.cMaxSamples then
    begin
      Samples := Samples + [mSample];
    end;
  end;
end;

/// <summary>Zähler als Objekt {"findings", "files"}.</summary>
function CountsJson(AFindings, AFiles: Integer): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('findings', TJSONNumber.Create(AFindings));
  Result.AddPair('files', TJSONNumber.Create(AFiles));
end;

function SampleJson(const ASample: TLspRulePreviewSample): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', ASample.FileName);
  Result.AddPair('line', TJSONNumber.Create(ASample.Range.StartPos.Line));
  Result.AddPair('character', TJSONNumber.Create(ASample.Range.StartPos.Character));
  Result.AddPair('endLine', TJSONNumber.Create(ASample.Range.EndPos.Line));
  Result.AddPair('endCharacter', TJSONNumber.Create(ASample.Range.EndPos.Character));
  Result.AddPair('message', ASample.Message);
end;

/// <summary>Antwort einer Scheibe von AFrom bis ANext (nicht eingeschlossen) bei ATotal Dateien.</summary>
function AnswerJson(const ARule: string; AFrom, ANext, ATotal: Integer; const ATotals: TSliceTotals): TJSONObject;
var
  mSamples: TJSONArray;
  mSample: TLspRulePreviewSample;
begin
  Result := TJSONObject.Create;
  try
    Result.AddPair('rule', ARule);
    Result.AddPair('total', TJSONNumber.Create(ATotal));
    Result.AddPair('from', TJSONNumber.Create(AFrom));
    Result.AddPair('next', TJSONNumber.Create(ANext));
    Result.AddPair('done', TJSONBool.Create(ANext >= ATotal));
    Result.AddPair('checked', TJSONNumber.Create(ATotals.Checked));
    Result.AddPair('skipped', TJSONNumber.Create(ATotals.Skipped));
    Result.AddPair('before', CountsJson(ATotals.BeforeFindings, ATotals.BeforeFiles));
    Result.AddPair('after', CountsJson(ATotals.AfterFindings, ATotals.AfterFiles));
    Result.AddPair('fixable', TJSONNumber.Create(ATotals.Fixable));
    Result.AddPair('inTests', TJSONNumber.Create(ATotals.InTests));
    Result.AddPair('inBaseline', TJSONNumber.Create(ATotals.InBaseline));
    mSamples := TJSONArray.Create;
    Result.AddPair('samples', mSamples);
    for mSample in ATotals.Samples do
    begin
      mSamples.AddElement(SampleJson(mSample));
    end;
  except
    Result.Free;
    raise;
  end;
end;

{ TLspRulePreview }

constructor TLspRulePreview.Create(const ASourceFor: TLspMetricsSourceFunc; const APreview: ILspRulePreview;
  const ABaseline: ILspBaseline);
begin
  inherited Create;
  FSourceFor := ASourceFor;
  FPreview := APreview;
  FBaseline := ABaseline;
end;

procedure TLspRulePreview.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterCancellable(cCommand, Execute);
  ARegistrar.Register(cBaselineCommand, ExecuteBaseline);
end;

function TLspRulePreview.RequestOf(const AArguments: TJSONArray): TRequest;
var
  mArguments: TJSONObject;
  mEntry: TJSONValue;
begin
  Result := Default(TRequest);
  if (AArguments = nil) or (AArguments.Count < 1) or not (AArguments.Items[0] is TJSONObject) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TRulePreviewText.Arguments].Text);
  end;
  mArguments := TJSONObject(AArguments.Items[0]);
  Result.Rule := TJsonRead.TrimmedText(mArguments, 'rule');
  if Result.Rule = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TRulePreviewText.Arguments].Text);
  end;
  Result.File_ := TDocumentUris.PathOrSelf(TJsonRead.TrimmedText(mArguments, 'file'));
  mEntry := mArguments.GetValue('entry');
  if (mEntry <> nil) and not (mEntry is TJSONNull) then
  begin
    Result.Entry := mEntry.ToJSON([]);
  end;
  Result.From := TJsonRead.IntOr(mArguments, 'from', 0);
  if Result.From < 0 then
  begin
    Result.From := 0;
  end;
  Result.BudgetMs := TJsonRead.IntOr(mArguments, 'budgetMs', cDefaultBudgetMs);
  Result.BudgetMs := Max(0, Min(Result.BudgetMs, cMaxBudgetMs));
end;

function TLspRulePreview.SourceOf(const ARequest: TRequest): TLspMetricsSource;
begin
  if not (Assigned(FSourceFor) and FSourceFor(ARequest.File_, True, Result)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TRulePreviewText.NoWorkspace].Text);
  end;
end;

function TLspRulePreview.Execute(const AArguments: TJSONArray;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mRequest: TRequest;
  mSource: TLspMetricsSource;
  mTotals: TSliceTotals;
  mFile: TLspRulePreviewFile;
  mError: string;
  mIndex: Integer;
  mWatch: TStopwatch;
begin
  mRequest := RequestOf(AArguments);
  if FPreview = nil then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInternalError, cTexts[TRulePreviewText.NotAvailable].Text);
  end;
  mSource := SourceOf(mRequest);
  if Length(mSource.Files) = 0 then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TRulePreviewText.NoWorkspace].Text);
  end;
  mTotals := Default(TSliceTotals);
  mIndex := mRequest.From;
  mWatch := TStopwatch.StartNew;
  // Mindestens eine Datei je Scheibe; dann endet sie bei der Zeitgrenze.
  while mIndex < Length(mSource.Files) do
  begin
    if ACancellation <> nil then
    begin
      ACancellation.ThrowIfCancellationRequested;
    end;
    if not FPreview.Preview(mSource.Files[mIndex], mRequest.Rule, mRequest.Entry, mFile, mError) then
    begin
      raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, mError);
    end;
    mTotals.Add(mFile);
    Inc(mIndex);
    if mWatch.ElapsedMilliseconds >= mRequest.BudgetMs then
    begin
      Break;
    end;
  end;
  Result := AnswerJson(mRequest.Rule, mRequest.From, mIndex, Length(mSource.Files), mTotals);
end;

function TLspRulePreview.CheckFor(const ARequest: TRequest): TLspBaselineCheckFunc;
var
  mRequest: TRequest;
  mPreview: ILspRulePreview;
begin
  mRequest := ARequest;
  mPreview := FPreview;
  Result :=
    function(const AFileName: string; out ACheck: TLspBaselineCheck): Boolean
    var
      mResult: TLspRuleOverlayFindings;
      mError: string;
    begin
      ACheck := Default(TLspBaselineCheck);
      if not mPreview.Findings(AFileName, mRequest.Rule, mRequest.Entry, mResult, mError) then
      begin
        raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, mError);
      end;
      Result := mResult.Checked;
      ACheck.RelativePath := mResult.RelativePath;
      ACheck.Text := mResult.Text;
      ACheck.Findings := mResult.Findings;
    end;
end;

function TLspRulePreview.ExecuteBaseline(const AArguments: TJSONArray): TJSONValue;
var
  mRequest: TRequest;
  mText: string;
begin
  mRequest := RequestOf(AArguments);
  if (FPreview = nil) or (FBaseline = nil) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInternalError, cTexts[TRulePreviewText.NotAvailable].Text);
  end;
  mText := FBaseline.UpdateRule(SourceOf(mRequest), mRequest.Rule, CheckFor(mRequest));
  Result := TJSONObject.ParseJSONValue(mText);
  if Result = nil then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInternalError, cTexts[TRulePreviewText.AnswerNotJson].Text);
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.RulePreview', cTexts);

end.
