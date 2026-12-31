/// <summary>„Issue anlegen …“ zu einem Absturz- oder Leckbericht, Seite des Debuggers.</summary>
/// <remarks>
/// „Issue anlegen …“ zu einem Absturz- oder Leckbericht (#2643), Seite des Debuggers ohne VCL und Open Tools API:
/// Welche Stapel einen Eintrag bekommen und was der Tracker darüber erfährt (TAtlasIssueDraftSource). Titel und Text
/// baut der Tracker. Ohne Anbieter von IAtlasIssueDrafts (Modul Tracker nicht angemeldet) oder mit abgeschalteter
/// Einstellung gibt es keinen Eintrag:
/// - Absturz: der Thread der Exception, sonst der erste; ohne Stapel einer für den ganzen Bericht (Index -1).
/// - Lecks: jede Gruppe mit einer Erzeugungsstelle im Projekt, sonst die erste.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.RuntimeIssue;

interface

uses
  Atlas.Plugin.IssueDrafts.Contract,
  Atlas.IDE.Base.Foundation.IssueDrafts,
  Atlas.IDE.Debugger.Debug.Contract.RuntimeReport;

type
  TAtlasRuntimeIssues = class
  public
    /// <summary>Indizes der Stapel von AReport mit einem Eintrag; -1 steht für den Bericht ohne Stapel. Leer ohne
    /// Anbieter oder wenn er abgeschaltet ist.</summary>
    class function Stacks(const ADrafts: IAtlasIssueDrafts; const AReport: TAtlasRuntimeReport): TArray<Integer>;
      static;
    /// <summary>Angaben für den Tracker zum Stapel AStack; außerhalb der Liste ohne Rahmen.</summary>
    class function SourceOf(const AReport: TAtlasRuntimeReport; AStack: Integer;
      const ABuild: TAtlasRuntimeBuildState): TAtlasIssueDraftSource; static;
    /// <summary>Entwurf bei ADrafts öffnen; nichts ohne Anbieter oder wenn er abgeschaltet ist.</summary>
    class procedure Open(const ADrafts: IAtlasIssueDrafts; const AReport: TAtlasRuntimeReport; AStack: Integer;
      const ABuild: TAtlasRuntimeBuildState); static;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Stapel eines Absturzes mit Eintrag: der Thread der Exception, sonst der erste, ohne Stapel -1.</summary>
function CrashStack(const AReport: TAtlasRuntimeReport): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if Length(AReport.Stacks) > 0 then
  begin
    Result := 0;
  end;
  for mIndex := 0 to High(AReport.Stacks) do
  begin
    if AReport.Stacks[mIndex].Crashed then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Liegt die Erzeugungsstelle von AStack im Projekt? Sonst zeigt Site auf die erste Unit außerhalb der RTL,
/// etwa eine der VCL oder einer Komponente.</summary>
function HasOwnSite(const AStack: TAtlasRuntimeStack): Boolean;
begin
  Result := (AStack.Site >= 0) and (AStack.Site <= High(AStack.Frames)) and
    (AStack.Frames[AStack.Site].FileName <> '');
end;

/// <summary>Leckgruppen mit Eintrag: die mit einer Erzeugungsstelle im Projekt, sonst die erste.</summary>
function LeakStacks(const AReport: TAtlasRuntimeReport): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(AReport.Stacks) do
  begin
    if HasOwnSite(AReport.Stacks[mIndex]) then
    begin
      Result := Result + [mIndex];
    end;
  end;
  if (Result = nil) and (Length(AReport.Stacks) > 0) then
  begin
    Result := [0];
  end;
end;

/// <summary>Rahmen für den Tracker; eigener Code ist, was der Server einer Datei im Projekt zuordnet.</summary>
function FrameOf(const AFrame: TAtlasRuntimeFrame): TAtlasIssueDraftFrame;
begin
  Result := Default(TAtlasIssueDraftFrame);
  Result.Address := UInt64(StrToInt64Def(AFrame.Address, 0));
  Result.Module := AFrame.Module;
  Result.UnitName := AFrame.UnitName;
  Result.Routine := AFrame.Routine;
  Result.FileName := AFrame.FileName;
  Result.Line := AFrame.Line;
  Result.Own := AFrame.FileName <> '';
end;

{ TAtlasRuntimeIssues }

class function TAtlasRuntimeIssues.Stacks(const ADrafts: IAtlasIssueDrafts;
  const AReport: TAtlasRuntimeReport): TArray<Integer>;
begin
  Result := nil;
  if (ADrafts = nil) or not ADrafts.Enabled then
  begin
    Exit;
  end;
  if AReport.Kind = TAtlasRuntimeReportKind.Crash then
  begin
    Result := [CrashStack(AReport)];
  end
  else if AReport.Kind = TAtlasRuntimeReportKind.Leaks then
  begin
    Result := LeakStacks(AReport);
  end;
end;

class function TAtlasRuntimeIssues.SourceOf(const AReport: TAtlasRuntimeReport; AStack: Integer;
  const ABuild: TAtlasRuntimeBuildState): TAtlasIssueDraftSource;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasIssueDraftSource);
  Result.Project := ABuild.Project;
  Result.Platform := ABuild.Platform;
  Result.Branch := ABuild.Branch;
  Result.Commit := ABuild.Commit;
  Result.Dirty := ABuild.Dirty;
  Result.ExceptionClass := AReport.ExceptionClass;
  Result.ExceptionMessage := AReport.ExceptionMessage;
  if (AStack < 0) or (AStack > High(AReport.Stacks)) then
  begin
    Exit;
  end;
  if AReport.Kind = TAtlasRuntimeReportKind.Leaks then
  begin
    Result.LeakName := AReport.Stacks[AStack].Name;
    Result.LeakCount := AReport.Stacks[AStack].Count;
  end;
  SetLength(Result.Frames, Length(AReport.Stacks[AStack].Frames));
  for mIndex := 0 to High(Result.Frames) do
  begin
    Result.Frames[mIndex] := FrameOf(AReport.Stacks[AStack].Frames[mIndex]);
  end;
end;

class procedure TAtlasRuntimeIssues.Open(const ADrafts: IAtlasIssueDrafts; const AReport: TAtlasRuntimeReport;
  AStack: Integer; const ABuild: TAtlasRuntimeBuildState);
begin
  if (ADrafts <> nil) and ADrafts.Enabled then
  begin
    ADrafts.OpenBugDraft(SourceOf(AReport, AStack, ABuild));
  end;
end;

end.
