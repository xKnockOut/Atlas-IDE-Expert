/// <summary>Probelauf einer Regel für „Folgen prüfen“ ohne VCL und Open Tools API, in Scheiben über den
/// Server.</summary>
/// <remarks>
/// Probelauf einer Regel für „Folgen prüfen“ im Regel-Editor (#2602), ohne VCL und Open Tools API.
/// - Anfrage: atlas.server.rulePreview mit der Regel, dem Projekt und dem Eintrag der Regel, wie er nach dem
///   Einschalten in "rules" stünde; der Server prüft die Dateien des Arbeitsbereichs einmal mit den bisherigen
///   Einstellungen und einmal mit diesem Eintrag.
/// - Scheiben: Jede Antwort deckt nur so viele Dateien ab, wie in die Zeitgrenze des Servers passen (next, done);
///   der Lauf rechnet die Summen zusammen, behält die ersten drei Stellen und fragt die nächste Scheibe an. So
///   bleibt jede Anfrage unter dem Zeitlimit des Servers, und der Abbruch wirkt nach der laufenden Scheibe.
/// - Ende: Done, Failed (keine oder unlesbare Antwort, kein Fortschritt), Cancelled; ohne Projekt gleich NoProject.
/// Eine späte Antwort nach dem Abbruch bleibt ohne Wirkung. Die Anfrage selbst reicht die Shell des Moduls herein
/// (Ask): Die Antwort kommt im Hauptthread und nur, solange das Modul angemeldet ist.</remarks>
unit Atlas.IDE.Rules.RulePreview.Internals.Run;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Rules.RulePreview.Contract;

type
  /// <summary>Wohin die Antwort einer Scheibe geht; hält den Lauf bis dahin am Leben.</summary>
  IAtlasRulePreviewSink = interface
    ['{A5E03B78-62D1-4C94-8E17-0F3B9D4A2C65}']
    /// <summary>Antwort AAnswer des Servers zur Scheibe ab der Datei AFrom übernehmen.</summary>
    procedure Accept(AFrom: Integer; const AAnswer: string);
  end;

  TAtlasRulePreviewRun = class(TInterfacedObject, IAtlasRulePreviewRun, IAtlasRulePreviewSink)
  public const
    cCommand = 'atlas.server.rulePreview';
    cBaselineCommand = 'atlas.baselineRule';
    /// <summary>Zeitgrenze einer Scheibe im Server (Millisekunden); der Server nimmt höchstens 5000.</summary>
    cBudgetMs = 2500;
    /// <summary>Frist einer Anfrage: Zeitgrenze der Scheibe plus Rechenzeit der letzten Datei.</summary>
    cSliceTimeoutMs = 30000;
  private
    FRule: string;
    FProjectFile: string;
    FEntryJson: string;
    FAsk: TAtlasRulePreviewAsk;
    FOpen: TAtlasRulePreviewOpen;
    FOutcome: TAtlasRulePreviewResult;
    FOnChanged: TProc;
    FStarted: Boolean;
    /// <inheritdoc/>
    function GetRule: string;
    /// <inheritdoc/>
    function GetOutcome: TAtlasRulePreviewResult;
    /// <inheritdoc/>
    function GetOnChanged: TProc;
    /// <inheritdoc/>
    procedure SetOnChanged(const AValue: TProc);
    /// <summary>Änderung an den Hörer melden; er darf sich dabei abmelden.</summary>
    procedure Changed;
    /// <summary>Lauf beenden: AState, bei Failed mit AError.</summary>
    procedure Finish(AState: TAtlasRulePreviewState; const AError: string);
    /// <summary>Scheibe ab AFrom anfragen; ohne laufenden Server Failed.</summary>
    procedure Request(AFrom: Integer);
    /// <summary>Summen einer Antwort übernehmen; False, wenn sie sich nicht lesen lässt.</summary>
    function Merge(const AAnswer: TJSONObject): Boolean;
    /// <inheritdoc/>
    procedure Accept(AFrom: Integer; const AAnswer: string);
  public
    /// <summary>ARule: Regel, AProjectFile: Projekt ('' = keins), AEntryJson: Eintrag der Regel wie unter "rules" als
    /// JSON-Text ('' = Eintrag entfernt). AOpen darf nil sein.</summary>
    constructor Create(const ARule, AProjectFile, AEntryJson: string; const AAsk: TAtlasRulePreviewAsk;
      const AOpen: TAtlasRulePreviewOpen);
    /// <summary>Argumente für atlas.server.rulePreview als JSON-Text; AFrom ist die Nummer der ersten Datei.</summary>
    class function ArgumentsJson(const ARule, AProjectFile, AEntryJson: string; AFrom, ABudgetMs: Integer): string;
      static;
    /// <summary>Argumente für atlas.baselineRule als JSON-Text (ohne Scheibe).</summary>
    class function BaselineArgumentsJson(const ARule, AProjectFile, AEntryJson: string): string; static;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    procedure Open(const ASample: TAtlasRulePreviewSample);
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.RulePreview.Internals.Texts;

