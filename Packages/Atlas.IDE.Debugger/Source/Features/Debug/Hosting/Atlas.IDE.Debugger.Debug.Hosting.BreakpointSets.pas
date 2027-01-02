/// <summary>Haltepunkt-Sätze in der IDE: speichern, wechseln, hinzufügen und löschen, auf Wunsch je Branch.</summary>
/// <remarks>
/// Haltepunkt-Sätze (#586) im Debugger der IDE:
/// - Befehle „Haltepunkte als Satz speichern …“, „Haltepunkt-Satz wechseln …“,
///   „… hinzufügen …“ und „… löschen …“ (Menü Atlas, Befehlspalette) für das
///   aktive Projekt; Sätze liegen in &lt;Projektordner&gt;/.atlas/breakpoints.
/// - Speichern nimmt alle Quelltext-Haltepunkte (an und aus) mit Anker an der
///   Methode und ihren Eigenschaften; Texte offener Dateien aus dem Editor.
/// - Wechseln legt fehlende Haltepunkte des Satzes an, schaltet seine ein bzw.
///   aus wie gespeichert und die Haltepunkte anderer Sätze aus (gelöscht wird
///   nichts); Hinzufügen tut dasselbe ohne Ausschalten. Haltepunkte ohne Satz
///   bleiben unberührt. Nicht mehr auffindbare meldet eine Zeile je
///   Haltepunkt in den Meldungen.
/// - debug.breakpointSetPerBranch: Ein Zeitgeber (10 s) fragt im Hintergrund,
///   ob die Arbeitskopie des aktiven Projekts den Branch gewechselt hat
///   (TAtlasVcsWatch, git bzw. svn nur nach geänderten Verwaltungsdateien);
///   gibt es einen Satz mit diesem Branch, wird er aktiv.
/// Ein Teil der Feature-Tabelle (Teil der Befehle des Debuggers); Release hält
/// den Zeitgeber an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointSets;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointSetsView,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeBreakpointSets = class
  private
    FDebug: TAtlasDebugContext;
  private const
    cPlacesMs = 3000;
  private
    FMessage: TAtlasMessageSink;
    FStarted: Boolean;
    FTimer: TObject;
    /// <summary>Hält FWatchHolder (TWatchHolder) am Leben, auch für einen laufenden Auftrag.</summary>
    FWatch: IInterface;
    FWatchHolder: TObject;
    FWatchFolder: string;
    FBusy: Boolean;
    FActiveName: string;
    FBranch: string;
    /// <summary>Stellen der Sätze für SetNamesAt; Aufbau siehe IAtlasBreakpointSetsLogic.FillPlaces.</summary>
    FPlaces: TStringList;
    FPlacesAt: UInt64;
    /// <summary>Unlesbare Satzdateien, die das Auffrischen der Stellen schon gemeldet hat.</summary>
    FReported: TStringList;
    /// <summary>Liest die Orte der Haltepunkte der Sätze im Projektordner neu.</summary>
    procedure ReadPlaces;
    /// <summary>Ordner des aktiven Projekts in AFolder; False ohne Projekt.</summary>
    class function ProjectFolder(out AFolder: string): Boolean; static;
    /// <summary>Sätze im Projektordner AFolder, nach Dateinamen sortiert; meldet unbrauchbare Dateien.</summary>
    function LoadSets(const AFolder: string; AOnlyNew: Boolean): TAtlasBreakpointSetList;
    /// <summary>Alle Quelltext-Haltepunkte mit Anker in AEntries; False ohne Haltepunkte.</summary>
    function Capture(out AEntries: TAtlasBreakpointSetEntries): Boolean;
    /// <summary>Wendet den Satz AIndex aus ASets an; AExclusive schaltet die Haltepunkte anderer Sätze
    /// aus.</summary>
    procedure Apply(const ASets: TAtlasBreakpointSetList; AIndex: Integer; AExclusive: Boolean;
      const APrefix: string);
    /// <summary>Name und Branch im Dialog erfragen; False bei Abbrechen oder unbrauchbarem Namen.</summary>
    function AskSet(const AFolder: string; var ASet: TAtlasBreakpointSet): Boolean;
    /// <summary>Satz in seine Datei schreiben; False mit Meldung.</summary>
    function WriteSet(const AFolder: string; const ASet: TAtlasBreakpointSet): Boolean;
    /// <summary>Lässt den Benutzer einen Satz für AMode wählen; False ohne Projekt, ohne Sätze oder bei
    /// Abbruch.</summary>
    function Choose(AMode: TAtlasBreakpointSetMode; out AFolder: string; out ASets: TAtlasBreakpointSetList;
      out AIndex: Integer): Boolean;
    /// <summary>Beobachtet den Branch in AFolder; derselbe Ordner behält seinen Beobachter.</summary>
    procedure WatchFolder(const AFolder: string);
    /// <summary>Zeitgeber: beobachtet den Branch des Projektordners, wenn Sätze je Branch eingeschaltet sind.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Neuer Branch ABranch: bei einem Wechsel (ASwitched) den Satz dieses Branches anwenden.</summary>
    procedure BranchArrived(const ABranch: string; ASwitched: Boolean);
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Teil starten: Zeitgeber für den Branch-Wechsel. AMessage schreibt eine Zeile in die
    /// Meldungsansicht.</summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Hält Zeitgeber und Beobachtung an und gibt alles frei.</summary>
    procedure Release;
    /// <summary>Sind die Haltepunkt-Sätze gestartet?</summary>
    function Started: Boolean;
    /// <summary>Befehl „Haltepunkte als Satz speichern …“.</summary>
    procedure SaveSet;
    /// <summary>Befehl „Haltepunkt-Satz wechseln …“.</summary>
    procedure SwitchSet;
    /// <summary>Befehl „Haltepunkt-Satz hinzufügen …“.</summary>
    procedure AddSet;
    /// <summary>Befehl „Haltepunkt-Satz löschen …“.</summary>
    procedure DeleteSet;
    /// <summary>Namen der Sätze des aktiven Projekts, in denen ein Haltepunkt an AFileName/ALine (ab 0) steht
    /// (für das Haltepunktfenster #863). Die Sätze werden höchstens alle cPlacesMs neu gelesen.</summary>
    function SetNamesAt(const AFileName: string; ALine: Integer): TArray<string>;
  end;

