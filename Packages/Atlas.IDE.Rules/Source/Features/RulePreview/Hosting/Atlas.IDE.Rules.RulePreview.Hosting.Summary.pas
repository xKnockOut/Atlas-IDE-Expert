/// <summary>Text des Dialogs „Folgen prüfen“ ohne VCL: Zeilen zum Stand, Beschriftung einer Stelle und mögliche
/// Wahl.</summary>
/// <remarks>
/// Text des Dialogs „Folgen prüfen“ (#2602), ohne VCL: Zeilen zum Stand des Probelaufs (läuft, Ergebnis, kein
/// Projekt, Fehler), Beschriftung einer Stelle und was sich in diesem Stand wählen lässt. Der Dialog
/// (Atlas.IDE.Rules.RulePreview.Hosting.Dialog) zeigt nur, was hier steht.</remarks>
unit Atlas.IDE.Rules.RulePreview.Hosting.Summary;

interface

uses
  Atlas.IDE.Rules.RulePreview.Contract;

type
  TAtlasRulePreviewSummary = class
  public
    /// <summary>Zeilen über der Liste der Stellen; nach dem Abbruch keine.</summary>
    class function Lines(const AOutcome: TAtlasRulePreviewResult): TArray<string>; static;
    /// <summary>Eine Stelle für die Liste: Datei, Zeile ab 1 und Meldung.</summary>
    class function SampleCaption(const ASample: TAtlasRulePreviewSample): string; static;
    /// <summary>„Einschalten“ geht, sobald der Lauf nicht mehr läuft; auch ohne Projekt und nach einem Fehler.
    /// </summary>
    class function CanEnable(const AOutcome: TAtlasRulePreviewResult): Boolean; static;
    /// <summary>„Einschalten und Baseline anlegen“ geht nur mit vollständigem Ergebnis.</summary>
    class function CanBaseline(const AOutcome: TAtlasRulePreviewResult): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Rules.RulePreview.Hosting.Texts;

function Fmt(AId: TAtlasRulesPreviewDialogTextId; const AArgs: array of const): string;
begin
  Result := TAtlasRulesPreviewDialogStrings.Fmt(AId, AArgs);
end;

/// <summary>Zeilen des vollständigen Ergebnisses.</summary>
function ResultLines(const AOutcome: TAtlasRulePreviewResult): TArray<string>;
var
  mDifference: Integer;
begin
  Result := nil;
  if AOutcome.After.Findings = 0 then
  begin
    Result := [Fmt(TAtlasRulesPreviewDialogTextId.SummaryNone, [AOutcome.Before.Findings, AOutcome.Before.Files])];
  end
  else
  begin
    Result := [Fmt(TAtlasRulesPreviewDialogTextId.Summary, [AOutcome.After.Findings, AOutcome.After.Files,
      AOutcome.Before.Findings, AOutcome.Before.Files])];
  end;
  mDifference := AOutcome.After.Findings - AOutcome.Before.Findings;
  if mDifference > 0 then
  begin
    Result := Result + [Fmt(TAtlasRulesPreviewDialogTextId.MoreFindings, [mDifference])];
  end
  else if mDifference < 0 then
  begin
    Result := Result + [Fmt(TAtlasRulesPreviewDialogTextId.FewerFindings, [-mDifference])];
  end
  else
  begin
    Result := Result + [TAtlasRulesPreviewDialogStrings.Text(TAtlasRulesPreviewDialogTextId.SameFindings)];
  end;
  if AOutcome.After.Findings > 0 then
  begin
    Result := Result + [Fmt(TAtlasRulesPreviewDialogTextId.Fixable, [AOutcome.Fixable]),
      Fmt(TAtlasRulesPreviewDialogTextId.InTests, [AOutcome.InTests])];
  end;
  if AOutcome.InBaseline > 0 then
  begin
    Result := Result + [Fmt(TAtlasRulesPreviewDialogTextId.InBaseline, [AOutcome.InBaseline,
      AOutcome.After.Findings - AOutcome.InBaseline])];
  end;
end;

{ TAtlasRulePreviewSummary }

class function TAtlasRulePreviewSummary.Lines(const AOutcome: TAtlasRulePreviewResult): TArray<string>;
begin
  Result := nil;
  case AOutcome.State of
    TAtlasRulePreviewState.Waiting, TAtlasRulePreviewState.Running:
      begin
        if AOutcome.Total > 0 then
        begin
          Result := [Fmt(TAtlasRulesPreviewDialogTextId.Running, [AOutcome.Checked, AOutcome.Total])];
        end
        else
        begin
          Result := [TAtlasRulesPreviewDialogStrings.Text(TAtlasRulesPreviewDialogTextId.RunningFirst)];
        end;
      end;
    TAtlasRulePreviewState.Done:
      Result := ResultLines(AOutcome);
    TAtlasRulePreviewState.Cancelled:
      Result := nil;
    TAtlasRulePreviewState.NoProject:
      Result := [TAtlasRulesPreviewDialogStrings.Text(TAtlasRulesPreviewDialogTextId.NoProject)];
    TAtlasRulePreviewState.Failed:
      Result := [Fmt(TAtlasRulesPreviewDialogTextId.Failed, [AOutcome.Error])];
  end;
end;

class function TAtlasRulePreviewSummary.SampleCaption(const ASample: TAtlasRulePreviewSample): string;
begin
  Result := Fmt(TAtlasRulesPreviewDialogTextId.SampleLine, [ExtractFileName(ASample.FileName), ASample.Line + 1,
    ASample.Message]);
end;

class function TAtlasRulePreviewSummary.CanEnable(const AOutcome: TAtlasRulePreviewResult): Boolean;
begin
  Result := AOutcome.State in [TAtlasRulePreviewState.Done, TAtlasRulePreviewState.Failed,
    TAtlasRulePreviewState.NoProject];
end;

class function TAtlasRulePreviewSummary.CanBaseline(const AOutcome: TAtlasRulePreviewResult): Boolean;
begin
  Result := AOutcome.State = TAtlasRulePreviewState.Done;
end;

end.
