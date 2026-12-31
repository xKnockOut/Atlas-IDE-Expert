/// <summary>Texte des Fensters „Bau-Zwilling“ und seines Statusfelds aus dem Stand eines Laufs.</summary>
/// <remarks>
/// Texte des Fensters „Bau-Zwilling“ und seines Statusfelds (#2303), gerechnet aus dem Stand eines Laufs: Kopfzeile,
/// laufender Schritt, Statuszeile, Statusfeld, Zellen der Projekte und Meldungen, Text für die Zwischenablage. Reine
/// Rechnung ohne VCL; Tönung und Filter stehen in Atlas.IDE.Build.Twin.Hosting.View.</remarks>
unit Atlas.IDE.Build.Twin.Hosting.Format;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.MatrixRows.Contract,
  Atlas.IDE.Build.Twin.Contract;

type
  /// <summary>Texte des Fensters „Bau-Zwilling“ und seines Statusfelds.</summary>
  TAtlasTwinFormat = class
  public
    /// <summary>„Atlas.groupproj · Stand a7340db + 3 geänderte Dateien (1 ungespeichert) · Profil AtlasBuild“.
    /// </summary>
    class function Head(const AState: TAtlasTwinRunState; const AProfile: string): string; static;
    /// <summary>Was gerade läuft („Projekt 3 von 7: Atlas.Search, Win64/Debug …“); '' ohne Lauf.</summary>
    class function Step(const AState: TAtlasTwinRunState): string; static;
    /// <summary>Statuszeile: Zusammenfassung des letzten Laufs bzw. seit wann einer läuft.</summary>
    class function Status(const AState: TAtlasTwinRunState; ANow: TDateTime): string; static;
    /// <summary>Text des Statusfelds in der Atlas-Leiste; '' vor dem ersten Lauf der Sitzung.</summary>
    class function Field(const AState: TAtlasTwinRunState; ANow: TDateTime): string; static;
    /// <summary>Hinweis am Statusfeld: was gerade läuft bzw. das letzte Ergebnis.</summary>
    class function FieldHint(const AState: TAtlasTwinRunState; ANow: TDateTime): string; static;
    /// <summary>Dauer „1:04“ bzw. „1:02:03“.</summary>
    class function Clock(AMs: Int64): string; static;
    /// <summary>Name des Projekts ohne Endung; bei einem Testlauf „Tests: Name“.</summary>
    class function ProjectCell(const ARow: TAtlasMatrixRow): string; static;
    /// <summary>Plattform und Konfiguration („Win64/Debug“).</summary>
    class function TargetCell(const ARow: TAtlasMatrixRow): string; static;
    /// <summary>„0/1/2“ (Fehler/Warnungen/Hinweise), „2 Fehler“, „8.913 von 8.914 bestanden“ oder der Zustand.
    /// </summary>
    class function ResultCell(const ARow: TAtlasMatrixRow): string; static;
    /// <summary>Dauer der Zeile; '' ohne Ergebnis.</summary>
    class function DurationCell(const ARow: TAtlasMatrixRow): string; overload; static;
    /// <summary>Dauer der Zeile; bei der laufenden, wie lange der Schritt in AState schon dauert.</summary>
    class function DurationCell(const ARow: TAtlasMatrixRow; const AState: TAtlasTwinRunState; ANow: TDateTime):
      string; overload; static;
    /// <summary>Art der Meldung AMessage der Zeile ARow; ein roter Test ist kein Fehler des Compilers.</summary>
    class function KindCell(const ARow: TAtlasMatrixRow; const AMessage: TAtlasCompilerMessage): string; static;
    /// <summary>Dateiname der Meldung ohne Ordner.</summary>
    class function FileCell(const AMessage: TAtlasCompilerMessage): string; static;
    /// <summary>Zeile der Meldung; '' ohne.</summary>
    class function LineCell(const AMessage: TAtlasCompilerMessage): string; static;
    /// <summary>Code und Text der Meldung, der Code nur einmal.</summary>
    class function TextCell(const AMessage: TAtlasCompilerMessage): string; static;
    /// <summary>Überschrift der Meldungen von ARow.</summary>
    class function MessagesCaption(const ARow: TAtlasMatrixRow): string; static;
    /// <summary>Warum es zu ARow keine Meldungen gibt.</summary>
    class function MessagesNote(const ARow: TAtlasMatrixRow): string; static;
    /// <summary>Meldungen von ARow für die Zwischenablage, je Zeile eine: „Datei(Zeile): Art: Text“.</summary>
    class function CopyText(const ARow: TAtlasMatrixRow): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Twin.Contract.Run,
  Atlas.IDE.Build.Framework.Projects.Names,
  Atlas.IDE.Build.Twin.Hosting.View,
  Atlas.IDE.Build.Twin.Hosting.WindowTexts;

