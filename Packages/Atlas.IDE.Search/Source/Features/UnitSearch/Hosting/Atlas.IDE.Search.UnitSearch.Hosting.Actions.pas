/// <summary>Anfragen an den Server und Aktionen des Fensters „Units suchen“ in der IDE.</summary>
/// <remarks>
/// Fenster „Units suchen“ (#777, #786) in der IDE: die Anfragen an den Server
/// und die Aktionen des Fensters, ohne das Fenster selbst (das öffnet und
/// verdrahtet Atlas.IDE.Search.UnitSearch.Hosting.Commands).
/// - LoadEntries: Einträge über atlas.server.units, offene Module und zuletzt
///   geöffnete Dateien (#2288, Verlauf von „Schnell öffnen“) markiert.
///   Im Hintergrund: Die Liste dauert bei großen Projektgruppen Sekunden, und
///   der Hauptthread wartete so lange (Diagnose: Hänger bis 2,9 s beim Öffnen).
/// - Preview: Vorschau über atlas.server.unitPreview (Formularskizze und
///   „Verwendet von“ nach den Einstellungen).
/// - LoadUseInfo: „schon in uses“ und Kreise der Zielunit (atlas.useUnitInfo),
///   ebenfalls im Hintergrund.
/// - Run: Öffnen, Formular öffnen, In uses aufnehmen (atlas.server.addUses),
///   Testunits öffnen (atlas.server.testUnit), Im Projektmanager zeigen, Im
///   Explorer zeigen. UseUnits fügt in einen gewählten Abschnitt ein.
/// TAtlasIdeUnitSearch legt das Objekt mit den Diensten an; nach der Freigabe verfallen ausstehende Antworten.
/// Meldungen nur als Zeile in der Meldungsansicht, nie als Dialog.</remarks>
unit Atlas.IDE.Search.UnitSearch.Hosting.Actions;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.RecentFiles,
  Atlas.IDE.Search.UnitSearch.Contract,
  Atlas.IDE.Search.UnitSearch.Hosting.Data,
  Atlas.Plugin.Diagnostics.MainThread;

