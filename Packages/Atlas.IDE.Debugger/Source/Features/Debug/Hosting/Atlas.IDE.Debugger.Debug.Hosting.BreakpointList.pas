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
/// - Löschen merkt sich Ort, alle Eigenschaften und Etiketten; „Rückgängig“ legt die
///   zuletzt gelöschten Haltepunkte wieder an, solange das Modul läuft.
/// - Zieht ein Haltepunkt um (TAtlasIdeBreakpoints.SetMoveHandler), ziehen
///   seine Etiketten mit.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointList;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointList,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointTags,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsFrame,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsWindow,
  Atlas.Text.PascalScan.MethodToggle,
  System.Generics.Collections,
  Vcl.ExtCtrls;

type
  TAtlasIdeDebugBreakpointList = class
  private
    FDebug: TAtlasDebugContext;
    FBreakpointCheck: TAtlasIdeBreakpointCheck;
    FBreakpointRules: TAtlasIdeBreakpointRules;
    FBreakpointSets: TAtlasIdeBreakpointSets;
    FBreakpointsWindow: TAtlasIdeDebugBreakpointsWindow;
  private type
    /// <summary>Gelöschter Haltepunkt für „Rückgängig“.</summary>
    TDeleted = record
      Project: string;
      FileName: string;
      Line: Integer;
      Props: TAtlasBreakpointProps;
      Tags: TArray<string>;
    end;
    /// <summary>Meldet Sitzung und Haltepunkte an das Fenster.</summary>
    TListener = class(TAtlasDebugListener, IAtlasIdeDebugBreakpointListener)
    private
      FOwner: TAtlasIdeDebugBreakpointList;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugBreakpointList);
      procedure DebugStarted; override;
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugEnded; override;
      /// <summary>Plant das Auffrischen des Fensters.</summary>
      procedure BreakpointsChanged;
    end;
    /// <summary>Takt zum Auffrischen; OnTimer braucht eine Methode.</summary>
    TTicker = class
    private
      FOwner: TAtlasIdeDebugBreakpointList;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugBreakpointList);
      /// <summary>Frischt das Fenster nach der Pause auf.</summary>
      procedure Tick(Sender: TObject);
    end;
  private
    FMessage: TProc<string>;
    FListener: IAtlasDebugListener;
    FHits: IAtlasBreakpointHits;
    FTags: IAtlasBreakpointTagStore;
    FTimer: TTimer;
    FTicker: TTicker;
    FUndo: TArray<TDeleted>;
    /// <summary>Etiketten des Haltepunkts in Zeile ALine (ab 1); leer, solange keine geladen sind.</summary>
    function TagsOf(const AProject, AFileName: string; ALine: Integer): TArray<string>;
    /// <summary>Schreibt die Etiketten in den Ordner des Benutzers.</summary>
    procedure SaveTags;
    /// <summary>Frischt das Fenster nach einer kurzen Pause auf; mehrere Änderungen ergeben einen Lauf.</summary>
    procedure ScheduleRefresh;
    /// <summary>Haltepunkt in AFileName umgezogen (Zeilen ab 0): Etiketten ziehen mit.</summary>
    procedure MoveTags(const AFileName: string; AFromLine, AToLine: Integer);
    /// <summary>Zeile des Fensters zu ABreakpoint mit Methode, Treffern, Etiketten, Satz, Regeln und Befund.</summary>
    function RowOf(const ABreakpoint: IOTASourceBreakpoint; APlaces: TDictionary<string, TArray<TAtlasMethodPlace>>;
      const AProblems: TAtlasBreakpointProblems): TAtlasBreakpointRow;
    /// <summary>Liest alle Quelltext-Haltepunkte der IDE als Zeilen.</summary>
    function ReadRows: TArray<TAtlasBreakpointRow>;
    /// <summary>Alle Etiketten des aktiven Projekts.</summary>
    function KnownTags: TArray<string>;
    /// <summary>Zeigt die Haltepunkte neu, wenn das Fenster offen ist.</summary>
    procedure Refresh;
    /// <summary>Schaltet die Haltepunkte zu ARows ein oder aus.</summary>
    procedure Toggle(const ARows: TArray<TAtlasBreakpointRow>; AEnable: Boolean);
    /// <summary>Merkt ABreakpoint mit seinen Eigenschaften für „Rückgängig“.</summary>
    function Remember(const ABreakpoint: IOTABreakpoint; const ARow: TAtlasBreakpointRow): TDeleted;
    /// <summary>Löscht die Haltepunkte zu ARows und merkt sie für „Rückgängig“.</summary>
    procedure DeleteRows(const ARows: TArray<TAtlasBreakpointRow>);
    /// <summary>Legt einen gelöschten Haltepunkt mit seinen Eigenschaften wieder an.</summary>
    procedure Restore(const AEntry: TDeleted);
    /// <summary>Nimmt das letzte Löschen zurück.</summary>
    procedure UndoDelete;
    /// <summary>Setzt (AAdd) oder entfernt ATag an den Haltepunkten zu ARows.</summary>
    procedure ChangeTag(const ARows: TArray<TAtlasBreakpointRow>; const ATag: string; AAdd: Boolean);
    /// <summary>Setzt die Trefferzähler auf null.</summary>
    procedure ResetHits;
    /// <summary>Verbindet die Ereignisse von AFrame mit diesem Teil.</summary>
    procedure WireFrame(AFrame: TAtlasDebugBreakpointsFrame);
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; ABreakpointCheck: TAtlasIdeBreakpointCheck;
      ABreakpointRules: TAtlasIdeBreakpointRules; ABreakpointSets: TAtlasIdeBreakpointSets;
      ABreakpointsWindow: TAtlasIdeDebugBreakpointsWindow);
    /// <summary>Fenster anmelden (Register), damit der Desktop es wiederherstellt.</summary>
    procedure Install(const AMessage: TProc<string>);
    /// <summary>Beendet das Fenster und vergisst die Meldungsausgabe.</summary>
    procedure Uninstall;
    /// <summary>Teil DebugBreakpointsWindow: Sitzung beobachten, Etiketten laden.</summary>
    procedure Start;
    /// <summary>Meldet den Empfänger ab und gibt die Zeitgeber frei.</summary>
    procedure Release;
    /// <summary>Ist das Haltepunktfenster gestartet?</summary>
    function Started: Boolean;
    /// <summary>Befehl „Haltepunkte (Atlas)“.</summary>
    procedure ShowWindow;
    /// <summary>Wendet die Einstellungen an; ist das Fenster abgeschaltet, wird es geschlossen.</summary>
    procedure ApplySettings;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    procedure ThemeChanged;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.Text.PathKeys,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointRules,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointCheckView,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointRulesView,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsTexts,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

