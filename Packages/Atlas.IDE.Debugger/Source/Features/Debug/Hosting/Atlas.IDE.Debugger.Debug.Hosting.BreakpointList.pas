/// <summary>Haltepunktfenster in der IDE: Quelltext-Haltepunkte lesen, ergänzen und ins Fenster bringen.</summary>
/// <remarks>
/// Haltepunktfenster (#863), IDE-Seite: liest die Quelltext-Haltepunkte der IDE
/// (IOTADebuggerServices.SourceBkpts) in Zeilen (Atlas.IDE.Debugger.Debug.Contract.BreakpointList),
/// ergänzt Methode (Atlas.Text.PascalScan.MethodToggle über den Text aus Puffer oder
/// Platte), Trefferzahl dieser Sitzung und Etiketten
/// (Atlas.IDE.Debugger.Debug.Internals.BreakpointTags, persönlich unter %LOCALAPPDATA%\Atlas) und
/// führt die Befehle des Fensters aus.
/// - Änderungen der IDE (angelegt, gelöscht, geändert) meldet die Debug-Sitzung
///   über IAtlasIdeDebugBreakpointListener; gelesen wird danach gesammelt über
///   einen Zeitgeber, nicht im Notifier.
/// - Trefferzahl: Beginn einer Sitzung setzt auf 0; jeder Halt an einer Zeile
///   mit Quelltext-Haltepunkt zählt eins dazu.
/// - Löschen merkt sich Ort, Eigenschaften und Etiketten; „Rückgängig“ legt die
///   zuletzt gelöschten Haltepunkte wieder an, solange das Modul läuft.
/// - Zieht ein Haltepunkt um (TAtlasIdeBreakpoints.SetMoveHandler), ziehen
///   seine Etiketten mit.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointList;

interface

uses
  System.SysUtils;

type
  TAtlasIdeDebugBreakpointList = class
  public
    /// <summary>Fenster anmelden (Register), damit der Desktop es wiederherstellt.</summary>
    class procedure Install(const AMessage: TProc<string>); static;
    /// <summary>Beendet das Fenster und vergisst die Meldungsausgabe.</summary>
    class procedure Uninstall; static;
    /// <summary>Teil DebugBreakpointsWindow: Sitzung beobachten, Etiketten laden.</summary>
    class procedure Start; static;
    /// <summary>Meldet den Empfänger ab und gibt die Zeitgeber frei.</summary>
    class procedure Release; static;
    /// <summary>Ist das Haltepunktfenster gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Haltepunkte (Atlas)“.</summary>
    class procedure ShowWindow; static;
    /// <summary>Wendet die Einstellungen an; ist das Fenster abgeschaltet, wird es geschlossen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Text.AppData,
  Atlas.Text.PascalScan.MethodToggle,
  Atlas.Text.PathKeys,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointList,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointTags,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointCheckView,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointRulesView,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsWindow,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsFrame,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsTexts,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

const
  cRefreshMs = 150;
  cAtlasFolder = 'Atlas';
  cMoveHandler = 'BreakpointTags';

type
  /// <summary>Gelöschter Haltepunkt für „Rückgängig“.</summary>
  TDeleted = record
    Project: string;
    FileName: string;
    Line: Integer;
    Condition: string;
    PassCount: Integer;
    Group: string;
    Enabled: Boolean;
    Tags: TArray<string>;
  end;

  TListener = class(TAtlasDebugListener, IAtlasIdeDebugBreakpointListener)
  public
    procedure DebugStarted; override;
    procedure DebugStopped(AStop: TAtlasDebugStop); override;
    procedure DebugEnded; override;
    procedure BreakpointsChanged;
  end;

  TTicker = class
  public
    procedure Tick(Sender: TObject);
  end;

var
  GMessage: TProc<string>;
  GListener: IAtlasDebugListener;
  GHits: IAtlasBreakpointHits;
  GTags: IAtlasBreakpointTagStore;
  GTimer: TTimer;
  GTicker: TTicker;
  GUndo: TArray<TDeleted>;

