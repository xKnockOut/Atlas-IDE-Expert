/// <summary>Logik des Fensters „Atlas-Lecks“ für das Hosting, umgesetzt mit den Internals des Features (#1875,
/// #3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Leaks;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Leaks,
  Atlas.Text.LeakReport.Contract;

type
  /// <summary>Setzt IAtlasDebugLeaksLogic um.</summary>
  TAtlasDebugLeaksLogic = class(TInterfacedObject, IAtlasDebugLeaksLogic)
  public
    /// <inheritdoc/>
    function LogFileOf(const AText: string): string;
    /// <inheritdoc/>
    function FromWindowTexts(const ATexts: TArray<string>; out ACapture: TAtlasLeakCapture): Boolean;
    /// <inheritdoc/>
    function FromLogFile(const AFileName, AText: string; AWritten, AStarted: TDateTime;
      out ACapture: TAtlasLeakCapture): Boolean;
    /// <inheritdoc/>
    function Choose(const ABox, ALog: TAtlasLeakCapture): TAtlasLeakCapture;
    /// <inheritdoc/>
    function Compare(const AReport: TLeakReport; const AHistory: TAtlasLeakHistory): TArray<TAtlasLeakEntry>;
    /// <inheritdoc/>
    function NextHistory(const AReport: TLeakReport; const AHistory: TAtlasLeakHistory): TAtlasLeakHistory;
    /// <inheritdoc/>
    function MarkKnown(const AHistory: TAtlasLeakHistory; const AName: string; AKnown: Boolean): TAtlasLeakHistory;
    /// <inheritdoc/>
    function HistoryFileName(const AFirst, ASecond: string): string;
    /// <inheritdoc/>
    function HistoryPath(const AProject, AFolder, AName: string): string;
    /// <inheritdoc/>
    function OpenOf(const ARow: TAtlasLeakRow): TAtlasLeakOpen;
    /// <inheritdoc/>
    function SiteOf(const ARow: TAtlasLeakRow): TLeakFrame;
    /// <inheritdoc/>
    function FileNamed(const AFiles: TArray<string>; const AFileName: string): string;
    /// <inheritdoc/>
    function Compared(const AHistory: TAtlasLeakHistory; ACompare: Boolean): TAtlasLeakHistory;
    /// <inheritdoc/>
    procedure ApplyKnown(var AEntries: TArray<TAtlasLeakEntry>; const AHistory: TAtlasLeakHistory);
    /// <inheritdoc/>
    function StatusWith(const AFirst, ASecond: string): string;
    /// <inheritdoc/>
    function CandidateArguments(const AFirst, ASecond: string): string;
    /// <inheritdoc/>
    function PlacesFromJson(const AJson: string): TArray<TAtlasLeakPlace>;
    /// <inheritdoc/>
    function Rows(const AEntries: TArray<TAtlasLeakEntry>; const APlaces: TArray<TAtlasLeakPlace>;
      const AGroups: TArray<TLeakGroup>; AHideKnown: Boolean): TArray<TAtlasLeakRow>;
    /// <inheritdoc/>
    function CanOpen(const ARow: TAtlasLeakRow): Boolean;
    /// <inheritdoc/>
    function WindowTexts(AProcessId: Cardinal): TArray<string>;
    /// <inheritdoc/>
    function ReadHistory(const AFileName: string): TAtlasLeakHistory;
    /// <inheritdoc/>
    procedure WriteHistory(const AFileName: string; const AHistory: TAtlasLeakHistory);
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  Atlas.IDE.Debugger.Debug.Internals.LeakWindows,
{$ENDIF}
  Atlas.IDE.Debugger.Debug.Internals.LeakCapture,
  Atlas.IDE.Debugger.Debug.Internals.LeakFlow,
  Atlas.IDE.Debugger.Debug.Internals.LeakHistory,
  Atlas.IDE.Debugger.Debug.Internals.LeakView;

{ TAtlasDebugLeaksLogic }

function TAtlasDebugLeaksLogic.LogFileOf(const AText: string): string;
begin
  Result := TAtlasLeakCaptures.LogFileOf(AText);
end;

function TAtlasDebugLeaksLogic.FromWindowTexts(const ATexts: TArray<string>; out ACapture: TAtlasLeakCapture): Boolean;
begin
  Result := TAtlasLeakCaptures.FromWindowTexts(ATexts, ACapture);
end;

function TAtlasDebugLeaksLogic.FromLogFile(const AFileName, AText: string; AWritten, AStarted: TDateTime;
  out ACapture: TAtlasLeakCapture): Boolean;
begin
  Result := TAtlasLeakCaptures.FromLogFile(AFileName, AText, AWritten, AStarted, ACapture);