implementation

uses
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Switches,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsTexts,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.LifeMark;

const
  cTickMs = 10000;

type
  /// <summary>Hält die Branch-Beobachtung, solange ein Auftrag im Hintergrund läuft (auch nach Release).</summary>
  TWatchHolder = class(TInterfacedObject)
  private
    FDebug: TAtlasDebugContext;
    FWatch: TAtlasVcsWatch;
    FFolder: string;
  public
    constructor Create(ADebug: TAtlasDebugContext; const AFolder: string);
    destructor Destroy; override;
    property Watch: TAtlasVcsWatch read FWatch;
    property Folder: string read FFolder;
  end;

{ TWatchHolder }

constructor TWatchHolder.Create(ADebug: TAtlasDebugContext; const AFolder: string);
begin
  FDebug := ADebug;
  inherited Create;
  FFolder := AFolder;
  FWatch := TAtlasVcsWatch.Create(FDebug.Host.VcsFor(AFolder));
end;

destructor TWatchHolder.Destroy;
begin
  FWatch.Free;
  inherited;
end;

{ Haltepunkte der IDE }

/// <summary>Quelltext-Haltepunkte der IDE und ihre Lage für den Plan.</summary>
function SourceBreakpoints(out APlaces: TAtlasBreakpointPlaces): TArray<IOTABreakpoint>;
var
  mServices: IOTADebuggerServices;
  mIndex, mCount: Integer;
  mBreakpoint: IOTASourceBreakpoint;
begin
  Result := nil;
  APlaces := nil;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  SetLength(Result, mServices.SourceBkptCount);
  mCount := 0;
  for mIndex := 0 to mServices.SourceBkptCount - 1 do
  begin
    mBreakpoint := mServices.SourceBkpts[mIndex];
    if (mBreakpoint <> nil) and (mBreakpoint.FileName <> '') and (mBreakpoint.LineNumber > 0) then
    begin
      Result[mCount] := mBreakpoint;
      Inc(mCount);
      APlaces := APlaces + [TAtlasBreakpointPlace.Create(mBreakpoint.FileName, mBreakpoint.LineNumber - 1,
        mBreakpoint.Enabled)];
    end;
  end;
  SetLength(Result, mCount);
end;

function SourceTextFunc: TAtlasBreakpointTextFunc;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TAtlasIdeFiles.SourceText(AFileName, AText);
    end;
end;

{ TAtlasIdeBreakpointSets }

constructor TAtlasIdeBreakpointSets.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

procedure TAtlasIdeBreakpointSets.ReadPlaces;
var
  mFolder: string;
begin
  if FPlaces = nil then
  begin
    FPlaces := TStringList.Create;
  end;
  FPlaces.Clear;
  FPlacesAt := TThread.GetTickCount64;
  if ProjectFolder(mFolder) then
  begin
    FDebug.BreakpointLogic.BreakpointSets.FillPlaces(FPlaces, LoadSets(mFolder, True), SourceTextFunc());
  end;
