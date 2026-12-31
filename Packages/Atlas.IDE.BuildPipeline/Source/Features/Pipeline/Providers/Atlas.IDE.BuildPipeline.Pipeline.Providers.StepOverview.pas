/// <summary>Zeilen der Schrittübersicht eines Builds: die Entscheidungen ohne IDE.</summary>
/// <remarks>
/// Zeilen der Schrittübersicht eines Builds (#2302), die Entscheidungen ohne IDE: Aus den Schritten der Teilnehmer
/// (Atlas.Plugin.Build.Steps) werden die Zeilen der Zusammenfassung und die Ansicht (Atlas.IDE.BuildPipeline.
/// Pipeline.Contract.StepOverview). Nicht gelaufene Schritte nach einem Abbruch stehen in einer Zeile; wann der Ablauf
/// gezeigt wird und ob offen oder eingeklappt, entscheidet View. Texte und die Ausgabe ins Meldungsfenster liegen im
/// Hosting (Hosting.Steps, Hosting.Summary).</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Providers.StepOverview;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Steps,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.StepOverview;

type
  TAtlasStepOverview = class(TInterfacedObject, IAtlasStepOverview)
  public
    /// <summary>Zeilen in der Reihenfolge des Ablaufs; aufeinanderfolgende nicht gelaufene Schritte in einer.</summary>
    class function Rows(const ASteps: TAtlasBuildSteps): TAtlasStepRows; static;
    /// <summary>Zeigt die Zusammenfassung den Ablauf? Mit build.summary (ASummary), wenn Atlas den Build ablehnt
    /// (ARejected) und bei Befund oder Abbruch eines Teilnehmers (nicht beim Compile: seine Fehler stehen im
    /// Meldungsfenster); ohne Schritte nie.</summary>
    class function Shown(const ASteps: TAtlasBuildSteps; ASummary, ARejected: Boolean): Boolean; static;
    /// <summary>Offen (die Zeilen stehen im Meldungsfenster) bei Befund oder Abbruch eines Schritts, auch des
    /// Compiles, sonst eingeklappt unter einer Kopfzeile.</summary>
    class function Open(const ASteps: TAtlasBuildSteps): Boolean; static;
    /// <summary>Ansicht für die Zusammenfassung eines bewerteten Builds (ASummary = build.summary).</summary>
    function View(const ASteps: TAtlasBuildSteps; ASummary: Boolean;
      const AVerdict: TAtlasBuildVerdict): TAtlasStepView;
    /// <summary>Ansicht nach einem Abbruch vor dem Compile: immer gezeigt und offen.</summary>
    function CancelledView(const ASteps: TAtlasBuildSteps): TAtlasStepView;
  end;

implementation

class function TAtlasStepOverview.Rows(const ASteps: TAtlasBuildSteps): TAtlasStepRows;
const
  cMarks: array[TAtlasBuildStepResult] of TAtlasStepMark = (TAtlasStepMark.Passed, TAtlasStepMark.Finding,
    TAtlasStepMark.Failed, TAtlasStepMark.NotRun);
var
  mStep: TAtlasBuildStep;
  mRow: TAtlasStepRow;
  mLast: Integer;
begin
  Result := nil;
  for mStep in ASteps do
  begin
    mLast := High(Result);
    if (mStep.Result = TAtlasBuildStepResult.Skipped) and (mLast >= 0) and
      (Result[mLast].Mark = TAtlasStepMark.NotRun) then
    begin
      Result[mLast].Names := Result[mLast].Names + ', ' + mStep.Name;
      Continue;
    end;
    mRow := Default(TAtlasStepRow);
    mRow.Mark := cMarks[mStep.Result];
    mRow.Id := mStep.Id;
    mRow.Name := mStep.Name;
    mRow.Text := mStep.Text;
    mRow.DurationMs := mStep.DurationMs;
    mRow.FileName := mStep.FileName;
    mRow.Line := mStep.Line;
    mRow.Column := mStep.Column;
    if mStep.Result = TAtlasBuildStepResult.Skipped then
    begin
      mRow.Names := mStep.Name;
    end;
    Result := Result + [mRow];
  end;
end;

/// <summary>Hat ein Teilnehmer vor dem Compile Befunde oder abgebrochen?</summary>
function ParticipantNeedsAttention(const ASteps: TAtlasBuildSteps): Boolean;
var
  mStep: TAtlasBuildStep;
begin
  Result := False;
  for mStep in ASteps do
  begin
    if (mStep.Id <> TAtlasBuildStepList.cCompileId) and
      (mStep.Result in [TAtlasBuildStepResult.Finding, TAtlasBuildStepResult.Cancelled]) then
    begin
      Exit(True);
    end;
  end;
end;

class function TAtlasStepOverview.Shown(const ASteps: TAtlasBuildSteps; ASummary, ARejected: Boolean): Boolean;
begin
  Result := (Length(ASteps) > 0) and (ASummary or ARejected or ParticipantNeedsAttention(ASteps));
end;

class function TAtlasStepOverview.Open(const ASteps: TAtlasBuildSteps): Boolean;
begin
  Result := TAtlasBuildStepList.NeedsAttention(ASteps);
end;

/// <summary>Ansicht mit den Zeilen und der Zahl und Dauer der Schritte.</summary>
function ViewOf(const ASteps: TAtlasBuildSteps): TAtlasStepView;
begin
  Result := Default(TAtlasStepView);
  Result.Rows := TAtlasStepOverview.Rows(ASteps);
  Result.Count := Length(ASteps);
  Result.TotalMs := TAtlasBuildStepList.TotalMs(ASteps);
end;

function TAtlasStepOverview.View(const ASteps: TAtlasBuildSteps; ASummary: Boolean;
  const AVerdict: TAtlasBuildVerdict): TAtlasStepView;
begin
  Result := ViewOf(ASteps);
  Result.Rejected := AVerdict.Reason in [TAtlasBuildVerdictReason.WarningsAsErrors, TAtlasBuildVerdictReason.ZeroHints];
  Result.Shown := Shown(ASteps, ASummary, Result.Rejected);
  Result.Open := Open(ASteps);
end;

function TAtlasStepOverview.CancelledView(const ASteps: TAtlasBuildSteps): TAtlasStepView;
begin
  Result := ViewOf(ASteps);
  Result.Shown := Length(ASteps) > 0;
  Result.Open := True;
end;

end.
