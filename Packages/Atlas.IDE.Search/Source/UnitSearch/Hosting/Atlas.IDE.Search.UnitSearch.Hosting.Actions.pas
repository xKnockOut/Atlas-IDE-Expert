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
  Atlas.IDE.Search.UnitSearch.Hosting.Data;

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

  TAtlasIdeUnitSearchActions = class
  private class var
    FServices: TAtlasUnitSearchServices;
  public
    /// <summary>Übernimmt die Dienste der Komposition.</summary>
    class procedure Install(const AServices: TAtlasUnitSearchServices); static;
    /// <summary>Vergisst die Dienste.</summary>
    class procedure Uninstall; static;
    /// <summary>Logik von „Units suchen“; nil ohne Install.</summary>
    class function Logic: IAtlasUnitSearchLogic; static;
    /// <summary>Änderungen anwenden; ohne Install ein Ergebnis mit Fehlertext.</summary>
    class function ApplyEdit(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult; static;
    /// <summary>Sitzung des Servers; nil ohne Dienste.</summary>
    class function Session: TLspSession; static;
    /// <summary>Gibt AText in der Meldungszeile aus.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Aktion der IDE mit dem Namen AName ausführen; False ohne.</summary>
    class function RunNamedAction(const AName: string): Boolean; static;
    /// <summary>Datei, in deren uses „Unit verwenden“ und „In uses aufnehmen“ einfügen können.</summary>
    class function UsesTarget(const AFileName: string): Boolean; static;
    /// <summary>AFileName aus dem Verlauf zuletzt geöffneter Dateien nehmen (#2288, auch in „Schnell öffnen“).
    /// </summary>
    class procedure ForgetRecent(const AFileName: string); static;
    /// <summary>Einträge vom Server im Hintergrund; ADone im Hauptthread mit den Einträgen, offene Module
    /// markiert. Ohne Antwort kommt statt ADone eine Meldung. False = nicht gestartet.</summary>
    class function LoadEntries(const AActiveProject: string; const ADone: TProc<TAtlasUnitEntries>): Boolean; static;
    /// <summary>Vorschau einer Unit; ohne Server oder Antwort nur der Dateiname.</summary>
    class function Preview(const AEntry: TAtlasUnitEntry): TAtlasUnitPreview; static;
    /// <summary>„schon in uses“ und Kreise der Zielunit (#786) im Hintergrund; ADone im Hauptthread nur mit
    /// Antwort. False = nicht gestartet.</summary>
    class function LoadUseInfo(ALive: TLspSession; const ATarget: string;
      const ADone: TProc<TAtlasUseUnitInfo>): Boolean; static;
    /// <summary>Aktion des Fensters für die gewählten Einträge; ATarget ist die Datei für „In uses aufnehmen“.
    /// </summary>
    class procedure Run(AAction: TAtlasUnitSearchAction; const AEntries: TArray<TAtlasUnitEntry>;
      const ATarget: string); static;
    /// <summary>„Unit verwenden“: Einträge in den Abschnitt ASection von ATarget aufnehmen.</summary>
    class procedure UseUnits(const AEntries: TArray<TAtlasUnitEntry>; const ATarget: string;
      ASection: TAtlasUseUnitSection); static;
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

/// <summary>Zuletzt geöffnete Dateien, neueste zuerst; leer ohne Verlauf in Base (#2288).</summary>
function RecentFiles: TArray<TAtlasRecentFile>;
var
  mRecent: IAtlasRecentFiles;
begin
  Result := nil;
  mRecent := nil;
  if Assigned(TAtlasIdeUnitSearchActions.FServices.Recent) then
  begin
    mRecent := TAtlasIdeUnitSearchActions.FServices.Recent();
  end;
  if mRecent <> nil then
  begin
    Result := mRecent.Entries(cRecentLookup);
  end;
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
procedure SyncBuffer(ALive: TLspSession; const AFileName: string);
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
      ALive.Sync(AFileName, TAtlasEditorBuffer.Text(mEditor.EditViews[0].Buffer));
      Exit;
    end;
  end;
end;

{ TAtlasIdeUnitSearchActions }

class procedure TAtlasIdeUnitSearchActions.Install(const AServices: TAtlasUnitSearchServices);
begin
  FServices := AServices;
end;

class procedure TAtlasIdeUnitSearchActions.Uninstall;
begin
  FServices := Default(TAtlasUnitSearchServices);
end;

class function TAtlasIdeUnitSearchActions.Logic: IAtlasUnitSearchLogic;
begin
  Result := FServices.Logic;
end;

class function TAtlasIdeUnitSearchActions.ApplyEdit(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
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

class function TAtlasIdeUnitSearchActions.Session: TLspSession;
begin
  Result := nil;
  if Assigned(FServices.SessionOf) then
  begin
    Result := FServices.SessionOf();
  end;
end;

class procedure TAtlasIdeUnitSearchActions.Say(const AText: string);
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

class function TAtlasIdeUnitSearchActions.UsesTarget(const AFileName: string): Boolean;
begin
  Result := (Logic <> nil) and Logic.UsesTarget(AFileName);
end;

class procedure TAtlasIdeUnitSearchActions.ForgetRecent(const AFileName: string);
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

/// <summary>Antwort von atlas.server.units als Einträge; False ohne Antwort.</summary>
function EntriesFromJson(const AJson, AActiveProject: string; out AEntries: TAtlasUnitEntries): Boolean;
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
    AEntries := TAtlasIdeUnitSearchActions.Logic.EntriesFromJson(mAnswer, AActiveProject, UriToPath);
  finally
    mAnswer.Free;
  end;
  TAtlasIdeUnitSearchActions.Logic.MarkOpen(AEntries, OpenModules);
  TAtlasIdeUnitSearchActions.Logic.MarkRecent(AEntries, RecentFiles);
  Result := True;
end;

/// <summary>Rückruf für LoadEntries; eigene Routine, damit die anonyme Methode nur ihre Parameter festhält.</summary>
function EntriesDone(const AActiveProject: string; const ADone: TProc<TAtlasUnitEntries>): TProc<string>;
var
  mActive: string;
  mDone: TProc<TAtlasUnitEntries>;
begin
  mActive := AActiveProject;
  mDone := ADone;
  Result :=
    procedure(AJson: string)
    var
      mEntries: TAtlasUnitEntries;
    begin
      if EntriesFromJson(AJson, mActive, mEntries) then
      begin
        mDone(mEntries);
      end
      else
      begin
        TAtlasIdeUnitSearchActions.Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [cUnitsCommand]));
      end;
    end;