const
  /// <summary>Trennt die Teile einer Zeile.</summary>
  cSeparator = ' · ';
  /// <summary>Ab dieser Länge ist eine Revision ein Hash von Git (40 bzw. 64 Zeichen); SVN zählt.</summary>
  cHashLength = 40;
  /// <summary>So viele Zeichen eines Hashs werden gezeigt.</summary>
  cShortHash = 7;

type
  /// <summary>Kurzname für die Texte des Fensters.</summary>
  TId = TAtlasTwinWindowTextId;

  /// <summary>Summen über die Zeilen eines Laufs.</summary>
  TRunCounts = record
    /// <summary>Zeilen der Projekte, ohne Testläufe.</summary>
    Projects: Integer;
    /// <summary>Davon ohne Fehler, Warnung und Hinweis.</summary>
    Clean: Integer;
    /// <summary>Fehler.</summary>
    Errors: Integer;
    /// <summary>Warnungen.</summary>
    Warnings: Integer;
    /// <summary>Hinweise.</summary>
    Hints: Integer;
    /// <summary>Zeilen je Zustand, ohne Testläufe.</summary>
    States: array[TAtlasMatrixState] of Integer;
    /// <summary>Testläufe.</summary>
    TestRuns: Integer;
    /// <summary>Bestandene Tests aller Testläufe.</summary>
    TestsPassed: Integer;
    /// <summary>Rote Tests aller Testläufe.</summary>
    TestsRed: Integer;
    /// <summary>Tests aller Testläufe, auch übersprungene.</summary>
    TestsTotal: Integer;
    /// <summary>Zeilen, die nicht gelungen sind, mit Testläufen.</summary>
    Bad: Integer;
  end;

/// <summary>Text AId des Fensters.</summary>
function T(AId: TId): string;
begin
  Result := TAtlasTwinWindowStrings.Text(AId);
end;

/// <summary>Text AId des Fensters mit Platzhaltern.</summary>
function F(AId: TId; const AArgs: array of const): string;
begin
  Result := TAtlasTwinWindowStrings.Fmt(AId, AArgs);
end;

/// <summary>Hängt AText mit ASeparator an AInto; ein leerer Text ändert nichts.</summary>
procedure Append(var AInto: string; const ASeparator, AText: string);
begin
  if AText = '' then
  begin
    Exit;
  end;
  if AInto <> '' then
  begin
    AInto := AInto + ASeparator;
  end;
  AInto := AInto + AText;
end;

/// <summary>Zeilen und Testläufe von ARows gezählt.</summary>
function CountRows(const ARows: TArray<TAtlasMatrixRow>): TRunCounts;
var
  mRow: TAtlasMatrixRow;
begin
  Result := Default(TRunCounts);
  for mRow in ARows do
  begin
    Inc(Result.Bad, Ord(mRow.State <> TAtlasMatrixState.Succeeded));
    if mRow.IsTestRun then
    begin
      Inc(Result.TestRuns);
      Inc(Result.TestsPassed, mRow.TestsPassed);
      Inc(Result.TestsRed, mRow.Errors);
      Inc(Result.TestsTotal, mRow.TestsTotal);
    end
    else
    begin
      Inc(Result.Projects);
      Inc(Result.States[mRow.State]);
      Inc(Result.Errors, mRow.Errors);
      Inc(Result.Warnings, mRow.Warnings);
      Inc(Result.Hints, mRow.Hints);
      Inc(Result.Clean, Ord(TAtlasTwinView.Tone(mRow) = TAtlasTwinTone.Good));
    end;
  end;