end;

class function TAtlasIdeBreakpointSets.ProjectFolder(out AFolder: string): Boolean;
var
  mProject: string;
begin
  mProject := TAtlasIdeFiles.ActiveProjectFile;
  AFolder := ExtractFileDir(mProject);
  Result := AFolder <> '';
end;

function TAtlasIdeBreakpointSets.LoadSets(const AFolder: string; AOnlyNew: Boolean): TAtlasBreakpointSetList;
var
  mUnusable: TArray<string>;
  mName: string;
begin
  Result := FDebug.BreakpointLogic.BreakpointSets.NewStore(AFolder).Load(mUnusable);
  if AOnlyNew then
  begin
    if FReported = nil then
    begin
      FReported := TStringList.Create;
    end;
    mUnusable := FDebug.BreakpointLogic.BreakpointSets.NotYetReported(FReported, AFolder, mUnusable);
  end;
  for mName in mUnusable do
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointSetUnreadable, [mName]));
  end;
end;

function TAtlasIdeBreakpointSets.Capture(out AEntries: TAtlasBreakpointSetEntries): Boolean;
var
  mBreakpoints: TArray<IOTABreakpoint>;
  mPlaces: TAtlasBreakpointPlaces;
  mIndex: Integer;
  mText: string;
begin
  AEntries := nil;
  mBreakpoints := SourceBreakpoints(mPlaces);
  for mIndex := 0 to High(mBreakpoints) do
  begin
    if not TAtlasIdeFiles.SourceText(mPlaces[mIndex].FileName, mText) then
    begin
      mText := '';
    end;
    AEntries := AEntries + [FDebug.BreakpointLogic.BreakpointSets.Capture(mPlaces[mIndex].FileName, mText,
      mPlaces[mIndex].Line,
      TAtlasIdeBreakpoints.PropsOf(mBreakpoints[mIndex]))];
  end;
  Result := AEntries <> nil;
end;

function TAtlasIdeBreakpointSets.AskSet(const AFolder: string; var ASet: TAtlasBreakpointSet): Boolean;
var
  mChoice: TAtlasBreakpointSetChoice;
  mSets: TAtlasBreakpointSetList;
begin
  mSets := LoadSets(AFolder, False);
  Result := TAtlasBreakpointSetDialog.Execute(FDebug, TAtlasBreakpointSetMode.Save, mSets, FBranch, FActiveName,
    mChoice);
  if not Result then
  begin
    Exit;
  end;
  Result := FDebug.BreakpointLogic.BreakpointSets.ValidName(mChoice.Name);
  if not Result then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointSetInvalidName, [mChoice.Name]));
    Exit;
  end;
  ASet.Name := Trim(mChoice.Name);
  ASet.Branch := FDebug.BreakpointLogic.BreakpointSets.KeepBranch(mSets, ASet.Name, mChoice.Branch, FBranch);
end;

function TAtlasIdeBreakpointSets.WriteSet(const AFolder: string; const ASet: TAtlasBreakpointSet): Boolean;
var
  mError: string;
begin
  Result := FDebug.BreakpointLogic.BreakpointSets.NewStore(AFolder).Save(ASet, mError);
  if not Result then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointSetNotSaved, [ASet.Name, mError]));
  end;
end;

type
  /// <summary>Zähler beim Anwenden eines Satzes.</summary>
  TApplyCounts = record
    Created: Integer;
    Enabled: Integer;
    Disabled: Integer;
  end;

/// <summary>Aktion des Plans an den Haltepunkten der IDE ausführen (Fehlende meldet Apply).</summary>
procedure RunAction(const ABreakpoints: TArray<IOTABreakpoint>; const AAction: TAtlasBreakpointSetAction;
  var ACounts: TApplyCounts);
var
  mNew: IOTABreakpoint;
begin
  case AAction.Kind of
    TAtlasBreakpointSetActionKind.Enable:
      begin
        ABreakpoints[AAction.Index].Enabled := True;
        Inc(ACounts.Enabled);
      end;
    TAtlasBreakpointSetActionKind.Disable:
      begin
        ABreakpoints[AAction.Index].Enabled := False;
        Inc(ACounts.Disabled);
      end;
    TAtlasBreakpointSetActionKind.Create:
      begin
        mNew := TAtlasIdeBreakpoints.Add(AAction.Entry.FileName, AAction.Line);
        if mNew <> nil then
        begin
          TAtlasIdeBreakpoints.ApplyProps(mNew, AAction.Entry.Props);
          Inc(ACounts.Created);
        end;
      end;
  else
    // Missing meldet Apply mit dem Namen des Satzes.
  end;