const
  /// <summary>Stellen, die der Dialog zeigt.</summary>
  cMaxSamples = 3;

/// <summary>Eintrag als JSON-Wert: gültiges JSON wie es ist, sonst als Text (ein Schweregrad ohne
/// Anführungszeichen); '' als null.</summary>
function EntryValue(const AEntryJson: string): TJSONValue;
begin
  Result := nil;
  if Trim(AEntryJson) <> '' then
  begin
    Result := TJSONObject.ParseJSONValue(AEntryJson);
  end;
  if Result = nil then
  begin
    if Trim(AEntryJson) = '' then
    begin
      Result := TJSONNull.Create;
    end
    else
    begin
      Result := TJSONString.Create(Trim(AEntryJson));
    end;
  end;
end;

function Arguments(const ARule, AProjectFile, AEntryJson: string; AFrom, ABudgetMs: Integer;
  AWithSlice: Boolean): string;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  mArguments := TJSONArray.Create;
  try
    mOptions := TJSONObject.Create;
    mArguments.AddElement(mOptions);
    mOptions.AddPair('rule', ARule);
    mOptions.AddPair('file', AProjectFile);
    mOptions.AddPair('entry', EntryValue(AEntryJson));
    if AWithSlice then
    begin
      mOptions.AddPair('from', TJSONNumber.Create(AFrom));
      mOptions.AddPair('budgetMs', TJSONNumber.Create(ABudgetMs));
    end;
    Result := mArguments.ToJSON([]);
  finally
    mArguments.Free;
  end;
end;

/// <summary>Treffer und Dateien aus dem Objekt AName ({"findings", "files"}).</summary>
function CountsOf(const AObject: TJSONObject; const AName: string): TAtlasRulePreviewCounts;
var
  mCounts: TJSONObject;
begin
  Result := Default(TAtlasRulePreviewCounts);
  if AObject.TryGetValue<TJSONObject>(AName, mCounts) then
  begin
    Result.Findings := TJsonRead.IntOr(mCounts, 'findings', 0);
    Result.Files := TJsonRead.IntOr(mCounts, 'files', 0);
  end;
end;

function SampleOf(const AObject: TJSONObject): TAtlasRulePreviewSample;
begin
  Result := Default(TAtlasRulePreviewSample);
  Result.FileName := TJsonRead.Text(AObject, 'file');
  Result.Line := TJsonRead.IntOr(AObject, 'line', 0);
  Result.Character := TJsonRead.IntOr(AObject, 'character', 0);
  Result.Message := TJsonRead.Text(AObject, 'message');
end;

{ TAtlasRulePreviewRun }

constructor TAtlasRulePreviewRun.Create(const ARule, AProjectFile, AEntryJson: string;
  const AAsk: TAtlasRulePreviewAsk; const AOpen: TAtlasRulePreviewOpen);
begin
  inherited Create;
  FRule := ARule;
  FProjectFile := AProjectFile;
  FEntryJson := AEntryJson;
  FAsk := AAsk;
  FOpen := AOpen;
  FOutcome := Default(TAtlasRulePreviewResult);
  FOutcome.State := TAtlasRulePreviewState.Waiting;
end;

class function TAtlasRulePreviewRun.ArgumentsJson(const ARule, AProjectFile, AEntryJson: string; AFrom,
  ABudgetMs: Integer): string;
begin
  Result := Arguments(ARule, AProjectFile, AEntryJson, AFrom, ABudgetMs, True);
end;

class function TAtlasRulePreviewRun.BaselineArgumentsJson(const ARule, AProjectFile, AEntryJson: string): string;
begin
  Result := Arguments(ARule, AProjectFile, AEntryJson, 0, 0, False);
end;

function TAtlasRulePreviewRun.GetRule: string;
begin
  Result := FRule;
end;

function TAtlasRulePreviewRun.GetOutcome: TAtlasRulePreviewResult;
begin
  Result := FOutcome;
end;

function TAtlasRulePreviewRun.GetOnChanged: TProc;
begin
  Result := FOnChanged;
end;

procedure TAtlasRulePreviewRun.SetOnChanged(const AValue: TProc);
begin
  FOnChanged := AValue;
end;

procedure TAtlasRulePreviewRun.Changed;
var
  mHandler: TProc;
begin
  // Der Empfänger darf sich beim Aufruf abmelden (OnChanged := nil): vorher merken.
  mHandler := FOnChanged;
  if Assigned(mHandler) then
  begin
    mHandler();
  end;
end;

procedure TAtlasRulePreviewRun.Finish(AState: TAtlasRulePreviewState; const AError: string);
begin
  FOutcome.State := AState;
  FOutcome.Error := AError;
  Changed;
end;