end;

class function TAtlasIdeUnitSearchActions.LoadEntries(const AActiveProject: string;
  const ADone: TProc<TAtlasUnitEntries>): Boolean;
begin
  Result := Assigned(FServices.RunAsync) and (Logic <> nil) and FServices.RunAsync(cUnitsCommand,
    Logic.UnitsArguments(TAtlasUnitSearchSettings.Current.UnitSearchFormCaptions), cUnitsTimeoutMs,
    EntriesDone(AActiveProject, ADone));
end;

/// <summary>Argumente von atlas.server.unitPreview: Uri und die gewünschten Teile.</summary>
function PreviewArguments(const AFileName: string): string;
begin
  Result := TAtlasIdeUnitSearchActions.Logic.PreviewArguments(TLspSession.PathToUri(AFileName),
    TAtlasUnitSearchSettings.Current.UnitSearchPreviewForm, TAtlasUnitSearchSettings.Current.UnitSearchPreviewUsedBy);
end;

class function TAtlasIdeUnitSearchActions.Preview(const AEntry: TAtlasUnitEntry): TAtlasUnitPreview;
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

/// <summary>Rückruf für LoadUseInfo; ADone nur mit lesbarer Antwort.</summary>
function UseInfoDone(const ADone: TProc<TAtlasUseUnitInfo>): TProc<string>;
var
  mDone: TProc<TAtlasUseUnitInfo>;
begin
  mDone := ADone;
  Result :=
    procedure(AJson: string)
    var
      mInfo: TAtlasUseUnitInfo;
    begin
      mInfo := Default(TAtlasUseUnitInfo);
      if (AJson <> '') and TAtlasIdeUnitSearchActions.Logic.UseUnit.ParseUseUnit(AJson, mInfo) then
      begin
        mDone(mInfo);
      end;
    end;
end;

class function TAtlasIdeUnitSearchActions.LoadUseInfo(ALive: TLspSession; const ATarget: string;
  const ADone: TProc<TAtlasUseUnitInfo>): Boolean;
begin
  // Der Server braucht den Stand des Puffers; das Senden ist kurz und gehört in den Hauptthread.
  SyncBuffer(ALive, ATarget);
  Result := Assigned(FServices.RunAsync) and (Logic <> nil) and FServices.RunAsync(cAtlasUseUnitCommand,
    Logic.UseUnit.UseUnitArguments(TLspSession.PathToUri(ATarget)), cCommandTimeoutMs, UseInfoDone(ADone));
end;