end;

{ TAtlasIdeBreakpointSets }

procedure TAtlasIdeBreakpointSets.Apply(const ASets: TAtlasBreakpointSetList; AIndex: Integer;
  AExclusive: Boolean; const APrefix: string);
var
  mBreakpoints: TArray<IOTABreakpoint>;
  mPlaces: TAtlasBreakpointPlaces;
  mAction: TAtlasBreakpointSetAction;
  mCounts: TApplyCounts;
  mText: TAtlasBreakpointTextFunc;
begin
  mBreakpoints := SourceBreakpoints(mPlaces);
  mCounts := Default(TApplyCounts);
  mText := SourceTextFunc();
  for mAction in FDebug.BreakpointLogic.BreakpointSets.Plan(mPlaces,
    FDebug.BreakpointLogic.BreakpointSets.Resolve(ASets[AIndex].Entries, mText),
    FDebug.BreakpointLogic.BreakpointSets.Resolve(FDebug.BreakpointLogic.BreakpointSets.OthersOf(ASets, AIndex,
      AExclusive),
      mText), AExclusive) do
  begin
    if mAction.Kind = TAtlasBreakpointSetActionKind.Missing then
    begin
      FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointSetMissing, [ASets[AIndex].Name,
        ExtractFileName(mAction.Entry.FileName), mAction.Line + 1, mAction.Entry.Anchor.Method]));
    end
    else
    begin
      RunAction(mBreakpoints, mAction, mCounts);
    end;
  end;
  FActiveName := ASets[AIndex].Name;
  if AExclusive then
  begin
    FMessage.Say(APrefix + TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointSetSwitched,
      [ASets[AIndex].Name, mCounts.Created, mCounts.Enabled, mCounts.Disabled]));
  end
  else
  begin
    FMessage.Say(APrefix + TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointSetAdded, [ASets[AIndex].Name,
      mCounts.Created, mCounts.Enabled]));
  end;
end;

function TAtlasIdeBreakpointSets.Choose(AMode: TAtlasBreakpointSetMode; out AFolder: string;
  out ASets: TAtlasBreakpointSetList; out AIndex: Integer): Boolean;
var
  mChoice: TAtlasBreakpointSetChoice;
begin
  Result := False;
  AIndex := -1;
  ASets := nil;
  if not ProjectFolder(AFolder) then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointSetNoProject));
    Exit;
  end;
  ASets := LoadSets(AFolder, False);
  if ASets = nil then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointSetNone));
    Exit;
  end;
  if not TAtlasBreakpointSetDialog.Execute(FDebug, AMode, ASets, '', FActiveName, mChoice) then
  begin
    Exit;
  end;
  AIndex := FDebug.BreakpointLogic.BreakpointSets.IndexOfName(ASets, mChoice.Name);
  Result := AIndex >= 0;
end;

procedure TAtlasIdeBreakpointSets.WatchFolder(const AFolder: string);
var
  mHolder: TWatchHolder;
begin
  if (FWatch <> nil) and TPathKeys.Same(FWatchFolder, AFolder) then
  begin
    Exit;
  end;
  mHolder := TWatchHolder.Create(FDebug, AFolder);
  FWatch := mHolder;
  FWatchHolder := mHolder;
  FWatchFolder := AFolder;
end;

procedure TAtlasIdeBreakpointSets.Tick(Sender: TObject);
var
  mFolder: string;
  mHolder: TWatchHolder;
  mKeep: IInterface;
  mMark: IAtlasDebugLifeMark;
  mResult: TArray<TAtlasVcsSwitch>;
begin
  if FBusy or not FStarted or not TAtlasDebuggerSettings.Current.DebugBreakpointSetPerBranch or
    not ProjectFolder(mFolder) then
  begin
    Exit;
  end;
  WatchFolder(mFolder);
  mKeep := FWatch;
  mHolder := TWatchHolder(FWatchHolder);
  // Ergebnis in einem Array: Hintergrund und Hauptthread teilen es über die gefangene Variable.
  SetLength(mResult, 1);
  mResult[0] := TAtlasVcsSwitch.None;
  FBusy := True;
  mMark := FDebug.Mark;
  if not FDebug.Host.VcsRun(
    procedure
    begin
      mResult[0] := mHolder.Watch.Check;
    end,
    procedure
    begin
      // Base fragt das Modul nicht, ob es noch angemeldet ist.
      if not mMark.Alive or not FStarted or (FWatch <> mKeep) then
      begin
        Exit;
      end;
      FBusy := False;
      if mHolder.Watch.Known then
      begin
        BranchArrived(mHolder.Watch.Head.Branch, mResult[0] = TAtlasVcsSwitch.Branch);
      end;
    end) then
  begin
    FBusy := False;
  end;