procedure TAtlasRulePreviewRun.Start;
begin
  if FStarted then
  begin
    Exit;
  end;
  FStarted := True;
  if FProjectFile = '' then
  begin
    Finish(TAtlasRulePreviewState.NoProject, '');
    Exit;
  end;
  FOutcome.State := TAtlasRulePreviewState.Running;
  Changed;
  Request(0);
end;

procedure TAtlasRulePreviewRun.Cancel;
begin
  if FOutcome.State in [TAtlasRulePreviewState.Waiting, TAtlasRulePreviewState.Running] then
  begin
    Finish(TAtlasRulePreviewState.Cancelled, '');
  end;
end;

procedure TAtlasRulePreviewRun.Open(const ASample: TAtlasRulePreviewSample);
begin
  if Assigned(FOpen) then
  begin
    FOpen(ASample);
  end;
end;

procedure TAtlasRulePreviewRun.Request(AFrom: Integer);
var
  mSink: IAtlasRulePreviewSink;
  mDone: TProc<string>;
begin
  // Die Antwort hält den Lauf über mSink am Leben, bis sie eintrifft.
  mSink := Self;
  mDone :=
    procedure(AAnswer: string)
    begin
      mSink.Accept(AFrom, AAnswer);
    end;
  if not Assigned(FAsk) or not FAsk(cCommand, ArgumentsJson(FRule, FProjectFile, FEntryJson, AFrom, cBudgetMs),
    cSliceTimeoutMs, mDone) then
  begin
    Finish(TAtlasRulePreviewState.Failed, TAtlasStrings.Text(TAtlasTextId.ProblemsNoServer));
  end;
end;

function TAtlasRulePreviewRun.Merge(const AAnswer: TJSONObject): Boolean;
var
  mSamples: TJSONArray;
  mItem: TJSONValue;
  mBefore, mAfter: TAtlasRulePreviewCounts;
begin
  Result := (AAnswer.GetValue('next') <> nil) and (AAnswer.GetValue('total') <> nil);
  if not Result then
  begin
    Exit;
  end;
  FOutcome.Total := TJsonRead.IntOr(AAnswer, 'total', 0);
  Inc(FOutcome.Checked, TJsonRead.IntOr(AAnswer, 'checked', 0));
  mBefore := CountsOf(AAnswer, 'before');
  mAfter := CountsOf(AAnswer, 'after');
  Inc(FOutcome.Before.Findings, mBefore.Findings);
  Inc(FOutcome.Before.Files, mBefore.Files);
  Inc(FOutcome.After.Findings, mAfter.Findings);
  Inc(FOutcome.After.Files, mAfter.Files);
  Inc(FOutcome.Fixable, TJsonRead.IntOr(AAnswer, 'fixable', 0));
  Inc(FOutcome.InTests, TJsonRead.IntOr(AAnswer, 'inTests', 0));
  Inc(FOutcome.InBaseline, TJsonRead.IntOr(AAnswer, 'inBaseline', 0));
  if AAnswer.TryGetValue<TJSONArray>('samples', mSamples) then
  begin
    for mItem in mSamples do
    begin
      if (Length(FOutcome.Samples) < cMaxSamples) and (mItem is TJSONObject) then
      begin
        FOutcome.Samples := FOutcome.Samples + [SampleOf(TJSONObject(mItem))];
      end;
    end;
  end;
end;

procedure TAtlasRulePreviewRun.Accept(AFrom: Integer; const AAnswer: string);
var
  mValue: TJSONValue;
  mNext: Integer;
  mFinished: Boolean;
begin
  // Nach dem Abbruch (oder sonst einem Ende) ändert eine späte Antwort nichts mehr.
  if FOutcome.State <> TAtlasRulePreviewState.Running then
  begin
    Exit;
  end;
  if AAnswer = '' then
  begin
    Finish(TAtlasRulePreviewState.Failed, TAtlasStrings.Text(TAtlasTextId.ProblemsNoServer));
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(AAnswer);
  try
    if not (mValue is TJSONObject) or not Merge(TJSONObject(mValue)) then
    begin
      Finish(TAtlasRulePreviewState.Failed,
        TAtlasRulesPreviewStrings.Text(TAtlasRulesPreviewTextId.AnswerUnreadable));
      Exit;
    end;
    mNext := TJsonRead.IntOr(TJSONObject(mValue), 'next', AFrom);
    mFinished := TJsonRead.Flag(TJSONObject(mValue), 'done') or (mNext >= FOutcome.Total);
  finally
    mValue.Free;
  end;
  if mFinished then
  begin
    Finish(TAtlasRulePreviewState.Done, '');
  end
  else if mNext <= AFrom then
  begin
    // Jede Scheibe prüft mindestens eine Datei; sonst fragte der Lauf ewig dieselbe.
    Finish(TAtlasRulePreviewState.Failed, TAtlasRulesPreviewStrings.Fmt(TAtlasRulesPreviewTextId.NoProgress,
      [AFrom]));
  end
  else
  begin
    Changed;
    Request(mNext);
  end;
end;

end.
