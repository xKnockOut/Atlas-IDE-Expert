/// <summary>Verbindet „Atlas-Vergleich“ (#2055) mit Server, Arbeitskopie und Editor.</summary>
/// <remarks>
/// Die Stände liest IAtlasUnitCompareStands im Hintergrund über die Versionsverwaltung der Arbeitskopie; verglichen
/// werden sie vom laufenden Server (atlas.server.compareUnits), die Antwort kommt nur bei offenem Scope des Moduls.
/// Den Text einer offenen Unit liefert ihr Puffer im Editor, auch ungespeichert. Nur die Komposition ruft sie. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.UnitCompare;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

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
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Editor.SourceFiles,
  Atlas.VersionControl.Repository.Contract,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.VersionControl.Repository.Service,
  Atlas.IDE.VersionControl.Shell.FeatureServices,
  Atlas.IDE.VersionControl.Shell.ServerAsk,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Flow,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Session,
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

/// <summary>Versionsverwaltung der Arbeitskopie zu einem Ordner, für den Hintergrund.</summary>
function Opener(const AVcs: IAtlasVcsService): TAtlasCompareOpen;
var
  mVcs: IAtlasVcsService;
  mTimeoutMs: Cardinal;
begin
  mVcs := AVcs;
  mTimeoutMs := TAtlasIdeVcsCore.AtLeast(cReadMs);
  Result :=
    function(AFolder: string): IAtlasVersionControl
    begin
      Result := mVcs.ForFolder(AFolder, mTimeoutMs);
    end;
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

{ TAtlasVcsShellUnitCompare }

class procedure TAtlasVcsShellUnitCompare.Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
begin
  TAtlasIdeUnitCompare.Install(CompareServices(AScope, AVcs));
end;

class procedure TAtlasVcsShellUnitCompare.Stop;
begin
  TAtlasIdeUnitCompare.Uninstall;
end;

class procedure TAtlasVcsShellUnitCompare.ApplySettings;
begin
  TAtlasIdeUnitCompare.ApplySettings;
end;

class procedure TAtlasVcsShellUnitCompare.ThemeChanged;
begin
  TAtlasIdeUnitCompare.ThemeChanged;
end;

end.