const
  cRefreshMs = 150;
  cAtlasFolder = 'Atlas';
  cMoveHandler = 'BreakpointTags';

function TagFolder: string;
begin
  Result := TPath.Combine(TAppData.Local, cAtlasFolder);
end;

{ TAtlasIdeDebugBreakpointList }

constructor TAtlasIdeDebugBreakpointList.Create(ADebug: TAtlasDebugContext; ABreakpointCheck: TAtlasIdeBreakpointCheck;
  ABreakpointRules: TAtlasIdeBreakpointRules; ABreakpointSets: TAtlasIdeBreakpointSets;
  ABreakpointsWindow: TAtlasIdeDebugBreakpointsWindow);
begin
  inherited Create;
  FDebug := ADebug;
  FBreakpointCheck := ABreakpointCheck;
  FBreakpointRules := ABreakpointRules;
  FBreakpointSets := ABreakpointSets;
  FBreakpointsWindow := ABreakpointsWindow;
end;

function TAtlasIdeDebugBreakpointList.TagsOf(const AProject, AFileName: string; ALine: Integer): TArray<string>;
begin
  if FTags = nil then
  begin
    Exit(nil);
  end;
  Result := FTags.TagsOf(AProject, AFileName, ALine);
end;

procedure TAtlasIdeDebugBreakpointList.SaveTags;
begin
  if FTags <> nil then
  begin
    FTags.Save(TagFolder);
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

function Frame(ABreakpointsWindow: TAtlasIdeDebugBreakpointsWindow): TAtlasDebugBreakpointsFrame;
begin
  Result := ABreakpointsWindow.ExistingFrame;
end;

{ TAtlasIdeDebugBreakpointList }

procedure TAtlasIdeDebugBreakpointList.ScheduleRefresh;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
    FTimer.Enabled := True;
  end;
end;

procedure TAtlasIdeDebugBreakpointList.MoveTags(const AFileName: string; AFromLine, AToLine: Integer);
begin
  if (FTags <> nil) and FTags.Move(ProjectOf(AFileName), AFileName, AFromLine + 1, AToLine + 1) then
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
function RulesOf(ABreakpointRules: TAtlasIdeBreakpointRules; const AFileName: string; ALine: Integer): string;
var
  mRule: TAtlasBreakpointRule;
begin
  Result := '';
  if ABreakpointRules.RuleAt(AFileName, ALine - 1, mRule) and not mRule.IsEmpty then
  begin
    Result := TAtlasBreakpointTexts.RuleText(mRule,
      TAtlasBreakpointRuleDialog.TriggerText(TAtlasRuleTrigger.Create(mRule.TriggerFile, mRule.TriggerLine)));
  end;