end;

/// <summary>AMany mit der Zahl, bei 1 AOne; '' bei 0.</summary>
function Counted(ACount: Integer; AOne, AMany: TId): string;
begin
  case ACount of
    0: Result := '';
    1: Result := F(AOne, [ACount]);
  else
    Result := F(AMany, [ACount]);
  end;
end;

/// <summary>Zusammenfassung der Projekte: „1 von 4 mit 0/0/0, 2 Fehler, 1 übersprungen“.</summary>
function ProjectSummary(const ACounts: TRunCounts): string;
begin
  Result := '';
  if ACounts.Projects = 0 then
  begin
    Exit;
  end;
  Result := F(TId.CountClean, [ACounts.Clean, ACounts.Projects]);
  Append(Result, ', ', Counted(ACounts.Errors, TId.CountErrorsOne, TId.CountErrorsMany));
  Append(Result, ', ', TAtlasStrings.BuildCounts(ACounts.Warnings, 0));
  Append(Result, ', ', TAtlasStrings.BuildCounts(0, ACounts.Hints));
  Append(Result, ', ', Counted(ACounts.States[TAtlasMatrixState.Skipped], TId.CountSkipped, TId.CountSkipped));
  Append(Result, ', ', Counted(ACounts.States[TAtlasMatrixState.NotBuilt], TId.CountNotBuilt, TId.CountNotBuilt));
  Append(Result, ', ', Counted(ACounts.States[TAtlasMatrixState.Cancelled], TId.CountCancelled, TId.CountCancelled));
end;

/// <summary>Zusammenfassung der Testläufe; '' ohne. Übersprungene Tests sind weder bestanden noch rot und stehen für
/// sich.</summary>
function TestSummary(const ACounts: TRunCounts): string;
begin
  if ACounts.TestRuns = 0 then
  begin
    Exit('');
  end;
  if ACounts.TestsTotal = 0 then
  begin
    Exit(T(TId.TestsNoResult));
  end;
  if ACounts.TestsRed > 0 then
  begin
    Result := F(TId.TestsRed, [TAtlasStrings.Grouped(ACounts.TestsRed), TAtlasStrings.Grouped(ACounts.TestsTotal)]);
  end
  else
  begin
    Result := F(TId.TestsPassed, [TAtlasStrings.Grouped(ACounts.TestsPassed)]);
  end;
  Append(Result, ', ', Counted(ACounts.TestsTotal - ACounts.TestsPassed - ACounts.TestsRed, TId.CountSkipped,
    TId.CountSkipped));
end;

/// <summary>Wie lange AThen her ist: „gerade eben“, „vor 2 min“, „vor 3 h“.</summary>
function Age(AThen, ANow: TDateTime): string;
var
  mMinutes: Int64;
begin
  mMinutes := MilliSecondsBetween(ANow, AThen) div MSecsPerSec div SecsPerMin;
  if (ANow < AThen) or (mMinutes = 0) then
  begin
    Result := T(TId.AgeNow);
  end
  else if mMinutes < MinsPerHour then
  begin
    Result := F(TId.AgeMinutes, [Integer(mMinutes)]);
  end
  else
  begin
    Result := F(TId.AgeHours, [Integer(mMinutes div MinsPerHour)]);
  end;
end;

/// <summary>Geänderte Dateien des gebauten Stands: „3 geänderte Dateien (1 ungespeichert)“; '' ohne.</summary>
function ChangedText(const AState: TAtlasTwinRunState): string;
begin
  Result := Counted(AState.Changed, TId.StateChangedOne, TId.StateChangedMany);
  if (Result <> '') and (AState.Unsaved > 0) then
  begin
    Result := Result + ' (' + F(TId.StateUnsaved, [AState.Unsaved]) + ')';
  end;
end;