type
  /// <summary>Befehl im Hintergrund an den laufenden Server; ADone im Hauptthread mit dem Ergebnis als JSON ('' bei
  /// Fehler oder Zeitlimit), nur solange das Modul angemeldet ist. False = nicht gestartet.</summary>
  TAtlasUnitSearchCommandAsync = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;
  /// <summary>Textänderungen des Servers in die Puffer der IDE übernehmen (ein Rückgängig-Schritt).</summary>
  TAtlasUnitSearchApplyEdit = reference to function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
    const AAction: string): TAtlasWorkspaceEditResult;

  /// <summary>Dienste für „Units suchen“, von der Komposition gereicht.</summary>
  TAtlasUnitSearchServices = record
    /// <summary>Laufende Sitzung (Server bei Bedarf gestartet) oder nil.</summary>
    SessionOf: TFunc<TLspSession>;
    /// <summary>Zeile für die Meldungsansicht.</summary>
    Message: TProc<string>;
    /// <summary>Befehl im Hintergrund.</summary>
    RunAsync: TAtlasUnitSearchCommandAsync;
    ApplyEdit: TAtlasUnitSearchApplyEdit;
    Logic: IAtlasUnitSearchLogic;
    /// <summary>Verlauf zuletzt geöffneter Dateien (#2288); nil oder Ergebnis nil, wenn Base ihn nicht anbietet.
    /// </summary>
    Recent: TFunc<IAtlasRecentFiles>;
  end;

  /// <summary>Anfragen an den Server und Aktionen für „Units suchen“.</summary>
  TAtlasIdeUnitSearchActions = class(TAtlasAliveObject)
  private
    FServices: TAtlasUnitSearchServices;
    /// <summary>Zuletzt geöffnete Dateien, neueste zuerst; leer ohne Verlauf in Base (#2288).</summary>
    function RecentFiles: TArray<TAtlasRecentFile>;
    /// <summary>Antwort von atlas.server.units als Einträge; False ohne Antwort.</summary>
    function EntriesFromJson(const AJson, AActiveProject: string; out AEntries: TAtlasUnitEntries): Boolean;
    /// <summary>Rückruf für LoadEntries; eigene Routine, damit die anonyme Methode nur ihre Parameter
    /// festhält.</summary>
    function EntriesDone(const AActiveProject: string; const ADone: TProc<TAtlasUnitEntries>): TProc<string>;
    /// <summary>Argumente von atlas.server.unitPreview: Uri und die gewünschten Teile.</summary>
    function PreviewArguments(const AFileName: string): string;
    /// <summary>Rückruf für LoadUseInfo; ADone nur mit lesbarer Antwort.</summary>
    function UseInfoDone(const ADone: TProc<TAtlasUseUnitInfo>): TProc<string>;
    /// <summary>Testunit einer Unit über atlas.server.testUnit öffnen; False, wenn es nicht weitergehen soll (kein
    /// Server, Fehler).</summary>
    function OpenTestOf(ASession: TLspSession; const AEntry: TAtlasUnitEntry): Boolean;
    /// <summary>Öffnet die Testunits zu AEntries.</summary>
    procedure OpenTests(const AEntries: TArray<TAtlasUnitEntry>);
    /// <summary>atlas.server.addUses mit AArguments ausführen und als ein Rückgängig-Schritt anwenden.</summary>
    procedure RunAddUses(ASession: TLspSession; const AEntries: TArray<TAtlasUnitEntry>; const ATarget,
      AArguments: string);
    /// <summary>Sitzung für das Einfügen in ATarget, Puffer abgeglichen; nil mit Meldung.</summary>
    function AddUsesSession(const ATarget: string): TLspSession;
    /// <summary>Nimmt AEntries in die uses-Klausel von ATarget auf.</summary>
    procedure AddUses(const AEntries: TArray<TAtlasUnitEntry>; const ATarget: string);
    /// <summary>Öffnet die Formulare von AEntries im Designer.</summary>
    procedure OpenForms(const AEntries: TArray<TAtlasUnitEntry>);
    /// <summary>Nennt zu AEntries das Projekt und zeigt die Projektverwaltung.</summary>
    procedure ShowProjects(const AEntries: TArray<TAtlasUnitEntry>);
  public
    /// <summary>Anfragen und Aktionen über AServices.</summary>
    constructor Create(const AServices: TAtlasUnitSearchServices);
    /// <summary>Logik von „Units suchen“.</summary>
    function Logic: IAtlasUnitSearchLogic;
    /// <summary>Änderungen anwenden; ohne den Dienst ein Ergebnis mit Fehlertext.</summary>
    function ApplyEdit(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult;
    /// <summary>Sitzung des Servers; nil ohne Dienste.</summary>
    function Session: TLspSession;
    /// <summary>Gibt AText in der Meldungszeile aus.</summary>
    procedure Say(const AText: string);
    /// <summary>Aktion der IDE mit dem Namen AName ausführen; False ohne.</summary>
    class function RunNamedAction(const AName: string): Boolean; static;
    /// <summary>Datei, in deren uses „Unit verwenden“ und „In uses aufnehmen“ einfügen können.</summary>
    function UsesTarget(const AFileName: string): Boolean;
    /// <summary>AFileName aus dem Verlauf zuletzt geöffneter Dateien nehmen (#2288, auch in „Schnell öffnen“).
    /// </summary>
    procedure ForgetRecent(const AFileName: string);
    /// <summary>Einträge vom Server im Hintergrund; ADone im Hauptthread mit den Einträgen, offene Module
    /// markiert. Ohne Antwort kommt statt ADone eine Meldung. False = nicht gestartet.</summary>
    function LoadEntries(const AActiveProject: string; const ADone: TProc<TAtlasUnitEntries>): Boolean;
    /// <summary>Vorschau einer Unit; ohne Server oder Antwort nur der Dateiname.</summary>
    function Preview(const AEntry: TAtlasUnitEntry): TAtlasUnitPreview;
    /// <summary>„schon in uses“ und Kreise der Zielunit (#786) im Hintergrund; ADone im Hauptthread nur mit
    /// Antwort. False = nicht gestartet.</summary>
    function LoadUseInfo(ASession: TLspSession; const ATarget: string; const ADone: TProc<TAtlasUseUnitInfo>): Boolean;
    /// <summary>Aktion des Fensters für die gewählten Einträge; ATarget ist die Datei für „In uses aufnehmen“.
    /// </summary>
    procedure Run(AAction: TAtlasUnitSearchAction; const AEntries: TArray<TAtlasUnitEntry>; const ATarget: string);
    /// <summary>„Unit verwenden“: Einträge in den Abschnitt ASection von ATarget aufnehmen.</summary>
    procedure UseUnits(const AEntries: TArray<TAtlasUnitEntry>; const ATarget: string; ASection: TAtlasUseUnitSection);
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.JSON,
  Vcl.ActnList,
  ToolsAPI,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Editor.TestUnit,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Search.UnitSearch.Hosting.Settings,
  Atlas.IDE.Search.UnitSearch.Hosting.Texts,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Calls.Optional;

const
  // Plätze im Verlauf für den Gleichstand beim Tippen (#2288); die Gruppe „Zuletzt“ zeigt höchstens 50.
  cRecentLookup = 200;
  cUnitsCommand = 'atlas.server.units';
  cPreviewCommand = 'atlas.server.unitPreview';
  cAddUsesCommand = 'atlas.server.addUses';
  cTestUnitCommand = 'atlas.server.testUnit';
  // Die Liste kann bei großen Bibliotheken dauern; die Vorschau soll das Tippen nicht aufhalten.
  cUnitsTimeoutMs = 30000;
  cPreviewTimeoutMs = 5000;
  cCommandTimeoutMs = 30000;
  cProjectManagerActionName = 'ViewPrjMgrCommand';

function UriToPath(AUri: string): string;
begin
  Result := TLspSession.UriToPath(AUri);
end;

function OpenModules: TArray<string>;
var
  mServices: IOTAModuleServices;
  mIndex: Integer;
begin
  Result := nil;
  if Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    for mIndex := 0 to mServices.ModuleCount - 1 do
    begin
      Result := Result + [mServices.Modules[mIndex].FileName];
    end;
  end;
end;

function FormFileOf(const AFileName: string): string;
begin
  Result := ChangeFileExt(AFileName, '.dfm');
  if FileExists(Result) then
  begin
    Exit;
  end;
  Result := ChangeFileExt(AFileName, '.fmx');
  if not FileExists(Result) then
  begin
    Result := '';
  end;
end;

function ShowForm(const AFileName: string): Boolean;
var
  mModules: IOTAModuleServices;
  mModule: IOTAModule;
  mIndex: Integer;
  mFormEditor: IOTAFormEditor;
begin
  Result := False;
  if not TAtlasIdeNavigation.ShowFile(AFileName) or not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mModule := mModules.FindModule(AFileName);
  if mModule = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mModule.ModuleFileCount - 1 do
  begin
    if Supports(mModule.ModuleFileEditors[mIndex], IOTAFormEditor, mFormEditor) then
    begin
      mFormEditor.Show;
      Exit(True);
    end;
  end;
end;

/// <summary>Der Server braucht den Text des Puffers, nicht den der Platte.</summary>
procedure SyncBuffer(ASession: TLspSession; const AFileName: string);
var
  mModules: IOTAModuleServices;
  mModule: IOTAModule;
  mIndex: Integer;
  mEditor: IOTASourceEditor;
begin
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mModule := mModules.FindModule(AFileName);
  if mModule = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mModule.ModuleFileCount - 1 do
  begin
    if Supports(mModule.ModuleFileEditors[mIndex], IOTASourceEditor, mEditor) and (mEditor.EditViewCount > 0) then
    begin
      ASession.Sync(AFileName, TAtlasEditorBuffer.Text(mEditor.EditViews[0].Buffer));
      Exit;
    end;
  end;
end;

{ TAtlasIdeUnitSearchActions }

constructor TAtlasIdeUnitSearchActions.Create(const AServices: TAtlasUnitSearchServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TAtlasIdeUnitSearchActions.RecentFiles: TArray<TAtlasRecentFile>;
var
  mRecent: IAtlasRecentFiles;
begin
  Result := nil;
  mRecent := nil;
  if Assigned(FServices.Recent) then
  begin
    mRecent := FServices.Recent();
  end;
  if mRecent <> nil then
  begin
    Result := mRecent.Entries(cRecentLookup);
  end;
end;

function TAtlasIdeUnitSearchActions.Logic: IAtlasUnitSearchLogic;
begin
  Result := FServices.Logic;
end;

function TAtlasIdeUnitSearchActions.ApplyEdit(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
begin
  Result := Default(TAtlasWorkspaceEditResult);
  if not Assigned(FServices.ApplyEdit) then
  begin
    Result.Error := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchAddUses);
    Exit;
  end;
  Result := FServices.ApplyEdit(AEdit, APolicy, AAction);
end;

function TAtlasIdeUnitSearchActions.Session: TLspSession;
begin
  Result := nil;
  if Assigned(FServices.SessionOf) then
  begin
    Result := FServices.SessionOf();
  end;
end;

procedure TAtlasIdeUnitSearchActions.Say(const AText: string);
begin
  TAtlasCalls.Send(FServices.Message, AText);
end;

class function TAtlasIdeUnitSearchActions.RunNamedAction(const AName: string): Boolean;
var
  mServices: INTAServices;
  mIndex: Integer;
begin
  Result := False;
  if not Supports(BorlandIDEServices, INTAServices, mServices) or (mServices.ActionList = nil) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ActionList.ActionCount - 1 do
  begin
    if SameText(mServices.ActionList.Actions[mIndex].Name, AName) then
    begin
      Exit(mServices.ActionList.Actions[mIndex].Execute);
    end;
  end;
end;

function TAtlasIdeUnitSearchActions.UsesTarget(const AFileName: string): Boolean;
begin
  Result := (Logic <> nil) and Logic.UsesTarget(AFileName);
end;

procedure TAtlasIdeUnitSearchActions.ForgetRecent(const AFileName: string);
var
  mRecent: IAtlasRecentFiles;
begin
  mRecent := nil;
  if Assigned(FServices.Recent) then
  begin
    mRecent := FServices.Recent();
  end;
  if mRecent <> nil then
  begin
    mRecent.Remove(AFileName);
  end;
end;

function TAtlasIdeUnitSearchActions.EntriesFromJson(const AJson, AActiveProject: string;
  out AEntries: TAtlasUnitEntries): Boolean;
var
  mAnswer: TJSONValue;
begin
  AEntries := nil;
  mAnswer := nil;
  if AJson <> '' then
  begin
    mAnswer := TJSONObject.ParseJSONValue(AJson);
  end;
  if mAnswer = nil then
  begin
    Exit(False);
  end;
  try
    AEntries := Logic.EntriesFromJson(mAnswer, AActiveProject, UriToPath);
  finally
    mAnswer.Free;
  end;
  Logic.MarkOpen(AEntries, OpenModules);
  Logic.MarkRecent(AEntries, RecentFiles);
  Result := True;
end;

function TAtlasIdeUnitSearchActions.EntriesDone(const AActiveProject: string;
  const ADone: TProc<TAtlasUnitEntries>): TProc<string>;
var
  mActive: string;
  mDone: TProc<TAtlasUnitEntries>;
  mAlive: IAtlasRequestAlive;
begin
  mAlive := Alive;
  mActive := AActiveProject;
  mDone := ADone;
  Result :=
    procedure(AJson: string)
    var
      mEntries: TAtlasUnitEntries;
    begin
      if not mAlive.Alive then
      begin
        Exit;
      end;
      if EntriesFromJson(AJson, mActive, mEntries) then
      begin
        mDone(mEntries);
      end
      else
      begin
        Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [cUnitsCommand]));
      end;
    end;
