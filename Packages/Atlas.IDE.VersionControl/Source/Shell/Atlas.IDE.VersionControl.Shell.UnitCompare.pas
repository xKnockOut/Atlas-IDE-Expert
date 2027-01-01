/// <summary>Verbindet „Atlas-Vergleich“ (#2055) mit Server, Arbeitskopie und Editor.</summary>
/// <remarks>
/// Die Stände liest IAtlasUnitCompareStands im Hintergrund über die Versionsverwaltung der Arbeitskopie; verglichen
/// werden sie vom laufenden Server (atlas.server.compareUnits), die Antwort kommt nur bei offenem Scope des Moduls.
/// Den Text einer offenen Unit liefert ihr Puffer im Editor, auch ungespeichert. Aufgerufen wird der Vergleich auch
/// von den Änderungsmarken und der Zeilenhistorie (ForLines) und vom Verlauf der IDE: Dort steht „Atlas-Vergleich“
/// als Betrachter für zwei Fassungen, solange vcs.structuredDiff an ist. Nur die Komposition ruft sie. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.UnitCompare;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Services;

type
  /// <summary>Teil des Moduls zum Vergleich nach Klassen und Methoden.</summary>
  TAtlasVcsShellUnitCompare = class
  public
    /// <summary>Startet den Vergleich mit dem Dienst AVcs; Antworten des Servers nur, solange AScope offen ist.
    /// </summary>
    class procedure Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService); static;
    /// <summary>Hält ihn an und gibt das Fenster frei.</summary>
    class procedure Stop; static;
    /// <summary>Übernimmt geänderte Einstellungen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Zeigt das Fenster.</summary>
    class procedure ShowWindow; static;
    /// <summary>Vergleicht die Unit im Editor mit HEAD.</summary>
    class procedure CompareActive; static;
    /// <summary>„Nach Methoden vergleichen“ für Änderungsmarken und Zeilenhistorie.</summary>
    class function ForLines: TAtlasLineUnitCompare; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Editor.SourceFiles,
  Atlas.Plugin.Registration.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.DiffViewer,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.VersionControl.Shell.Engine,
  Atlas.IDE.VersionControl.Shell.FeatureServices,
  Atlas.IDE.VersionControl.Core.ServerAsk,
  Atlas.IDE.VersionControl.UnitCompare.Contract,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Flow,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Session,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Texts,
  Atlas.IDE.VersionControl.UnitCompare.Providers.Plan,
  Atlas.IDE.VersionControl.UnitCompare.Providers.Stands;

const
  /// <summary>Befehl für den Vergleich zweier Stände.</summary>
  cCompareCommand = 'atlas.server.compareUnits';
  /// <summary>Zeitlimit des Befehls je Unit.</summary>
  cServerMs = 60000;
  /// <summary>Zeitlimit je Aufruf von git bzw. svn; die Dateiliste eines großen Branchs dauert. vcs.timeoutSeconds,
  /// wenn größer.</summary>
  cReadMs = 60000;
  /// <summary>Feste Kennung: Die IDE merkt sich darüber die Wahl des Betrachters.</summary>
  cViewerName = 'Atlas.UnitCompare';

var
  GScope: IAtlasModuleScope;
  /// <summary>Anmeldung des Betrachters im Verlauf der IDE; nil, solange es ihn nicht gibt.</summary>
  GViewer: IAtlasRegistration;
  /// <summary>Fenster; nil, solange der Teil steht.</summary>
  GUnits: TAtlasIdeUnitCompare;

/// <summary>Versionsverwaltung der Arbeitskopie zu einem Ordner, für den Hintergrund.</summary>
function Opener(const AVcs: IAtlasVcsService): TAtlasCompareOpen;
var
  mVcs: IAtlasVcsService;
