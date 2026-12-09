unit Atlas.IDE.BuildPipeline.Pipeline.StepOverview;

// Zeilen der Schrittübersicht eines Builds (#2302), die Entscheidungen ohne IDE: Aus den Schritten der Teilnehmer
// (Atlas.Plugin.Build.Steps) werden die Zeilen der Zusammenfassung. Nicht gelaufene Schritte nach einem Abbruch
// stehen in einer Zeile; wann der Ablauf gezeigt wird und ob offen oder eingeklappt, entscheidet Shown und Open.
// Texte und die Ausgabe ins Meldungsfenster liegen in Hosting.Summary.

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  Atlas.Plugin.Build.Steps;

type
  /// <summary>Passed = ✓, Finding = ! (lief mit Befund weiter), Failed = ✗ (hat abgebrochen), NotRun = ·.</summary>
  TAtlasStepMark = (Passed, Finding, Failed, NotRun);

  TAtlasStepRow = record
    Mark: TAtlasStepMark;
    /// <summary>Der Schritt der Zeile; bei NotRun der erste nicht gelaufene.</summary>
    Step: TAtlasBuildStep;
    /// <summary>Nur bei NotRun: Namen aller nicht gelaufenen Schritte, durch Komma getrennt.</summary>
    Names: string;
  end;

  TAtlasStepRows = TArray<TAtlasStepRow>;

  TAtlasStepOverview = class
  public
    /// <summary>Zeilen in der Reihenfolge des Ablaufs; aufeinanderfolgende nicht gelaufene Schritte in einer.</summary>
    class function Rows(const ASteps: TAtlasBuildSteps): TAtlasStepRows; static;
    /// <summary>Dauer als „0,6 s“ (ADecimalComma) bzw. „0.6 s“, auf Zehntel gerundet.</summary>
    class function Seconds(ADurationMs: Int64; ADecimalComma: Boolean): string; static;
    /// <summary>Zeigt die Zusammenfassung den Ablauf? Mit build.summary (ASummary), wenn Atlas den Build ablehnt
    /// (ARejected) und bei Befund oder Abbruch eines Teilnehmers (nicht beim Compile: seine Fehler stehen im
    /// Meldungsfenster); ohne Schritte nie.</summary>
    class function Shown(const ASteps: TAtlasBuildSteps; ASummary, ARejected: Boolean): Boolean; static;
    /// <summary>Offen (die Zeilen stehen im Meldungsfenster) bei Befund oder Abbruch eines Schritts, auch des
    /// Compiles, sonst eingeklappt unter einer Kopfzeile.</summary>
    class function Open(const ASteps: TAtlasBuildSteps): Boolean; static;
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
    mRow.Step := mStep;
    if mStep.Result = TAtlasBuildStepResult.Skipped then
    begin
      mRow.Names := mStep.Name;
    end;
    Result := Result + [mRow];
  end;
end;

class function TAtlasStepOverview.Seconds(ADurationMs: Int64; ADecimalComma: Boolean): string;
var
  mTenths: Int64;
  mSeparator: string;
begin
  mTenths := (ADurationMs + 50) div 100;
  mSeparator := '.';
  if ADecimalComma then
  begin
    mSeparator := ',';
  end;
  Result := IntToStr(mTenths div 10) + mSeparator + IntToStr(mTenths mod 10) + ' s';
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

end.