end;

function TAtlasIdeUnitSearchActions.LoadEntries(const AActiveProject: string;
  const ADone: TProc<TAtlasUnitEntries>): Boolean;
begin
  Result := Assigned(FServices.RunAsync) and (Logic <> nil) and FServices.RunAsync(cUnitsCommand,
    Logic.UnitsArguments(TAtlasUnitSearchSettings.Current.UnitSearchFormCaptions), cUnitsTimeoutMs,
    EntriesDone(AActiveProject, ADone));
end;

function TAtlasIdeUnitSearchActions.PreviewArguments(const AFileName: string): string;
begin
  Result := Logic.PreviewArguments(TLspSession.PathToUri(AFileName),
    TAtlasUnitSearchSettings.Current.UnitSearchPreviewForm, TAtlasUnitSearchSettings.Current.UnitSearchPreviewUsedBy);
end;

function TAtlasIdeUnitSearchActions.Preview(const AEntry: TAtlasUnitEntry): TAtlasUnitPreview;
var
  mAnswer: TJSONValue;
  mLive: TLspSession;
begin
  Result := Default(TAtlasUnitPreview);
  Result.FileName := AEntry.FileName;
  Result.UsedBy := -1;
  mLive := Session;
  if mLive = nil then
  begin
    Exit;
  end;
  try
    mAnswer := mLive.RunCommand(cPreviewCommand, PreviewArguments(AEntry.FileName), cPreviewTimeoutMs);
  except
    on E: ELspClientError do
    begin
      Exit;
    end;
  end;
  try
    Result := Logic.PreviewFromJson(mAnswer, UriToPath);
  finally
    mAnswer.Free;
  end;