/// <summary>Gebauter Stand: Revision mit Änderungen, „gespeicherter Stand“ oder „noch nicht gebaut“; '' solange er
/// noch kopiert wird.</summary>
function BuiltState(const AState: TAtlasTwinRunState): string;
begin
  if AState.StartedAt = 0 then
  begin
    Exit(T(TId.StateNotBuilt));
  end;
  if AState.Phase in [TAtlasTwinPhase.Copying, TAtlasTwinPhase.CopyInUse] then
  begin
    Exit('');
  end;
  if AState.Revision = '' then
  begin
    Result := T(TId.StateSaved);
  end
  else if Length(AState.Revision) >= cHashLength then
  begin
    Result := F(TId.StateRevision, [Copy(AState.Revision, 1, cShortHash)]);
  end
  else
  begin
    Result := F(TId.StateRevision, [AState.Revision]);
  end;
  Append(Result, ' + ', ChangedText(AState));
end;

/// <summary>Wo gebaut wird: „MSBuild“ oder das Profil AProfile der zweiten IDE; '' solange es offen ist.</summary>
function WayText(AWay: TAtlasTwinWay; const AProfile: string): string;
begin
  case AWay of
    TAtlasTwinWay.Compiler: Result := T(TId.StateMsBuild);
    TAtlasTwinWay.SecondIde: Result := F(TId.StateProfile, [AProfile]);
  else
    Result := '';
  end;
end;

{ TAtlasTwinFormat }

class function TAtlasTwinFormat.Head(const AState: TAtlasTwinRunState; const AProfile: string): string;
begin
  if AState.Project = '' then
  begin
    Result := T(TId.NoProject);
  end
  else
  begin
    Result := ExtractFileName(AState.Project);
    Append(Result, cSeparator, BuiltState(AState));
  end;
  Append(Result, cSeparator, WayText(AState.Way, AProfile));
end;

class function TAtlasTwinFormat.Step(const AState: TAtlasTwinRunState): string;
var
  mTarget: string;
begin
  mTarget := AState.StepTarget;
  if mTarget = '' then
  begin
    // Ohne build.twin.targets gilt, was im Projekt eingestellt ist.
    mTarget := T(TId.StepActive);
  end;
  case AState.Phase of
    TAtlasTwinPhase.Copying: Result := T(TId.StepCopying);
    TAtlasTwinPhase.CopyInUse: Result := T(TId.StepCopyInUse);
    TAtlasTwinPhase.Waiting: Result := F(TId.StepWaiting, [AState.Target, AState.Targets, mTarget]);
    TAtlasTwinPhase.Target: Result := F(TId.StepTarget, [AState.Target, AState.Targets, mTarget]);
    TAtlasTwinPhase.Project:
      Result := F(TId.StepProject, [AState.Done + 1, AState.Total, AState.Step, mTarget]);
    TAtlasTwinPhase.Tests: Result := F(TId.StepTests, [AState.Step, mTarget]);
  else
    Result := '';
  end;
end;

class function TAtlasTwinFormat.Status(const AState: TAtlasTwinRunState; ANow: TDateTime): string;
var
  mCounts: TRunCounts;
  mId: TId;
begin
  if AState.StartedAt = 0 then
  begin
    Exit(T(TId.StatusNone));
  end;
  if AState.Phase <> TAtlasTwinPhase.Idle then
  begin
    Exit(F(TId.StatusRunning, [Clock(MilliSecondsBetween(ANow, AState.StartedAt))]) + cSeparator +
      T(TId.StatusFree));
  end;
  mId := TId.StatusBuilt;
  if AState.Cancelled then
  begin
    mId := TId.StatusCancelled;
  end;
  Result := F(mId, [FormatDateTime('hh:nn', AState.FinishedAt, TFormatSettings.Invariant), Age(AState.FinishedAt, ANow),
    Clock(MilliSecondsBetween(AState.FinishedAt, AState.StartedAt))]);
  mCounts := CountRows(AState.Rows);
  Append(Result, cSeparator, ProjectSummary(mCounts));
  Append(Result, cSeparator, TestSummary(mCounts));
end;

class function TAtlasTwinFormat.Field(const AState: TAtlasTwinRunState; ANow: TDateTime): string;
var
  mAge: string;
  mBad: Integer;