function TagFolder: string;
begin
  Result := TPath.Combine(TAppData.Local, cAtlasFolder);
end;

function TagsOf(const AProject, AFileName: string; ALine: Integer): TArray<string>;
begin
  if GTags = nil then
  begin
    Exit(nil);
  end;
  Result := GTags.TagsOf(AProject, AFileName, ALine);
end;

procedure SaveTags;
begin
  if GTags <> nil then
  begin
    GTags.Save(TagFolder);
  end;
end;

function ProjectOf(const AFileName: string): string;
begin
  Result := TAtlasIdeFiles.ProjectOfFile(AFileName);
  if Result = '' then
  begin
    Result := TAtlasIdeFiles.ActiveProjectFile;
  end;
end;

function Frame: TAtlasDebugBreakpointsFrame;
begin
  Result := TAtlasIdeDebugBreakpointsWindow.ExistingFrame;
end;

procedure ScheduleRefresh;
begin
  if GTimer <> nil then
  begin
    GTimer.Enabled := False;
    GTimer.Enabled := True;
  end;
end;

/// <summary>Haltepunkt in AFileName umgezogen (Zeilen ab 0): Etiketten ziehen mit.</summary>
procedure MoveTags(const AFileName: string; AFromLine, AToLine: Integer);
begin
  if (GTags <> nil) and GTags.Move(ProjectOf(AFileName), AFileName, AFromLine + 1, AToLine + 1) then
  begin
    SaveTags;
  end;
  ScheduleRefresh;
end;

{ Lesen }

/// <summary>Methodenrümpfe je Datei, einmal je Auffrischen gelesen.</summary>
function MethodOf(APlaces: TDictionary<string, TArray<TAtlasMethodPlace>>; const AFileName: string;
  ALine: Integer): string;
var
  mPlaces: TArray<TAtlasMethodPlace>;
  mText: string;
  mPlace: TAtlasMethodPlace;
begin
  if not APlaces.TryGetValue(TPathKeys.KeyOf(AFileName), mPlaces) then
  begin
    mPlaces := nil;
    if TAtlasIdeFiles.SourceText(AFileName, mText) then
    begin
      mPlaces := TAtlasMethodToggle.Places(mText);
    end;
    APlaces.Add(TPathKeys.KeyOf(AFileName), mPlaces);
  end;
  Result := '';
  if TAtlasMethodToggle.BodyAt(mPlaces, ALine - 1, mPlace) then
  begin
    Result := mPlace.Name;
  end;
end;

/// <summary>Befund der letzten Prüfung (#577) für die Stelle (Zeile ab 1); False ohne Befund.</summary>
function ProblemAt(const AProblems: TAtlasBreakpointProblems; const AFileName: string; ALine: Integer;
  out AProblem: TAtlasBreakpointProblem): Boolean;
var
  mProblem: TAtlasBreakpointProblem;
  mFileName: string;