end;

function TAtlasIdeUnitSearchActions.UseInfoDone(const ADone: TProc<TAtlasUseUnitInfo>): TProc<string>;
var
  mDone: TProc<TAtlasUseUnitInfo>;
  mAlive: IAtlasRequestAlive;
begin
  mAlive := Alive;
  mDone := ADone;
  Result :=
    procedure(AJson: string)
    var
      mInfo: TAtlasUseUnitInfo;
    begin
      if not mAlive.Alive then
      begin
        Exit;
      end;
      mInfo := Default(TAtlasUseUnitInfo);
      if (AJson <> '') and Logic.UseUnit.ParseUseUnit(AJson, mInfo) then
      begin
        mDone(mInfo);
      end;
    end;
end;

function TAtlasIdeUnitSearchActions.LoadUseInfo(ASession: TLspSession; const ATarget: string;
  const ADone: TProc<TAtlasUseUnitInfo>): Boolean;
begin
  // Der Server braucht den Stand des Puffers; das Senden ist kurz und gehört in den Hauptthread.
  SyncBuffer(ASession, ATarget);
  Result := Assigned(FServices.RunAsync) and (Logic <> nil) and FServices.RunAsync(cAtlasUseUnitCommand,
    Logic.UseUnit.UseUnitArguments(TLspSession.PathToUri(ATarget)), cCommandTimeoutMs, UseInfoDone(ADone));