begin
  mVcs := AVcs;
  Result := TAtlasUnitCompareStands.Opener(
    function(AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl
    begin
      Result := mVcs.ForFolder(AFolder, ATimeoutMs);
    end,
    function(AMinimumMs: Cardinal): Cardinal
    begin
      Result := TAtlasVcsShellEngine.Engine.AtLeast(AMinimumMs);
    end, cReadMs);
end;

/// <summary>Anfrage an den Server.</summary>
function CompareAsk(const AScope: IAtlasModuleScope): TAtlasUnitCompareAsk;
var
  mScope: IAtlasModuleScope;
begin
  mScope := AScope;
  Result :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasVcsServerAsk.Run(mScope, TAtlasFeature.UnitCompare, cCompareCommand, AArguments, cServerMs,
        ADone);
    end;
end;

/// <summary>Unit in der aktuellen Editoransicht, auch wenn der Fokus im angedockten Fenster liegt; '' ohne.</summary>
function ActiveUnit: string;
var
  mView: IOTAEditView;
begin
  Result := '';
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView <> nil) and (mView.Buffer <> nil) and TAtlasSourceFiles.IsCompiled(mView.Buffer.FileName) then
  begin
    Result := mView.Buffer.FileName;
  end;
end;

/// <summary>Text von AFileName im Editor; '', wenn die Datei dort nicht offen ist.</summary>
function EditorText(const AFileName: string): string;
var
  mBuffer: IOTAEditBuffer;
begin
  Result := '';
  mBuffer := TAtlasIdeFiles.BufferOf(AFileName);
  if mBuffer <> nil then
  begin
    Result := TAtlasEditorBuffer.Text(mBuffer);
  end;
end;

/// <summary>Was der Editor und das Projekt beitragen, in AServices eintragen.</summary>
procedure AddEditorServices(var AServices: TAtlasUnitCompareServices);
begin
  AServices.ActiveUnit :=
    function: string
    begin
      Result := ActiveUnit;
    end;
  AServices.EditorText :=
    function(AFileName: string): string
    begin
      Result := EditorText(AFileName);
    end;
  AServices.OpenFile :=
    procedure(AFileName: string; ALine: Integer)
    begin
      if FileExists(AFileName) then
      begin
        TAtlasIdeNavigation.GoToLocation(AFileName, ALine, 0);
      end;
    end;
  AServices.ActiveProject :=
    function: string
    begin
      Result := TAtlasVcsFeatureServices.SummaryProject;
    end;
end;

/// <summary>Was „Atlas-Vergleich“ von der IDE bekommt.</summary>
function CompareServices(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService): TAtlasUnitCompareServices;
var
  mVcs: IAtlasVcsService;
begin
  mVcs := AVcs;
  Result := Default(TAtlasUnitCompareServices);
  Result.Plan := TAtlasUnitComparePlan.Create;
  Result.Stands := TAtlasUnitCompareStands.Create(Opener(AVcs));
  Result.Ask := CompareAsk(AScope);
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := mVcs.Run(AWork, ADone);
    end;
  Result.MainBranch :=
    function(AProject: string): string
    begin
      Result := mVcs.MainBranchOf(AProject, TAtlasIdeFiles.GroupOfProject(AProject));
    end;
  AddEditorServices(Result);
end;

/// <summary>Zeigt den Vergleich zu AQuery im Fenster.</summary>
procedure CompareBy(const AQuery: TAtlasCompareQuery);
begin
  if GUnits <> nil then
  begin
    GUnits.Compare(AQuery);
  end;
end;

/// <summary>Zeigt den Unterschied zweier Fassungen aus dem Verlauf der IDE.</summary>
procedure ShowDifference(const ALeft, ARight: TAtlasDiffSide);
var
  mQuery: TAtlasCompareQuery;