begin
  mFileName := AFileName.Replace('/', PathDelim);
  for mProblem in AProblems do
  begin
    if (mProblem.Line = ALine - 1) and TPathKeys.Same(mProblem.FileName, mFileName) then
    begin
      AProblem := mProblem;
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Regeln (#864) an der Stelle (Zeile ab 1) als Text; '' ohne.</summary>
function RulesOf(const AFileName: string; ALine: Integer): string;
var
  mRule: TAtlasBreakpointRule;
begin
  Result := '';
  if TAtlasIdeBreakpointRules.RuleAt(AFileName, ALine - 1, mRule) and not mRule.IsEmpty then
  begin
    Result := TAtlasBreakpointTexts.RuleText(mRule,
      TAtlasBreakpointRuleDialog.TriggerText(TAtlasRuleTrigger.Create(mRule.TriggerFile, mRule.TriggerLine)));
  end;
end;

function RowOf(const ABreakpoint: IOTASourceBreakpoint;
  APlaces: TDictionary<string, TArray<TAtlasMethodPlace>>;
  const AProblems: TAtlasBreakpointProblems): TAtlasBreakpointRow;
var
  mProblem: TAtlasBreakpointProblem;
begin
  Result := TAtlasBreakpointRow.Create(ABreakpoint.FileName, ABreakpoint.LineNumber);
  Result.Enabled := ABreakpoint.Enabled;
  Result.Condition := ABreakpoint.Expression;
  Result.PassCount := ABreakpoint.PassCount;
  Result.Group := ABreakpoint.GroupName;
  Result.Method := MethodOf(APlaces, Result.FileName, Result.Line);
  if GHits <> nil then
  begin
    Result.Hits := GHits.Count(Result.FileName, Result.Line);
  end;
  Result.Tags := TagsOf(ProjectOf(Result.FileName), Result.FileName, Result.Line);
  // Satz (#586): Sätze des Projekts, in denen die Stelle steht.
  Result.SetName := string.Join(', ', TAtlasIdeBreakpointSets.SetNamesAt(Result.FileName, Result.Line - 1));
  // Greift nicht (#577): Befund der letzten Prüfung.
  if ProblemAt(AProblems, Result.FileName, Result.Line, mProblem) then
  begin
    Result.NotEffective := True;
    Result.Reason := TAtlasBreakpointCheckDialog.ReasonText(mProblem);
  end;
  Result.Rules := RulesOf(Result.FileName, Result.Line);
end;

function ReadRows: TArray<TAtlasBreakpointRow>;
var
  mServices: IOTADebuggerServices;
  mPlaces: TDictionary<string, TArray<TAtlasMethodPlace>>;
  mIndex: Integer;
  mBreakpoint: IOTASourceBreakpoint;
  mProblems: TAtlasBreakpointProblems;
begin
  Result := nil;
  mProblems := TAtlasIdeBreakpointCheck.LastProblems;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  mPlaces := TDictionary<string, TArray<TAtlasMethodPlace>>.Create;
  try
    for mIndex := 0 to mServices.SourceBkptCount - 1 do
    begin
      mBreakpoint := mServices.SourceBkpts[mIndex];
      if mBreakpoint <> nil then
      begin
        Result := Result + [RowOf(mBreakpoint, mPlaces, mProblems)];
      end;
    end;
  finally
    mPlaces.Free;
  end;
end;

function KnownTags: TArray<string>;
begin
  if GTags = nil then
  begin
    Exit(nil);
  end;
  Result := GTags.AllTags(TAtlasIdeFiles.ActiveProjectFile);
end;

procedure Refresh;
var
  mFrame: TAtlasDebugBreakpointsFrame;
begin
  mFrame := Frame;
  if mFrame = nil then
  begin
    Exit;
  end;
  mFrame.SetRows(ReadRows, (GHits <> nil) and GHits.HasRun);
  mFrame.SetKnownTags(KnownTags);
  mFrame.SetUndoCount(Length(GUndo));
end;

{ Befehle }

procedure Toggle(const ARows: TArray<TAtlasBreakpointRow>; AEnable: Boolean);
var
  mRow: TAtlasBreakpointRow;
  mBreakpoint: IOTABreakpoint;
begin
  for mRow in ARows do
  begin
    mBreakpoint := TAtlasIdeBreakpoints.Find(mRow.FileName, mRow.Line - 1);
    if mBreakpoint <> nil then
    begin
      mBreakpoint.Enabled := AEnable;
    end;
  end;
  Refresh;
end;

function Remember(const ABreakpoint: IOTABreakpoint; const ARow: TAtlasBreakpointRow): TDeleted;
begin
  Result.Project := ProjectOf(ARow.FileName);
  Result.FileName := ARow.FileName;
  Result.Line := ARow.Line;
  Result.Condition := ABreakpoint.Expression;
  Result.PassCount := ABreakpoint.PassCount;
  Result.Group := ABreakpoint.GroupName;
  Result.Enabled := ABreakpoint.Enabled;
  Result.Tags := TagsOf(Result.Project, ARow.FileName, ARow.Line);
end;

procedure DeleteRows(const ARows: TArray<TAtlasBreakpointRow>);
var
  mServices: IOTADebuggerServices;
  mRow: TAtlasBreakpointRow;
  mBreakpoint: IOTABreakpoint;
  mDeleted: TArray<TDeleted>;
  mEntry: TDeleted;
begin
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  mDeleted := nil;
  for mRow in ARows do
  begin
    mBreakpoint := TAtlasIdeBreakpoints.Find(mRow.FileName, mRow.Line - 1);
    if mBreakpoint <> nil then
    begin
      mEntry := Remember(mBreakpoint, mRow);
      mServices.RemoveBreakpoint(mBreakpoint);
      if GTags <> nil then
      begin
        GTags.Forget(mEntry.Project, mEntry.FileName, mEntry.Line);
      end;
      mDeleted := mDeleted + [mEntry];
    end;
  end;
  if Length(mDeleted) > 0 then
  begin
    GUndo := mDeleted;
    SaveTags;
  end;
  Refresh;
end;

procedure Restore(const AEntry: TDeleted);
var
  mBreakpoint: IOTABreakpoint;
begin
  mBreakpoint := TAtlasIdeBreakpoints.Add(AEntry.FileName, AEntry.Line - 1);
  if mBreakpoint = nil then
  begin
    Exit;
  end;
  mBreakpoint.Expression := AEntry.Condition;
  mBreakpoint.PassCount := AEntry.PassCount;
  mBreakpoint.GroupName := AEntry.Group;
  mBreakpoint.Enabled := AEntry.Enabled;
  if GTags <> nil then
  begin
    GTags.SetTags(AEntry.Project, AEntry.FileName, AEntry.Line, AEntry.Tags);
  end;
end;

procedure UndoDelete;
var
  mEntry: TDeleted;
begin
  for mEntry in GUndo do
  begin
    Restore(mEntry);
  end;
  GUndo := nil;
  SaveTags;
  Refresh;
end;

procedure Open(const ARows: TArray<TAtlasBreakpointRow>);
begin
  if Length(ARows) > 0 then
  begin
    TAtlasIdeNavigation.GoToLocation(ARows[0].FileName, ARows[0].Line - 1, 0);
  end;
end;

procedure Properties(const ARows: TArray<TAtlasBreakpointRow>);
var
  mBreakpoint: IOTABreakpoint;
begin
  if Length(ARows) = 0 then
  begin
    Exit;
  end;
  mBreakpoint := TAtlasIdeBreakpoints.Find(ARows[0].FileName, ARows[0].Line - 1);
  if mBreakpoint <> nil then
  begin
    // Eigenschaften-Dialog der IDE; Änderungen meldet der Notifier.
    mBreakpoint.Edit(True);
  end;
end;

procedure ChangeTag(const ARows: TArray<TAtlasBreakpointRow>; const ATag: string; AAdd: Boolean);
var
  mRow: TAtlasBreakpointRow;
  mProject: string;
begin
  if GTags = nil then
  begin
    Exit;
  end;
  for mRow in ARows do
  begin
    mProject := ProjectOf(mRow.FileName);
    if AAdd then
    begin
      GTags.AddTag(mProject, mRow.FileName, mRow.Line, ATag);
    end
    else
    begin
      GTags.RemoveTag(mProject, mRow.FileName, mRow.Line, ATag);
    end;
  end;
  SaveTags;
  Refresh;
end;

procedure ResetHits;
begin
  if GHits <> nil then
  begin
    GHits.Reset;
  end;
  Refresh;
end;

procedure WireFrame(AFrame: TAtlasDebugBreakpointsFrame);
begin
  AFrame.Events.OnToggle := Toggle;
  AFrame.Events.OnDelete := DeleteRows;
  AFrame.Events.OnOpen := Open;
  AFrame.Events.OnProperties := Properties;
  AFrame.Events.OnTag := ChangeTag;
  AFrame.Events.OnUndo := UndoDelete;
  AFrame.Events.OnResetHits := ResetHits;
  Refresh;
end;

{ TListener }

procedure TListener.DebugStarted;
begin
  if GHits <> nil then
  begin
    GHits.Start;
  end;
  ScheduleRefresh;
end;

procedure TListener.DebugStopped(AStop: TAtlasDebugStop);
var
  mFileName: string;
  mLine: Integer;
begin
  if (AStop <> TAtlasDebugStop.Paused) or (GHits = nil) then
  begin
    Exit;
  end;
  if TAtlasIdeBreakpoints.Position(TAtlasIdeDebugSession.StoppedThread, mFileName, mLine) and
    TAtlasIdeBreakpoints.Exists(mFileName, mLine) then
  begin
    GHits.Hit(mFileName, mLine + 1);
    ScheduleRefresh;
  end;
end;

procedure TListener.DebugEnded;
begin
  ScheduleRefresh;
end;

procedure TListener.BreakpointsChanged;
begin
  ScheduleRefresh;
end;

{ TTicker }

procedure TTicker.Tick(Sender: TObject);
begin
  GTimer.Enabled := False;
  Refresh;
end;

{ TAtlasIdeDebugBreakpointList }

class procedure TAtlasIdeDebugBreakpointList.Install(const AMessage: TProc<string>);
begin
  GMessage := AMessage;
  TAtlasIdeDebugBreakpointsWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugBreakpointsFrame)
    begin
      WireFrame(AFrame);
    end;
  TAtlasIdeDebugBreakpointsWindow.Prepare;