end;

function TAtlasDebugLeaksLogic.Choose(const ABox, ALog: TAtlasLeakCapture): TAtlasLeakCapture;
begin
  Result := TAtlasLeakCaptures.Choose(ABox, ALog);
end;

function TAtlasDebugLeaksLogic.Compare(const AReport: TLeakReport;
  const AHistory: TAtlasLeakHistory): TArray<TAtlasLeakEntry>;
begin
  Result := TAtlasLeakCaptures.Compare(AReport, AHistory);
end;

function TAtlasDebugLeaksLogic.NextHistory(const AReport: TLeakReport;
  const AHistory: TAtlasLeakHistory): TAtlasLeakHistory;
begin
  Result := TAtlasLeakCaptures.NextHistory(AReport, AHistory);
end;

function TAtlasDebugLeaksLogic.MarkKnown(const AHistory: TAtlasLeakHistory; const AName: string;
  AKnown: Boolean): TAtlasLeakHistory;
begin
  Result := TAtlasLeakCaptures.MarkKnown(AHistory, AName, AKnown);
end;

function TAtlasDebugLeaksLogic.HistoryFileName(const AFirst, ASecond: string): string;
begin
  Result := TAtlasLeakCaptures.HistoryFileName(AFirst, ASecond);
end;

function TAtlasDebugLeaksLogic.HistoryPath(const AProject, AFolder, AName: string): string;
begin
  Result := TAtlasLeakFlow.HistoryPath(AProject, AFolder, AName);
end;

function TAtlasDebugLeaksLogic.OpenOf(const ARow: TAtlasLeakRow): TAtlasLeakOpen;
begin
  Result := TAtlasLeakFlow.OpenOf(ARow);
end;

function TAtlasDebugLeaksLogic.SiteOf(const ARow: TAtlasLeakRow): TLeakFrame;
begin
  Result := TAtlasLeakFlow.SiteOf(ARow);
end;

function TAtlasDebugLeaksLogic.FileNamed(const AFiles: TArray<string>; const AFileName: string): string;
begin
  Result := TAtlasLeakFlow.FileNamed(AFiles, AFileName);
end;

function TAtlasDebugLeaksLogic.Compared(const AHistory: TAtlasLeakHistory; ACompare: Boolean): TAtlasLeakHistory;
begin
  Result := TAtlasLeakFlow.Compared(AHistory, ACompare);
end;

procedure TAtlasDebugLeaksLogic.ApplyKnown(var AEntries: TArray<TAtlasLeakEntry>; const AHistory: TAtlasLeakHistory);
begin
  TAtlasLeakFlow.ApplyKnown(AEntries, AHistory);
end;

function TAtlasDebugLeaksLogic.StatusWith(const AFirst, ASecond: string): string;
begin
  Result := TAtlasLeakFlow.StatusWith(AFirst, ASecond);
end;

function TAtlasDebugLeaksLogic.CandidateArguments(const AFirst, ASecond: string): string;
begin
  Result := TAtlasLeakViews.CandidateArgumentsJson(AFirst, ASecond);
end;

function TAtlasDebugLeaksLogic.PlacesFromJson(const AJson: string): TArray<TAtlasLeakPlace>;
begin
  Result := TAtlasLeakViews.PlacesFromJson(AJson);
end;

function TAtlasDebugLeaksLogic.Rows(const AEntries: TArray<TAtlasLeakEntry>; const APlaces: TArray<TAtlasLeakPlace>;
  const AGroups: TArray<TLeakGroup>; AHideKnown: Boolean): TArray<TAtlasLeakRow>;
begin
  Result := TAtlasLeakViews.Rows(AEntries, APlaces, AGroups, AHideKnown);
end;

function TAtlasDebugLeaksLogic.CanOpen(const ARow: TAtlasLeakRow): Boolean;
begin
  Result := TAtlasLeakViews.CanOpen(ARow);
end;

function TAtlasDebugLeaksLogic.WindowTexts(AProcessId: Cardinal): TArray<string>;
begin
{$IFDEF MSWINDOWS}
  Result := TAtlasLeakWindows.Texts(AProcessId);
{$ELSE}
  Result := nil;
{$ENDIF}
end;

function TAtlasDebugLeaksLogic.ReadHistory(const AFileName: string): TAtlasLeakHistory;
begin
  Result := TAtlasLeakHistoryFile.Read(AFileName);
end;

procedure TAtlasDebugLeaksLogic.WriteHistory(const AFileName: string; const AHistory: TAtlasLeakHistory);
begin
  TAtlasLeakHistoryFile.Write(AFileName, AHistory);
end;

end.