begin
  if AState.StartedAt = 0 then
  begin
    Exit('');
  end;
  if AState.Phase = TAtlasTwinPhase.Project then
  begin
    Exit(F(TId.FieldRunning, [AState.Done + 1, AState.Total, AState.Step]));
  end;
  if AState.Phase <> TAtlasTwinPhase.Idle then
  begin
    Exit(F(TId.FieldStep, [Step(AState)]));
  end;
  mAge := Age(AState.FinishedAt, ANow);
  mBad := CountRows(AState.Rows).Bad;
  if mBad > 0 then
  begin
    Result := F(TId.FieldBad, [mBad, mAge]);
  end
  else if (Length(AState.Rows) = 0) or AState.Cancelled or (AState.Error <> '') then
  begin
    Result := F(TId.FieldNoResult, [mAge]);
  end
  else
  begin
    Result := F(TId.FieldOk, [mAge]);
  end;
end;

class function TAtlasTwinFormat.FieldHint(const AState: TAtlasTwinRunState; ANow: TDateTime): string;
begin
  // Der Schritt endet mit „ …“, im Satz des Hinweises stört das.
  Result := Step(AState).TrimRight([' ', '…']);
  if Result = '' then
  begin
    Result := Status(AState, ANow);
  end;
  Result := F(TId.FieldHint, [Result]);
end;

class function TAtlasTwinFormat.Clock(AMs: Int64): string;
var
  mSeconds: Int64;
begin
  mSeconds := AMs div MSecsPerSec;
  if mSeconds < 0 then
  begin
    mSeconds := 0;
  end;
  if mSeconds >= SecsPerHour then
  begin
    Result := Format('%d:%.2d:%.2d', [mSeconds div SecsPerHour, mSeconds div SecsPerMin mod MinsPerHour,
      mSeconds mod SecsPerMin]);
  end
  else
  begin
    Result := Format('%d:%.2d', [mSeconds div SecsPerMin, mSeconds mod SecsPerMin]);
  end;
end;

class function TAtlasTwinFormat.ProjectCell(const ARow: TAtlasMatrixRow): string;
begin
  Result := TAtlasBuildProjects.Title(ARow.Combo.Project);
  if ARow.IsTestRun then
  begin
    Result := F(TId.TestsOf, [Result]);
  end;
end;

class function TAtlasTwinFormat.TargetCell(const ARow: TAtlasMatrixRow): string;
var
  mTarget: TAtlasTwinTarget;
begin
  mTarget.Platform := ARow.Combo.Platform;
  mTarget.Config := ARow.Combo.Config;
  Result := mTarget.Name;
end;

/// <summary>Ergebnis einer Zeile, die etwas gemessen hat: Tests, Fehler oder die drei Zahlen.</summary>
function CountsText(const ARow: TAtlasMatrixRow): string;
begin
  if ARow.IsTestRun then
  begin
    Result := F(TId.ResultTests, [TAtlasStrings.Grouped(ARow.TestsPassed), TAtlasStrings.Grouped(ARow.TestsTotal)]);
  end
  else if ARow.State = TAtlasMatrixState.Succeeded then
  begin
    Result := Format('%d/%d/%d', [ARow.Errors, ARow.Warnings, ARow.Hints]);
  end
  else
  begin
    Result := Counted(ARow.Errors, TId.CountErrorsOne, TId.CountErrorsMany);
  end;
end;

class function TAtlasTwinFormat.ResultCell(const ARow: TAtlasMatrixRow): string;
const
  cStates: array[Boolean, TAtlasMatrixState] of TId = (
    (TId.ResultPending, TId.ResultBuilding, TId.ResultFailed, TId.ResultFailed, TId.ResultNotBuilt,
      TId.ResultCancelled, TId.ResultSkipped),
    (TId.ResultPending, TId.ResultTesting, TId.ResultFailed, TId.ResultFailed, TId.ResultNoTests,
      TId.ResultCancelled, TId.ResultSkipped));
begin
  Result := '';
  if ARow.State in [TAtlasMatrixState.Succeeded, TAtlasMatrixState.Failed] then
  begin
    Result := CountsText(ARow);
  end;
  if Result = '' then
  begin
    Result := T(cStates[ARow.IsTestRun, ARow.State]);
  end;
