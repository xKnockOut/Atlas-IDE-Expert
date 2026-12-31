/// <summary>Logik des Fensters „Atlas-Lecks“ für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Fensters „Atlas-Lecks“ (#1875) für das Hosting (#3093): füllt TAtlasDebugLeaksLogic mit
/// Atlas.IDE.Debugger.Debug.Internals.LeakCapture, Atlas.IDE.Debugger.Debug.Internals.LeakFlow und Atlas.IDE.Debugger.Debug.Internals.LeakView
/// (Root).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Leaks;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Leaks;

/// <summary>Logik aus Root.</summary>
function LeaksLogic: TAtlasDebugLeaksLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseLeaksLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseLeaksLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.Text.LeakReport.Contract,
  Atlas.IDE.Debugger.Debug.Internals.LeakCapture,
  Atlas.IDE.Debugger.Debug.Internals.LeakFlow,
  Atlas.IDE.Debugger.Debug.Internals.LeakView;

procedure AddLeakCaptures(var ALogic: TAtlasDebugLeaksLogic);
begin
  ALogic.LogFileOf :=
    function(const AText: string): string
    begin
      Result := TAtlasLeakCaptures.LogFileOf(AText);
    end;
  ALogic.FromWindowTexts :=
    function(const ATexts: TArray<string>; out ACapture: TAtlasLeakCapture): Boolean
    begin
      Result := TAtlasLeakCaptures.FromWindowTexts(ATexts, ACapture);
    end;
  ALogic.FromLogFile :=
    function(const AFileName, AText: string; AWritten, AStarted: TDateTime;
      out ACapture: TAtlasLeakCapture): Boolean
    begin
      Result := TAtlasLeakCaptures.FromLogFile(AFileName, AText, AWritten, AStarted, ACapture);
    end;
  ALogic.Choose :=
    function(const ABox, ALog: TAtlasLeakCapture): TAtlasLeakCapture
    begin
      Result := TAtlasLeakCaptures.Choose(ABox, ALog);
    end;
  ALogic.Compare :=
    function(const AReport: TLeakReport; const AHistory: TAtlasLeakHistory): TArray<TAtlasLeakEntry>
    begin
      Result := TAtlasLeakCaptures.Compare(AReport, AHistory);
    end;
  ALogic.NextHistory :=
    function(const AReport: TLeakReport; const AHistory: TAtlasLeakHistory): TAtlasLeakHistory
    begin
      Result := TAtlasLeakCaptures.NextHistory(AReport, AHistory);
    end;
  ALogic.MarkKnown :=
    function(const AHistory: TAtlasLeakHistory; const AName: string; AKnown: Boolean): TAtlasLeakHistory
    begin
      Result := TAtlasLeakCaptures.MarkKnown(AHistory, AName, AKnown);
    end;
  ALogic.HistoryToText :=
    function(const AHistory: TAtlasLeakHistory): string
    begin
      Result := TAtlasLeakCaptures.HistoryToText(AHistory);
    end;
  ALogic.HistoryFromText :=
    function(const AText: string): TAtlasLeakHistory
    begin
      Result := TAtlasLeakCaptures.HistoryFromText(AText);
    end;
  ALogic.HistoryFileName :=
    function(const AFirst, ASecond: string): string
    begin
      Result := TAtlasLeakCaptures.HistoryFileName(AFirst, ASecond);
    end;
end;

procedure AddLeakFlow(var ALogic: TAtlasDebugLeaksLogic);
begin
  ALogic.HistoryPath :=
    function(const AProject, AFolder, AName: string): string
    begin
      Result := TAtlasLeakFlow.HistoryPath(AProject, AFolder, AName);
    end;
  ALogic.OpenOf :=
    function(const ARow: TAtlasLeakRow): TAtlasLeakOpen
    begin
      Result := TAtlasLeakFlow.OpenOf(ARow);
    end;
  ALogic.SiteOf :=
    function(const ARow: TAtlasLeakRow): TLeakFrame
    begin
      Result := TAtlasLeakFlow.SiteOf(ARow);
    end;
  ALogic.FileNamed :=
    function(const AFiles: TArray<string>; const AFileName: string): string
    begin
      Result := TAtlasLeakFlow.FileNamed(AFiles, AFileName);
    end;
  ALogic.Compared :=
    function(const AHistory: TAtlasLeakHistory; ACompare: Boolean): TAtlasLeakHistory
    begin
      Result := TAtlasLeakFlow.Compared(AHistory, ACompare);
    end;
  ALogic.ApplyKnown :=
    procedure(var AEntries: TArray<TAtlasLeakEntry>; const AHistory: TAtlasLeakHistory)
    begin
      TAtlasLeakFlow.ApplyKnown(AEntries, AHistory);
    end;
  ALogic.StatusWith :=
    function(const AFirst, ASecond: string): string
    begin
      Result := TAtlasLeakFlow.StatusWith(AFirst, ASecond);
    end;
end;

procedure AddLeakViews(var ALogic: TAtlasDebugLeaksLogic);
begin
  ALogic.CandidateArguments :=
    function(const AFirst, ASecond: string): string
    begin
      Result := TAtlasLeakViews.CandidateArgumentsJson(AFirst, ASecond);
    end;
  ALogic.PlacesFromJson :=
    function(const AJson: string): TArray<TAtlasLeakPlace>
    begin
      Result := TAtlasLeakViews.PlacesFromJson(AJson);
    end;
  ALogic.Rows :=
    function(const AEntries: TArray<TAtlasLeakEntry>; const APlaces: TArray<TAtlasLeakPlace>;
      const AGroups: TArray<TLeakGroup>; AHideKnown: Boolean): TArray<TAtlasLeakRow>
    begin
      Result := TAtlasLeakViews.Rows(AEntries, APlaces, AGroups, AHideKnown);
    end;
  ALogic.CanOpen :=
    function(const ARow: TAtlasLeakRow): Boolean
    begin
      Result := TAtlasLeakViews.CanOpen(ARow);
    end;
end;

function LeaksLogic: TAtlasDebugLeaksLogic;
begin
  Result := Default(TAtlasDebugLeaksLogic);
  AddLeakCaptures(Result);
  AddLeakFlow(Result);
  AddLeakViews(Result);
end;

procedure UseLeaksLogic;
begin
  TAtlasDebugLeaksSlot.Use(LeaksLogic);
end;

procedure ReleaseLeaksLogic;
begin
  TAtlasDebugLeaksSlot.Release;
end;

end.