end;

{ TAtlasIdeDebugBreakpointList }

function TAtlasIdeDebugBreakpointList.RowOf(const ABreakpoint: IOTASourceBreakpoint;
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
  if FHits <> nil then
  begin
    Result.Hits := FHits.Count(Result.FileName, Result.Line);
  end;
  Result.Tags := TagsOf(ProjectOf(Result.FileName), Result.FileName, Result.Line);
  // Satz (#586): Sätze des Projekts, in denen die Stelle steht.
  Result.SetName := string.Join(', ', FBreakpointSets.SetNamesAt(Result.FileName, Result.Line - 1));
  // Greift nicht (#577): Befund der letzten Prüfung.
  if ProblemAt(AProblems, Result.FileName, Result.Line, mProblem) then
  begin
    Result.NotEffective := True;
    Result.Reason := TAtlasBreakpointCheckDialog.ReasonText(mProblem);
  end;
  Result.Rules := RulesOf(FBreakpointRules, Result.FileName, Result.Line);
end;

function TAtlasIdeDebugBreakpointList.ReadRows: TArray<TAtlasBreakpointRow>;
var
  mServices: IOTADebuggerServices;
  mPlaces: TDictionary<string, TArray<TAtlasMethodPlace>>;
  mIndex: Integer;
  mBreakpoint: IOTASourceBreakpoint;
  mProblems: TAtlasBreakpointProblems;
begin
  Result := nil;
  mProblems := FBreakpointCheck.LastProblems;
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

function TAtlasIdeDebugBreakpointList.KnownTags: TArray<string>;
begin
  if FTags = nil then
  begin
    Exit(nil);
  end;
  Result := FTags.AllTags(TAtlasIdeFiles.ActiveProjectFile);
end;

procedure TAtlasIdeDebugBreakpointList.Refresh;
var
  mFrame: TAtlasDebugBreakpointsFrame;
begin
  mFrame := Frame(FBreakpointsWindow);
  if mFrame = nil then
  begin
    Exit;
  end;
  mFrame.SetRows(ReadRows, (FHits <> nil) and FHits.HasRun);
  mFrame.SetKnownTags(KnownTags);
  mFrame.SetUndoCount(Length(FUndo));
end;

{ Befehle }

procedure TAtlasIdeDebugBreakpointList.Toggle(const ARows: TArray<TAtlasBreakpointRow>; AEnable: Boolean);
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

function TAtlasIdeDebugBreakpointList.Remember(const ABreakpoint: IOTABreakpoint;
  const ARow: TAtlasBreakpointRow): TDeleted;
begin
  Result.Project := ProjectOf(ARow.FileName);
  Result.FileName := ARow.FileName;
  Result.Line := ARow.Line;
  Result.Props := TAtlasIdeBreakpoints.PropsOf(ABreakpoint);
  Result.Tags := TagsOf(Result.Project, ARow.FileName, ARow.Line);
end;

procedure TAtlasIdeDebugBreakpointList.DeleteRows(const ARows: TArray<TAtlasBreakpointRow>);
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
      if FTags <> nil then
      begin
        FTags.Forget(mEntry.Project, mEntry.FileName, mEntry.Line);
      end;
      mDeleted := mDeleted + [mEntry];
    end;
  end;
  if Length(mDeleted) > 0 then
  begin
    FUndo := mDeleted;
    SaveTags;
  end;
  Refresh;
end;

procedure TAtlasIdeDebugBreakpointList.Restore(const AEntry: TDeleted);
var
  mBreakpoint: IOTABreakpoint;
begin
  mBreakpoint := TAtlasIdeBreakpoints.Add(AEntry.FileName, AEntry.Line - 1);
  if mBreakpoint = nil then
  begin
    Exit;
  end;
  TAtlasIdeBreakpoints.ApplyProps(mBreakpoint, AEntry.Props);
  if FTags <> nil then
  begin
    FTags.SetTags(AEntry.Project, AEntry.FileName, AEntry.Line, AEntry.Tags);
  end;
end;

procedure TAtlasIdeDebugBreakpointList.UndoDelete;
var
  mEntry: TDeleted;
begin
  for mEntry in FUndo do
  begin
    Restore(mEntry);
  end;
  FUndo := nil;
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

{ TAtlasIdeDebugBreakpointList }

procedure TAtlasIdeDebugBreakpointList.ChangeTag(const ARows: TArray<TAtlasBreakpointRow>; const ATag: string;
  AAdd: Boolean);
var
  mRow: TAtlasBreakpointRow;
  mProject: string;
begin
  if FTags = nil then
  begin
    Exit;
  end;
  for mRow in ARows do
  begin
    mProject := ProjectOf(mRow.FileName);
    if AAdd then
    begin
      FTags.AddTag(mProject, mRow.FileName, mRow.Line, ATag);
    end
    else
    begin
      FTags.RemoveTag(mProject, mRow.FileName, mRow.Line, ATag);
    end;
  end;
  SaveTags;
  Refresh;
end;

procedure TAtlasIdeDebugBreakpointList.ResetHits;
begin
  if FHits <> nil then
  begin
    FHits.Reset;
  end;
  Refresh;
end;

procedure TAtlasIdeDebugBreakpointList.WireFrame(AFrame: TAtlasDebugBreakpointsFrame);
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

{ TAtlasIdeDebugBreakpointList.TListener }

constructor TAtlasIdeDebugBreakpointList.TListener.Create(AOwner: TAtlasIdeDebugBreakpointList);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugBreakpointList.TListener.DebugStarted;
begin
  if FOwner.FHits <> nil then
  begin
    FOwner.FHits.Start;
  end;
  FOwner.ScheduleRefresh;
end;

procedure TAtlasIdeDebugBreakpointList.TListener.DebugStopped(AStop: TAtlasDebugStop);
var
  mFileName: string;
  mLine: Integer;
begin
  if (AStop <> TAtlasDebugStop.Paused) or (FOwner.FHits = nil) then
  begin
    Exit;
  end;
  if TAtlasIdeBreakpoints.Position(TAtlasIdeDebugSession.StoppedThread, mFileName, mLine) and
    TAtlasIdeBreakpoints.Exists(mFileName, mLine) then
  begin
    FOwner.FHits.Hit(mFileName, mLine + 1);
    FOwner.ScheduleRefresh;
  end;
end;

procedure TAtlasIdeDebugBreakpointList.TListener.DebugEnded;
begin
  FOwner.ScheduleRefresh;
end;

procedure TAtlasIdeDebugBreakpointList.TListener.BreakpointsChanged;
begin
  FOwner.ScheduleRefresh;
end;

{ TAtlasIdeDebugBreakpointList.TTicker }

constructor TAtlasIdeDebugBreakpointList.TTicker.Create(AOwner: TAtlasIdeDebugBreakpointList);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugBreakpointList.TTicker.Tick(Sender: TObject);
begin
  FOwner.FTimer.Enabled := False;
  FOwner.Refresh;
end;

{ TAtlasIdeDebugBreakpointList }

procedure TAtlasIdeDebugBreakpointList.Install(const AMessage: TProc<string>);
begin
  FMessage := AMessage;
  FBreakpointsWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugBreakpointsFrame)
    begin
      WireFrame(AFrame);
    end;
  FBreakpointsWindow.Prepare;