end;

class function TAtlasTwinFormat.DurationCell(const ARow: TAtlasMatrixRow): string;
begin
  Result := '';
  if ARow.State in [TAtlasMatrixState.Succeeded, TAtlasMatrixState.Failed] then
  begin
    Result := Clock(ARow.DurationMs);
  end;
end;

class function TAtlasTwinFormat.DurationCell(const ARow: TAtlasMatrixRow; const AState: TAtlasTwinRunState;
  ANow: TDateTime): string;
begin
  Result := DurationCell(ARow);
  if ARow.State = TAtlasMatrixState.Building then
  begin
    Result := Clock(MilliSecondsBetween(ANow, AState.StepStartedAt));
  end;
end;

class function TAtlasTwinFormat.KindCell(const ARow: TAtlasMatrixRow; const AMessage: TAtlasCompilerMessage): string;
begin
  if ARow.IsTestRun then
  begin
    Exit(T(TId.KindTest));
  end;
  case AMessage.Severity of
    TAtlasCompilerSeverity.Error, TAtlasCompilerSeverity.Fatal: Result := T(TId.KindError);
    TAtlasCompilerSeverity.Warning: Result := T(TId.KindWarning);
  else
    Result := T(TId.KindHint);
  end;
end;

class function TAtlasTwinFormat.FileCell(const AMessage: TAtlasCompilerMessage): string;
begin
  // Der Server nennt Pfade auch mit „/“; ExtractFileName trennt unter Windows nur an „\“ und „:“.
  Result := ExtractFileName(AMessage.FileName.Replace('/', PathDelim));
end;

class function TAtlasTwinFormat.LineCell(const AMessage: TAtlasCompilerMessage): string;
begin
  Result := '';
  if AMessage.Line > 0 then
  begin
    Result := IntToStr(AMessage.Line);
  end;
end;

class function TAtlasTwinFormat.TextCell(const AMessage: TAtlasCompilerMessage): string;
begin
  Result := AMessage.Text;
  if (AMessage.Code <> '') and not Result.StartsWith(AMessage.Code) then
  begin
    Result := AMessage.Code + ' ' + Result;
  end;
end;

class function TAtlasTwinFormat.MessagesCaption(const ARow: TAtlasMatrixRow): string;
begin
  Result := F(TId.MessagesOf, [ProjectCell(ARow) + cSeparator + TargetCell(ARow)]);
end;

class function TAtlasTwinFormat.MessagesNote(const ARow: TAtlasMatrixRow): string;
var
  mId: TId;
begin
  case ARow.State of
    TAtlasMatrixState.Skipped:
      Result := F(TId.SkippedBecause, [TAtlasBuildProjects.Title(ARow.Combo.Project), ARow.Reason]);
    TAtlasMatrixState.NotBuilt:
      begin
        mId := TId.NotBuiltBecause;
        if ARow.IsTestRun then
        begin
          mId := TId.NoTestsBecause;
        end;
        Result := F(mId, [ARow.Reason]);
      end;
    TAtlasMatrixState.Succeeded, TAtlasMatrixState.Failed: Result := T(TId.NoMessages);
  else
    Result := T(TId.NoResultYet);
  end;
end;

/// <summary>Stelle der Meldung: „Datei(Zeile): “; '' ohne Datei.</summary>
function PlaceOf(const AMessage: TAtlasCompilerMessage): string;
begin
  Result := AMessage.FileName;
  if Result = '' then
  begin
    Exit;
  end;
  if AMessage.Line > 0 then
  begin
    Result := Result + '(' + IntToStr(AMessage.Line) + ')';
  end;
  Result := Result + ': ';
end;

class function TAtlasTwinFormat.CopyText(const ARow: TAtlasMatrixRow): string;
var
  mMessage: TAtlasCompilerMessage;
begin
  Result := '';
  for mMessage in TAtlasTwinView.Messages(ARow) do
  begin
    Result := Result + PlaceOf(mMessage) + KindCell(ARow, mMessage) + ': ' + TextCell(mMessage) + sLineBreak;
  end;
end;

end.