end;

class procedure TAtlasIdeDebugBreakpointList.Uninstall;
begin
  Release;
  TAtlasIdeDebugBreakpointsWindow.Release;
  GMessage := nil;
end;

class procedure TAtlasIdeDebugBreakpointList.Start;
begin
  if GListener <> nil then
  begin
    Exit;
  end;
  GTags := TAtlasDebugBreakpointTagsSlot.Get.Load(TagFolder);
  GHits := TAtlasDebugBreakpointTagsSlot.Get.List.NewHits;
  GTicker := TTicker.Create;
  GTimer := TTimer.Create(nil);
  GTimer.Enabled := False;
  GTimer.Interval := cRefreshMs;
  GTimer.OnTimer := GTicker.Tick;
  GListener := TListener.Create;
  TAtlasIdeBreakpoints.SetMoveHandler(cMoveHandler, MoveTags);
  TAtlasIdeDebugSession.AddListener(GListener);
  TAtlasIdeDebugSession.Start;
  ScheduleRefresh;
end;

class procedure TAtlasIdeDebugBreakpointList.Release;
begin
  if GListener <> nil then
  begin
    TAtlasIdeBreakpoints.SetMoveHandler(cMoveHandler, nil);
    TAtlasIdeDebugSession.RemoveListener(GListener);
  end;
  GListener := nil;
  FreeAndNil(GTimer);
  FreeAndNil(GTicker);
  GHits := nil;
  GTags := nil;
  GUndo := nil;
end;

class function TAtlasIdeDebugBreakpointList.Started: Boolean;
begin
  Result := GListener <> nil;
end;

class procedure TAtlasIdeDebugBreakpointList.ShowWindow;
begin
  if not Started then
  begin
    if Assigned(GMessage) then
    begin
      GMessage(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsOff));
    end;
    Exit;
  end;
  if TAtlasIdeDebugBreakpointsWindow.Show <> nil then
  begin
    Refresh;
  end;
end;

class procedure TAtlasIdeDebugBreakpointList.ApplySettings;
begin
  if not TAtlasDebuggerSettings.Current.DebugBreakpointsWindow then
  begin
    TAtlasIdeDebugBreakpointsWindow.Hide;
  end;
end;

class procedure TAtlasIdeDebugBreakpointList.ThemeChanged;
begin
  TAtlasIdeDebugBreakpointsWindow.ApplyTheme;
end;

end.