end;

function TAtlasIdeUnitSearchActions.OpenTestOf(ASession: TLspSession; const AEntry: TAtlasUnitEntry): Boolean;
var
  mValues: TJSONArray;
  mArguments: string;
  mAnswer: TJSONValue;
  mInfo: TAtlasTestUnitInfo;
begin
  mValues := TJSONArray.Create;
  try
    mValues.Add(TLspSession.PathToUri(AEntry.FileName));
    mValues.Add(0);
    mArguments := mValues.ToJSON;
  finally
    mValues.Free;
  end;
  try
    mAnswer := ASession.RunCommand(cTestUnitCommand, mArguments, cCommandTimeoutMs);
  except
    on E: ELspClientError do
    begin
      Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [E.Message]));
      Exit(False);
    end;
  end;
  try
    mInfo := TAtlasTestUnitInfo.FromJson(mAnswer, UriToPath);
  finally
    mAnswer.Free;
  end;
  if mInfo.CounterpartFile <> '' then
  begin
    TAtlasIdeNavigation.GoToLocation(mInfo.CounterpartFile, 0, 0);
  end
  else
  begin
    Say(TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchNoTests, [AEntry.Name]));
  end;
  Result := True;
end;

procedure TAtlasIdeUnitSearchActions.OpenTests(const AEntries: TArray<TAtlasUnitEntry>);
var
  mEntry: TAtlasUnitEntry;
  mLive: TLspSession;
begin
  for mEntry in AEntries do
  begin
    if mEntry.Kind = TAtlasUnitKind.Test then
    begin
      TAtlasIdeNavigation.GoToLocation(mEntry.FileName, 0, 0);
      Continue;
    end;
    mLive := Session;
    if (mLive = nil) or not OpenTestOf(mLive, mEntry) then
    begin
      Exit;
    end;
  end;
end;

procedure TAtlasIdeUnitSearchActions.RunAddUses(ASession: TLspSession; const AEntries: TArray<TAtlasUnitEntry>;
  const ATarget, AArguments: string);
var
  mAnswer, mEditValue, mAddedValue: TJSONValue;
  mEdit: TLspWorkspaceEdit;
  mOutcome: TAtlasWorkspaceEditResult;
  mAdded: Integer;
begin
  try
    mAnswer := ASession.RunCommand(cAddUsesCommand, AArguments, cCommandTimeoutMs);
  except
    on E: ELspClientError do
    begin
      Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [E.Message]));
      Exit;
    end;
  end;
  mAdded := 0;
  try
    mEdit := Default(TLspWorkspaceEdit);
    if mAnswer is TJSONObject then
    begin
      mEditValue := TJSONObject(mAnswer).GetValue('edit');
      mEdit := TLspWorkspaceEditReader.FromJson(mEditValue);
      mAddedValue := TJSONObject(mAnswer).GetValue('added');
      if mAddedValue is TJSONArray then
      begin
        mAdded := TJSONArray(mAddedValue).Count;
      end;
    end;
  finally
    mAnswer.Free;
  end;
  if mEdit.IsEmpty then
  begin
    Say(TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchUsesAdded, [0, ExtractFileName(ATarget)]));
    Exit;
  end;
  mOutcome := ApplyEdit(mEdit, TAtlasUnopenedPolicies.FromSetting(TAtlasSettings.Current.OpenForEdits),
    TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchAddUses) + ': ' + Logic.UnitList(AEntries));
  if mOutcome.Error <> '' then
  begin
    Say(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mOutcome.Error]));
  end
  else
  begin
    Say(TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchUsesAdded, [mAdded, ExtractFileName(ATarget)]));
  end;