end;

procedure TAtlasIdeBreakpointSets.BranchArrived(const ABranch: string; ASwitched: Boolean);
var
  mFolder: string;
  mSets: TAtlasBreakpointSetList;
  mIndex: Integer;
begin
  FBranch := ABranch;
  if not ASwitched or not TAtlasDebuggerSettings.Current.DebugBreakpointSetPerBranch or not ProjectFolder(mFolder) then
  begin
    Exit;
  end;
  mSets := LoadSets(mFolder, False);
  mIndex := FDebug.BreakpointLogic.BreakpointSets.ForBranch(mSets, ABranch);
  if mIndex >= 0 then
  begin
    Apply(mSets, mIndex, True, TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointSetBranchSwitched,
      [ABranch]));
  end;
end;

procedure TAtlasIdeBreakpointSets.Start(const AMessage: TProc<string>);
var
  mTimer: TTimer;
begin
  FMessage := TAtlasMessageSink.Create(AMessage);
  FStarted := True;
  mTimer := TTimer.Create(nil);
  mTimer.Interval := cTickMs;
  mTimer.OnTimer := Tick;
  FTimer := mTimer;
end;

procedure TAtlasIdeBreakpointSets.Release;
begin
  FStarted := False;
  FreeAndNil(FTimer);
  // Ein laufender Auftrag hält die Beobachtung selbst; sie endet mit ihm.
  FWatch := nil;
  FWatchHolder := nil;
  FWatchFolder := '';
  FBusy := False;
  FMessage.Clear;
  FreeAndNil(FPlaces);
  FreeAndNil(FReported);
end;

function TAtlasIdeBreakpointSets.Started: Boolean;
begin
  Result := FStarted;
end;

procedure TAtlasIdeBreakpointSets.SaveSet;
var
  mFolder: string;
  mSet: TAtlasBreakpointSet;
begin
  mSet := Default(TAtlasBreakpointSet);
  if not ProjectFolder(mFolder) then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointSetNoProject));
  end
  else if not Capture(mSet.Entries) then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointSetNoBreakpoints));
  end
  else if AskSet(mFolder, mSet) and WriteSet(mFolder, mSet) then
  begin
    FActiveName := mSet.Name;
    FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointSetSaved, [mSet.Name,
      Length(mSet.Entries)]));
  end;
end;

procedure TAtlasIdeBreakpointSets.SwitchSet;
var
  mFolder: string;
  mSets: TAtlasBreakpointSetList;
  mIndex: Integer;
begin
  if Choose(TAtlasBreakpointSetMode.Switch, mFolder, mSets, mIndex) then
  begin
    Apply(mSets, mIndex, True, '');
  end;
end;

procedure TAtlasIdeBreakpointSets.AddSet;
var
  mFolder: string;
  mSets: TAtlasBreakpointSetList;
  mIndex: Integer;
begin
  if Choose(TAtlasBreakpointSetMode.Add, mFolder, mSets, mIndex) then
  begin
    Apply(mSets, mIndex, False, '');
  end;
end;

procedure TAtlasIdeBreakpointSets.DeleteSet;
var
  mFolder: string;
  mSets: TAtlasBreakpointSetList;
  mIndex: Integer;
  mError: string;
begin
  if not Choose(TAtlasBreakpointSetMode.Delete, mFolder, mSets, mIndex) then
  begin
    Exit;
  end;
  if not FDebug.BreakpointLogic.BreakpointSets.NewStore(mFolder).Delete(mSets[mIndex], mError) then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointSetNotSaved, [mSets[mIndex].Name,
      mError]));
    Exit;
  end;
  if SameText(FActiveName, mSets[mIndex].Name) then
  begin
    FActiveName := '';
  end;
  FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointSetDeleted, [mSets[mIndex].Name]));
end;

function TAtlasIdeBreakpointSets.SetNamesAt(const AFileName: string; ALine: Integer): TArray<string>;
begin
  if FDebug.BreakpointLogic.BreakpointSets.PlacesStale(FPlaces <> nil, TThread.GetTickCount64, FPlacesAt,
    cPlacesMs) then
  begin
    ReadPlaces;
  end;
  Result := FDebug.BreakpointLogic.BreakpointSets.NamesAt(FPlaces, AFileName, ALine);
end;

end.