begin
  mQuery := Default(TAtlasCompareQuery);
  mQuery.Source := TAtlasCompareSource.Texts;
  mQuery.FileName := ARight.FileName;
  mQuery.OldFileName := ALeft.FileName;
  mQuery.OldLabel := ALeft.Caption;
  mQuery.OldText := ALeft.Text;
  mQuery.NewLabel := ARight.Caption;
  mQuery.NewText := ARight.Text;
  CompareBy(mQuery);
end;

/// <summary>Meldet den Betrachter im Verlauf der IDE an.</summary>
procedure RegisterViewer;
var
  mInfo: TAtlasDiffViewerInfo;
begin
  mInfo := Default(TAtlasDiffViewerInfo);
  mInfo.Name := cViewerName;
  mInfo.DisplayName :=
    function: string
    begin
      Result := TAtlasUnitCompareTexts.Text(TAtlasUnitCompareTextId.Caption);
    end;
  mInfo.Feature := TAtlasFeature.UnitCompare;
  mInfo.Show := ShowDifference;
  GViewer := TAtlasIdeDiffViewer.Register(mInfo);
  if GViewer <> nil then
  begin
    GScope.Own(GViewer);
  end;
end;

/// <summary>Meldet den Betrachter ab.</summary>
procedure RevokeViewer;
begin
  if GViewer <> nil then
  begin
    GViewer.Revoke;
    GViewer := nil;
  end;
end;

/// <summary>Betrachter an- oder abmelden, wie es die Einstellung will.</summary>
procedure ApplyViewer;
begin
  if not TAtlasIdeUnitCompare.Enabled then
  begin
    RevokeViewer;
  end
  else if GViewer = nil then
  begin
    RegisterViewer;
  end;
end;

{ TAtlasVcsShellUnitCompare }

class procedure TAtlasVcsShellUnitCompare.Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
begin
  GScope := AScope;
  GUnits := TAtlasIdeUnitCompare.Create(CompareServices(AScope, AVcs));
  ApplyViewer;
end;

class procedure TAtlasVcsShellUnitCompare.Stop;
begin
  // Zuerst den Betrachter: Danach ruft die IDE das Fenster nicht mehr.
  RevokeViewer;
  FreeAndNil(GUnits);
  GScope := nil;
end;

class procedure TAtlasVcsShellUnitCompare.ApplySettings;
begin
  if GUnits <> nil then
  begin
    GUnits.ApplySettings;
  end;
  ApplyViewer;
end;

class procedure TAtlasVcsShellUnitCompare.ThemeChanged;
begin
  if GUnits <> nil then
  begin
    GUnits.ThemeChanged;
  end;
end;

class function TAtlasVcsShellUnitCompare.ForLines: TAtlasLineUnitCompare;
begin
  Result.Ready :=
    function(AFileName: string): Boolean
    begin
      Result := TAtlasIdeUnitCompare.Enabled and TAtlasSourceFiles.IsCompiled(AFileName);
    end;
  Result.Editor :=
    procedure
    begin
      CompareActive;
    end;
  Result.Commit :=
    procedure(ACommit: TAtlasBlameCommit)
    var
      mQuery: TAtlasCompareQuery;
      mHead: TAtlasVcsHead;
    begin
      mHead := TAtlasVcsHead.Empty;
      mHead.Revision := ACommit.Revision;
      mQuery := Default(TAtlasCompareQuery);
      mQuery.Source := TAtlasCompareSource.Commit;
      mQuery.FileName := ACommit.FileName;
      mQuery.Revision := ACommit.Revision;
      mQuery.RepositoryPath := ACommit.RepositoryPath;
      mQuery.NewLabel := mHead.ShortRevision(ACommit.Kind);
      CompareBy(mQuery);
    end;
end;

class procedure TAtlasVcsShellUnitCompare.ShowWindow;
begin
  if GUnits <> nil then
  begin
    GUnits.ShowWindow;
  end;
end;

class procedure TAtlasVcsShellUnitCompare.CompareActive;
begin
  if GUnits <> nil then
  begin
    GUnits.CompareActive;
  end;
end;

end.