end;

function TAtlasIdeUnitSearchActions.AddUsesSession(const ATarget: string): TLspSession;
begin
  Result := nil;
  if not UsesTarget(ATarget) then
  begin
    Say(TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchUsesNone));
    Exit;
  end;
  Result := Session;
  if Result = nil then
  begin
    Say(TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchNoServer));
    Exit;
  end;
  SyncBuffer(Result, ATarget);
end;

procedure TAtlasIdeUnitSearchActions.AddUses(const AEntries: TArray<TAtlasUnitEntry>; const ATarget: string);
var
  mLive: TLspSession;
  mLogic: IAtlasUnitSearchLogic;
begin
  mLive := AddUsesSession(ATarget);
  if mLive = nil then
  begin
    Exit;
  end;
  mLogic := Logic;
  RunAddUses(mLive, AEntries, ATarget, mLogic.AddUsesArguments(TLspSession.PathToUri(ATarget),
    mLogic.UsesNames(AEntries)));
end;

procedure TAtlasIdeUnitSearchActions.UseUnits(const AEntries: TArray<TAtlasUnitEntry>; const ATarget: string;
  ASection: TAtlasUseUnitSection);
var
  mLive: TLspSession;
begin
  if Length(AEntries) = 0 then
  begin
    Say(TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UseUnitNothing));
    Exit;
  end;
  mLive := AddUsesSession(ATarget);
  if mLive <> nil then
  begin
    RunAddUses(mLive, AEntries, ATarget, Logic.UseUnit.UseUnitAddUsesArguments(TLspSession.PathToUri(ATarget),
      Logic.UsesNames(AEntries), ASection));
  end;
end;

procedure TAtlasIdeUnitSearchActions.OpenForms(const AEntries: TArray<TAtlasUnitEntry>);
var
  mEntry: TAtlasUnitEntry;
begin
  for mEntry in AEntries do
  begin
    if (FormFileOf(mEntry.FileName) = '') or not ShowForm(mEntry.FileName) then
    begin
      Say(TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchNoForm, [mEntry.Name]));
    end;
  end;
end;

procedure TAtlasIdeUnitSearchActions.ShowProjects(const AEntries: TArray<TAtlasUnitEntry>);
var
  mEntry: TAtlasUnitEntry;
  mProject: string;
begin
  // Die Open Tools API wählt keinen Knoten im Projektmanager aus: öffnen und das Projekt nennen.
  TAtlasIdeUnitSearchActions.RunNamedAction(cProjectManagerActionName);
  for mEntry in AEntries do
  begin
    mProject := string.Join(', ', mEntry.Projects);
    if mProject = '' then
    begin
      mProject := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchNoProject);
    end;
    Say(TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchProjectOf, [mEntry.Name, mProject]));
  end;
end;

procedure TAtlasIdeUnitSearchActions.Run(AAction: TAtlasUnitSearchAction; const AEntries: TArray<TAtlasUnitEntry>;
  const ATarget: string);
var
  mEntry: TAtlasUnitEntry;
begin
  if Length(AEntries) = 0 then
  begin
    Exit;
  end;
  case AAction of
    TAtlasUnitSearchAction.Open:
      for mEntry in AEntries do
      begin
        TAtlasIdeNavigation.GoToLocation(mEntry.FileName, 0, 0);
      end;
    TAtlasUnitSearchAction.OpenForm:
      OpenForms(AEntries);
    TAtlasUnitSearchAction.AddUses:
      AddUses(AEntries, ATarget);
    TAtlasUnitSearchAction.OpenTests:
      OpenTests(AEntries);
    TAtlasUnitSearchAction.ShowProject:
      ShowProjects(AEntries);
    TAtlasUnitSearchAction.ShowExplorer:
      ShellExecute(0, 'open', 'explorer.exe', PChar('/select,"' + AEntries[0].FileName + '"'), nil, SW_SHOWNORMAL);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

end.