end;

procedure TAtlasIdeDebugBreakpointList.Uninstall;
begin
  Release;
  FBreakpointsWindow.Release;
  FMessage := nil;
end;

procedure TAtlasIdeDebugBreakpointList.Start;
begin
  if FListener <> nil then
  begin
    Exit;
  end;
  FTags := FDebug.BreakpointLogic.BreakpointTags.Load(TagFolder);
  FHits := FDebug.BreakpointLogic.BreakpointTags.List.NewHits;
  FTicker := TTicker.Create(Self);
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cRefreshMs;
  FTimer.OnTimer := FTicker.Tick;
  FListener := TListener.Create(Self);
  FDebug.Breakpoints.SetMoveHandler(cMoveHandler, MoveTags);
  FDebug.Session.AddListener(FListener);
  FDebug.Session.Start;
  ScheduleRefresh;
end;

procedure TAtlasIdeDebugBreakpointList.Release;
begin
  if FListener <> nil then
  begin
    FDebug.Breakpoints.SetMoveHandler(cMoveHandler, nil);
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  FHits := nil;
  FTags := nil;
  FUndo := nil;
end;

function TAtlasIdeDebugBreakpointList.Started: Boolean;
begin
  Result := FListener <> nil;
end;

procedure TAtlasIdeDebugBreakpointList.ShowWindow;
begin
  if not Started then
  begin
    if Assigned(FMessage) then
    begin
      FMessage(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsOff));
    end;
    Exit;
  end;
  if FBreakpointsWindow.Show <> nil then
  begin
    Refresh;
  end;
end;

procedure TAtlasIdeDebugBreakpointList.ApplySettings;
begin
  if not TAtlasDebuggerSettings.Current.DebugBreakpointsWindow then
  begin
    FBreakpointsWindow.Hide;
  end;
end;

procedure TAtlasIdeDebugBreakpointList.ThemeChanged;
begin
  FBreakpointsWindow.ApplyTheme;
end;

end.
