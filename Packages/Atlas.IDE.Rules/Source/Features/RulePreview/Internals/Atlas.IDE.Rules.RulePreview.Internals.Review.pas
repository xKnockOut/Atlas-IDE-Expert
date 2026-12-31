/// <summary>Ablauf von „Folgen prüfen“ im Regel-Editor ohne VCL und Open Tools API: Lauf, Dialog und Wahl.</summary>
/// <remarks>
/// Ablauf von „Folgen prüfen“ im Regel-Editor (#2602), ohne VCL und Open Tools API: Der Lauf (Atlas.IDE.Rules.
/// RulePreview.Internals.Run) geht an den Dialog, der ihn startet und die Wahl zurückgibt.
/// - Abbrechen: nichts ändert sich, der Lauf endet.
/// - Einschalten: die Regel mit ihrem Eintrag in den Regel-Editor übernehmen (AEnable).
/// - Einschalten und Baseline anlegen: wie Einschalten, danach schreibt der Server die Baseline nur für diese Regel
///   (atlas.baselineRule, im Hintergrund); die Meldung steht danach in der Meldungsansicht. Ohne Projekt gibt es
///   keine Baseline, es bleibt beim Einschalten.
/// Die Antwort des Servers erreicht das Modul nur, solange es angemeldet ist (Regel 3, Ask der Shell).</remarks>
unit Atlas.IDE.Rules.RulePreview.Internals.Review;

interface

uses
  System.SysUtils,
  Atlas.IDE.Rules.RulePreview.Contract;

type
  TAtlasRulePreviewReview = class
  public const
    /// <summary>Die Baseline einer Regel prüft alle Dateien des Projekts.</summary>
    cBaselineTimeoutMs = 300000;
    /// <summary>ARule mit dem Eintrag AEntryJson ('' = Eintrag entfernt) prüfen und zeigen; AEnable schaltet die
    /// Regel im Regel-Editor ein.</summary>
    class procedure Execute(const AServices: TAtlasRulePreviewServices; const ARule, AEntryJson: string;
      const AEnable: TProc); static;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.RulePreview.Internals.Texts,
  Atlas.IDE.Rules.RulePreview.Internals.Run;

procedure Say(const AServices: TAtlasRulePreviewServices; const AText: string);
begin
  if Assigned(AServices.Message) then
  begin
    AServices.Message(AText);
  end;
end;

/// <summary>Meldung zur Antwort von atlas.baselineRule.</summary>
function BaselineMessage(const ARule, AAnswer: string): string;
var
  mValue: TJSONValue;
  mObject: TJSONObject;
begin
  Result := TAtlasRulesPreviewStrings.Fmt(TAtlasRulesPreviewTextId.BaselineFailed,
    [ARule, TAtlasStrings.Text(TAtlasTextId.ProblemsNoServer)]);
  if AAnswer = '' then
  begin
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(AAnswer);
  try
    if mValue is TJSONObject then
    begin
      mObject := TJSONObject(mValue);
      Result := TAtlasRulesPreviewStrings.Fmt(TAtlasRulesPreviewTextId.BaselineDone, [ARule,
        mObject.GetValue<Integer>('added', 0) + mObject.GetValue<Integer>('unchanged', 0),
        mObject.GetValue<Integer>('total', 0)]);
    end
    else
    begin
      Result := TAtlasRulesPreviewStrings.Fmt(TAtlasRulesPreviewTextId.BaselineFailed,
        [ARule, TAtlasRulesPreviewStrings.Text(TAtlasRulesPreviewTextId.AnswerUnreadable)]);
    end;
  finally
    mValue.Free;
  end;
end;

/// <summary>Antwort der Baseline (Hauptthread); eigene Routine, damit der Rahmen nur Dienste und Regel hält.
/// </summary>
function BaselineAnswer(const AServices: TAtlasRulePreviewServices; const ARule: string): TProc<string>;
var
  mServices: TAtlasRulePreviewServices;
  mRule: string;
begin
  mServices := AServices;
  mRule := ARule;
  Result :=
    procedure(AAnswer: string)
    begin
      Say(mServices, BaselineMessage(mRule, AAnswer));
    end;
end;

procedure WriteBaseline(const AServices: TAtlasRulePreviewServices; const ARule, AProjectFile, AEntryJson: string);
begin
  if not Assigned(AServices.Ask) or not AServices.Ask(TAtlasRulePreviewRun.cBaselineCommand,
    TAtlasRulePreviewRun.BaselineArgumentsJson(ARule, AProjectFile, AEntryJson),
    TAtlasRulePreviewReview.cBaselineTimeoutMs, BaselineAnswer(AServices, ARule)) then
  begin
    Say(AServices, BaselineMessage(ARule, ''));
  end;
end;

{ TAtlasRulePreviewReview }

class procedure TAtlasRulePreviewReview.Execute(const AServices: TAtlasRulePreviewServices; const ARule,
  AEntryJson: string; const AEnable: TProc);
var
  mProjectFile: string;
  mRun: IAtlasRulePreviewRun;
  mChoice: TAtlasRulePreviewChoice;
begin
  if not Assigned(AServices.Show) then
  begin
    Exit;
  end;
  mProjectFile := '';
  if Assigned(AServices.ProjectFile) then
  begin
    mProjectFile := AServices.ProjectFile();
  end;
  mRun := TAtlasRulePreviewRun.Create(ARule, mProjectFile, AEntryJson, AServices.Ask, AServices.Open);
  mChoice := AServices.Show(mRun);
  // Mit dem Dialog endet der Lauf: Eine noch laufende Scheibe kommt nicht mehr an, und der Dialog ist freigegeben.
  mRun.OnChanged := nil;
  mRun.Cancel;
  if mChoice = TAtlasRulePreviewChoice.Cancel then
  begin
    Exit;
  end;
  if Assigned(AEnable) then
  begin
    AEnable();
  end;
  if (mChoice = TAtlasRulePreviewChoice.EnableWithBaseline) and (mProjectFile <> '') then
  begin
    WriteBaseline(AServices, ARule, mProjectFile, AEntryJson);
  end;
end;

end.