/// <summary>Testunit einer Unit über atlas.server.testUnit öffnen; False, wenn es nicht weitergehen soll (kein
/// Server, Fehler).</summary>
function OpenTestOf(ALive: TLspSession; const AEntry: TAtlasUnitEntry): Boolean;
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
    mAnswer := ALive.RunCommand(cTestUnitCommand, mArguments, cCommandTimeoutMs);
  except
    on E: ELspClientError do
    begin
      TAtlasIdeUnitSearchActions.Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [E.Message]));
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
    TAtlasIdeUnitSearchActions.Say(
      TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchNoTests, [AEntry.Name]));
  end;
  Result := True;
end;

procedure OpenTests(const AEntries: TArray<TAtlasUnitEntry>);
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
    mLive := TAtlasIdeUnitSearchActions.Session;
    if (mLive = nil) or not OpenTestOf(mLive, mEntry) then
    begin
      Exit;
    end;
  end;
end;

/// <summary>atlas.server.addUses mit AArguments ausführen und als ein Rückgängig-Schritt anwenden.</summary>
procedure RunAddUses(ALive: TLspSession; const AEntries: TArray<TAtlasUnitEntry>; const ATarget,
  AArguments: string);
var
  mAnswer, mEditValue, mAddedValue: TJSONValue;
  mEdit: TLspWorkspaceEdit;
  mOutcome: TAtlasWorkspaceEditResult;
  mAdded: Integer;
begin
  try
    mAnswer := ALive.RunCommand(cAddUsesCommand, AArguments, cCommandTimeoutMs);
  except
    on E: ELspClientError do
    begin
      TAtlasIdeUnitSearchActions.Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [E.Message]));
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
    TAtlasIdeUnitSearchActions.Say(TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchUsesAdded,
      [0, ExtractFileName(ATarget)]));
    Exit;
  end;
  mOutcome := TAtlasIdeUnitSearchActions.ApplyEdit(mEdit,
    TAtlasUnopenedPolicies.FromSetting(TAtlasSettings.Current.OpenForEdits),
    TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchAddUses) + ': ' +
    TAtlasIdeUnitSearchActions.Logic.UnitList(AEntries));
  if mOutcome.Error <> '' then
  begin
    TAtlasIdeUnitSearchActions.Say(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mOutcome.Error]));
  end
  else
  begin
    TAtlasIdeUnitSearchActions.Say(TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchUsesAdded,
      [mAdded, ExtractFileName(ATarget)]));
  end;
end;

/// <summary>Sitzung für das Einfügen in ATarget, Puffer abgeglichen; nil mit Meldung.</summary>
function AddUsesSession(const ATarget: string): TLspSession;
begin
  Result := nil;
  if not TAtlasIdeUnitSearchActions.UsesTarget(ATarget) then
  begin
    TAtlasIdeUnitSearchActions.Say(TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchUsesNone));
    Exit;
  end;
  Result := TAtlasIdeUnitSearchActions.Session;
  if Result = nil then
  begin
    TAtlasIdeUnitSearchActions.Say(TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchNoServer));
    Exit;
  end;
  SyncBuffer(Result, ATarget);
end;

procedure AddUses(const AEntries: TArray<TAtlasUnitEntry>; const ATarget: string);
var
  mLive: TLspSession;
  mLogic: IAtlasUnitSearchLogic;
begin
  mLive := AddUsesSession(ATarget);
  if mLive = nil then
  begin
    Exit;
  end;
  mLogic := TAtlasIdeUnitSearchActions.Logic;
  RunAddUses(mLive, AEntries, ATarget, mLogic.AddUsesArguments(TLspSession.PathToUri(ATarget),
    mLogic.UsesNames(AEntries)));
end;

class procedure TAtlasIdeUnitSearchActions.UseUnits(const AEntries: TArray<TAtlasUnitEntry>; const ATarget: string;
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

procedure OpenForms(const AEntries: TArray<TAtlasUnitEntry>);
var
  mEntry: TAtlasUnitEntry;
begin
  for mEntry in AEntries do
  begin
    if (FormFileOf(mEntry.FileName) = '') or not ShowForm(mEntry.FileName) then
    begin
      TAtlasIdeUnitSearchActions.Say(
        TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchNoForm, [mEntry.Name]));
    end;
  end;
end;

procedure ShowProjects(const AEntries: TArray<TAtlasUnitEntry>);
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
    TAtlasIdeUnitSearchActions.Say(TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchProjectOf,
      [mEntry.Name, mProject]));
  end;
end;

class procedure TAtlasIdeUnitSearchActions.Run(AAction: TAtlasUnitSearchAction;
  const AEntries: TArray<TAtlasUnitEntry>; const ATarget: string);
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
