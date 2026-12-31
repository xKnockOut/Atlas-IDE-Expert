/// <summary>Zugang von Base und den Modulen zur Versionsverwaltung; ohne Modul antworten Null-Objekte.</summary>
/// <remarks>
/// Zugang von Base und den Modulen zur Versionsverwaltung (#1891), Vertrag in
/// Atlas.IDE.Base.Foundation.VersionControl: Das Modul Versionsverwaltung setzt
/// seinen IAtlasVcsService und IAtlasVcsDialogs beim Start mit Provide über seinen
/// Scope ein und löst die Anmeldung beim Stop. Ohne Modul antwortet ein Null-Objekt:
/// keine Arbeitskopie, kein Hintergrundlauf, keine Dialoge. Threadsicher, weil
/// ForFolder auch in Hintergrundläufen gefragt wird.</remarks>
unit Atlas.IDE.Base.Core.VersionControl;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Projects.Contract.VersionControl,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  TAtlasIdeVcs = class
  public const
    /// <summary>Zeitlimit ohne Modul.</summary>
    cDefaultTimeoutMs = 30000;
  public
    /// <summary>Dienste des Moduls einsetzen (Start des Moduls, Hauptthread); die Anmeldung gehört AScope, Lösen
    /// nimmt sie zurück.</summary>
    class function Provide(const AScope: IAtlasModuleScope; const AService: IAtlasVcsService;
      const ADialogs: IAtlasVcsDialogs): IAtlasRegistration; static;
    /// <summary>Dienste einsetzen. Module nehmen Provide.</summary>
    class procedure Bind(const AService: IAtlasVcsService; const ADialogs: IAtlasVcsDialogs); static;
    /// <summary>Dienste zurücknehmen; danach antwortet das Null-Objekt.</summary>
    class procedure Unbind; static;
    /// <summary>Ist das Modul da?</summary>
    class function Available: Boolean; static;
    /// <summary>Dienst des Moduls oder Null-Objekt.</summary>
    class function Service: IAtlasVcsService; static;
    /// <summary>Dialoge des Moduls oder Null-Objekt.</summary>
    class function Dialogs: IAtlasVcsDialogs; static;
    /// <summary>Meldung AText an den Benutzer über den Dienst.</summary>
    class procedure Report(const AText: string); static;
    /// <summary>Gewählter Anbieter der Versionsverwaltung.</summary>
    class function Provider: TAtlasVcsProvider; static;
    /// <summary>Zeitlimit eines Aufrufs aus den Einstellungen.</summary>
    class function TimeoutMs: Cardinal; static;
    /// <summary>Zeitlimit der Einstellung, mindestens AMinimumMs.</summary>
    class function AtLeast(AMinimumMs: Cardinal): Cardinal; static;
    /// <summary>Liest die Einstellungen der Versionsverwaltung neu.</summary>
    class procedure Reload; static;
    /// <summary>Arbeitskopie zum Ordner AFolder mit dem Zeitlimit der Einstellung.</summary>
    class function ForFolder(const AFolder: string): IAtlasVersionControl; overload; static;
    /// <summary>Arbeitskopie zum Ordner AFolder; ATimeoutMs 0 heißt Zeitlimit der Einstellung.</summary>
    class function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl; overload; static;
    /// <summary>Hauptbranch des Projekts AProjectFile in der Gruppe AGroupFile; leer heißt raten.</summary>
    class function MainBranchOf(const AProjectFile, AGroupFile: string): string; static;
    /// <summary>Persönliche Zuordnungen von Projekten aus den Einstellungen.</summary>
    class function Projects: TArray<TAtlasVcsProjectMapping>; static;
    /// <summary>Führt AWork im Hintergrund aus und danach ADone im Hauptthread; False, wenn nichts gestartet
    /// wurde.</summary>
    class function Run(const AWork, ADone: TProc): Boolean; static;
    /// <summary>Fundort des Werkzeugs AKind für den Pfad APath, nur nach den Dateien geprüft.</summary>
    class function Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation; static;
    /// <summary>Prüft das Werkzeug AKind am Pfad APath im Hintergrund; ADone kommt im Hauptthread.</summary>
    class function CheckTool(AKind: TAtlasVcsKind; const APath: string;
      const ADone: TProc<TAtlasVcsToolCheck>): Boolean; static;
    /// <summary>Fragt den Stand der Versionsverwaltung des Projekts AProjectFile im Hintergrund ab; ADone im
    /// Hauptthread.</summary>
    class function QueryProject(const AProjectFile, AGroupFile: string;
      const ADone: TProc<TAtlasVcsProjectState>): Boolean; static;
    /// <summary>Prüft den Server der Arbeitskopie in AFolder im Hintergrund; ADone im Hauptthread.</summary>
    class function CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean; static;
    /// <summary>Letztes Ergebnis von CheckServer für AFolder in dieser Sitzung.</summary>
    class function ServerState(const AFolder: string): TAtlasVcsServerCheck; static;
    /// <summary>Öffnet die Anmeldung am Server zu ACheck; AClosed, wenn das Fenster schließt.</summary>
    class function OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean; static;
  end;

  /// <summary>Antwort ohne Modul (#1891): keine Arbeitskopie, nichts im Hintergrund.</summary>
  TAtlasNullVcsService = class(TInterfacedObject, IAtlasVcsService)
  public
    /// <inheritdoc/>
    procedure Report(const AText: string);
    /// <inheritdoc/>
    function Provider: TAtlasVcsProvider;
    /// <inheritdoc/>
    function TimeoutMs: Cardinal;
    /// <inheritdoc/>
    procedure Reload;
    /// <inheritdoc/>
    function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
    /// <inheritdoc/>
    function MainBranchOf(const AProjectFile, AGroupFile: string): string;
    /// <inheritdoc/>
    function Projects: TArray<TAtlasVcsProjectMapping>;
    /// <inheritdoc/>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <inheritdoc/>
    function Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
    /// <inheritdoc/>
    function CheckTool(AKind: TAtlasVcsKind; const APath: string; const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
    /// <inheritdoc/>
    function QueryProject(const AProjectFile, AGroupFile: string; const ADone: TProc<TAtlasVcsProjectState>): Boolean;
    /// <inheritdoc/>
    function CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
    /// <inheritdoc/>
    function ServerState(const AFolder: string): TAtlasVcsServerCheck;
    /// <inheritdoc/>
    function OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
  end;

  /// <summary>Dialoge ohne Modul: fragt nichts, legt nichts an.</summary>
  TAtlasNullVcsDialogs = class(TInterfacedObject, IAtlasVcsDialogs)
  public
    /// <inheritdoc/>
    procedure CreateBranchFor(const AProject: string; const ADone: TProc);
    /// <inheritdoc/>
    procedure ShowWorkingCopies(const AProject: string; const ADone: TProc);
    /// <inheritdoc/>
    function AskBranch(const AAsk: TAtlasVcsBranchAsk; out ARequest: TAtlasVcsBranchRequest;
      out ANeverAsk: Boolean): Boolean;
    /// <inheritdoc/>
    function SvnOptions(const AProject: string): TAtlasVcsSvnBranchOptions;
    /// <inheritdoc/>
    function GitOptions: TAtlasVcsGitBranchOptions;
    /// <inheritdoc/>
    procedure OfferOpen(const AProject, ARoot, AFolder: string);
    /// <inheritdoc/>
    function ServerState(AOutcome: TAtlasVcsOutcome): string;
    /// <inheritdoc/>
    function AskLocal(const AFacts: TAtlasVcsBranchFacts; const ARequest: TAtlasVcsBranchRequest;
      const ASteps: TArray<TAtlasVcsBranchStep>; const ARun: TAtlasVcsBranchRun;
      out AFallback: TAtlasVcsBranchRequest): Boolean;
    /// <inheritdoc/>
    function AskUncommitted(AChanges: Integer; const AName: string; out AStash: Boolean): Boolean;
    /// <inheritdoc/>
    function WorktreeProject(const AProject, ARoot, AFolder: string): string;
    /// <inheritdoc/>
    function OfferWorktree(const AName, AFolder, ATarget: string): Boolean;
    /// <inheritdoc/>
    procedure StopAsking;
    /// <inheritdoc/>
    procedure RebuildIndex;
    /// <inheritdoc/>
    function Progress(AKind: TAtlasVcsKind): TAtlasVcsBranchProgress;
    /// <inheritdoc/>
    function FailureText(AKind: TAtlasVcsKind; const ASteps: TArray<TAtlasVcsBranchStep>;
      const ARun: TAtlasVcsBranchRun): string;
  end;

implementation

uses
  System.SyncObjs,
  Atlas.VersionControl.Repository.Null,
  Atlas.VersionControl.Repository.Tools,
  Atlas.IDE.Base.Core.Modules.Hook;

var
  GLock: TCriticalSection;
  GService: IAtlasVcsService;
  GDialogs: IAtlasVcsDialogs;

{ TAtlasIdeVcs }

class function TAtlasIdeVcs.Provide(const AScope: IAtlasModuleScope; const AService: IAtlasVcsService;
  const ADialogs: IAtlasVcsDialogs): IAtlasRegistration;
begin
  Bind(AService, ADialogs);
  Result := TAtlasModuleHook.Own(AScope,
    procedure
    begin
      Unbind;
    end);
end;

class procedure TAtlasIdeVcs.Bind(const AService: IAtlasVcsService; const ADialogs: IAtlasVcsDialogs);
begin
  GLock.Enter;
  try
    GService := AService;
    GDialogs := ADialogs;
  finally
    GLock.Leave;
  end;
end;

class procedure TAtlasIdeVcs.Unbind;
begin
  Bind(nil, nil);
end;

class function TAtlasIdeVcs.Available: Boolean;
begin
  GLock.Enter;
  try
    Result := GService <> nil;
  finally
    GLock.Leave;
  end;
end;

class function TAtlasIdeVcs.Service: IAtlasVcsService;
begin
  GLock.Enter;
  try
    Result := GService;
  finally
    GLock.Leave;
  end;
  if Result = nil then
  begin
    Result := TAtlasNullVcsService.Create;
  end;
end;

class function TAtlasIdeVcs.Dialogs: IAtlasVcsDialogs;
begin
  GLock.Enter;
  try
    Result := GDialogs;
  finally
    GLock.Leave;
  end;
  if Result = nil then
  begin
    Result := TAtlasNullVcsDialogs.Create;
  end;
end;

class procedure TAtlasIdeVcs.Report(const AText: string);
begin
  Service.Report(AText);
end;

class function TAtlasIdeVcs.Provider: TAtlasVcsProvider;
begin
  Result := Service.Provider;
end;

class function TAtlasIdeVcs.TimeoutMs: Cardinal;
begin
  Result := Service.TimeoutMs;
end;

class function TAtlasIdeVcs.AtLeast(AMinimumMs: Cardinal): Cardinal;
begin
  Result := TimeoutMs;
  if AMinimumMs > Result then
  begin
    Result := AMinimumMs;
  end;
end;

class procedure TAtlasIdeVcs.Reload;
begin
  Service.Reload;
end;

class function TAtlasIdeVcs.ForFolder(const AFolder: string): IAtlasVersionControl;
begin
  Result := Service.ForFolder(AFolder, 0);
end;

class function TAtlasIdeVcs.ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  Result := Service.ForFolder(AFolder, ATimeoutMs);
end;

class function TAtlasIdeVcs.MainBranchOf(const AProjectFile, AGroupFile: string): string;
begin
  Result := Service.MainBranchOf(AProjectFile, AGroupFile);
end;

class function TAtlasIdeVcs.Projects: TArray<TAtlasVcsProjectMapping>;
begin
  Result := Service.Projects;
end;

class function TAtlasIdeVcs.Run(const AWork, ADone: TProc): Boolean;
begin
  Result := Service.Run(AWork, ADone);
end;

class function TAtlasIdeVcs.Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
begin
  Result := Service.Locate(AKind, APath);
end;

class function TAtlasIdeVcs.CheckTool(AKind: TAtlasVcsKind; const APath: string;
  const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
begin
  Result := Service.CheckTool(AKind, APath, ADone);
end;

class function TAtlasIdeVcs.QueryProject(const AProjectFile, AGroupFile: string;
  const ADone: TProc<TAtlasVcsProjectState>): Boolean;
begin
  Result := Service.QueryProject(AProjectFile, AGroupFile, ADone);
end;

class function TAtlasIdeVcs.CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
begin
  Result := Service.CheckServer(AFolder, ADone);
end;

class function TAtlasIdeVcs.ServerState(const AFolder: string): TAtlasVcsServerCheck;
begin
  Result := Service.ServerState(AFolder);
end;

class function TAtlasIdeVcs.OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
begin
  Result := Service.OpenServerLogin(ACheck, AClosed);
end;

{ TAtlasNullVcsService }

procedure TAtlasNullVcsService.Report(const AText: string);
begin
  // Ohne Modul gibt es nichts zu melden.
end;

function TAtlasNullVcsService.Provider: TAtlasVcsProvider;
begin
  Result := TAtlasVcsProvider.Off;
end;

function TAtlasNullVcsService.TimeoutMs: Cardinal;
begin
  Result := TAtlasIdeVcs.cDefaultTimeoutMs;
end;

procedure TAtlasNullVcsService.Reload;
begin
  // Nichts zu lesen.
end;

function TAtlasNullVcsService.ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  Result := TAtlasNullVersionControl.Create(TAtlasVcsOutcome.Disabled);
end;

function TAtlasNullVcsService.MainBranchOf(const AProjectFile, AGroupFile: string): string;
begin
  Result := '';
end;

function TAtlasNullVcsService.Projects: TArray<TAtlasVcsProjectMapping>;
begin
  Result := nil;
end;

function TAtlasNullVcsService.Run(const AWork, ADone: TProc): Boolean;
begin
  Result := False;
end;

function TAtlasNullVcsService.Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
begin
  Result := TAtlasVcsTools.Probe(AKind, APath);
end;

function TAtlasNullVcsService.CheckTool(AKind: TAtlasVcsKind; const APath: string;
  const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
begin
  Result := False;
end;

function TAtlasNullVcsService.QueryProject(const AProjectFile, AGroupFile: string;
  const ADone: TProc<TAtlasVcsProjectState>): Boolean;
begin
  Result := False;
end;

function TAtlasNullVcsService.CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
begin
  Result := False;
end;

function TAtlasNullVcsService.ServerState(const AFolder: string): TAtlasVcsServerCheck;
begin
  Result := Default(TAtlasVcsServerCheck);
end;

function TAtlasNullVcsService.OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
begin
  Result := False;
end;

{ TAtlasNullVcsDialogs }

procedure TAtlasNullVcsDialogs.CreateBranchFor(const AProject: string; const ADone: TProc);
begin
  // Ohne Modul kein Dialog.
end;

procedure TAtlasNullVcsDialogs.ShowWorkingCopies(const AProject: string; const ADone: TProc);
begin
  // Ohne Modul kein Dialog.
end;

function TAtlasNullVcsDialogs.AskBranch(const AAsk: TAtlasVcsBranchAsk; out ARequest: TAtlasVcsBranchRequest;
  out ANeverAsk: Boolean): Boolean;
begin
  ARequest := Default(TAtlasVcsBranchRequest);
  ANeverAsk := False;
  Result := False;
end;

function TAtlasNullVcsDialogs.SvnOptions(const AProject: string): TAtlasVcsSvnBranchOptions;
begin
  Result := TAtlasVcsSvnBranchOptions.Default;
end;

function TAtlasNullVcsDialogs.GitOptions: TAtlasVcsGitBranchOptions;
begin
  Result := Default(TAtlasVcsGitBranchOptions);
end;

procedure TAtlasNullVcsDialogs.OfferOpen(const AProject, ARoot, AFolder: string);
begin
  // Ohne Modul nichts anzubieten.
end;

function TAtlasNullVcsDialogs.ServerState(AOutcome: TAtlasVcsOutcome): string;
begin
  Result := '';
end;

function TAtlasNullVcsDialogs.AskLocal(const AFacts: TAtlasVcsBranchFacts; const ARequest: TAtlasVcsBranchRequest;
  const ASteps: TArray<TAtlasVcsBranchStep>; const ARun: TAtlasVcsBranchRun;
  out AFallback: TAtlasVcsBranchRequest): Boolean;
begin
  AFallback := Default(TAtlasVcsBranchRequest);
  Result := False;
end;

function TAtlasNullVcsDialogs.AskUncommitted(AChanges: Integer; const AName: string; out AStash: Boolean): Boolean;
begin
  AStash := False;
  Result := False;
end;

function TAtlasNullVcsDialogs.WorktreeProject(const AProject, ARoot, AFolder: string): string;
begin
  Result := '';
end;

function TAtlasNullVcsDialogs.OfferWorktree(const AName, AFolder, ATarget: string): Boolean;
begin
  Result := False;
end;

procedure TAtlasNullVcsDialogs.StopAsking;
begin
  // Nichts zu merken.
end;

procedure TAtlasNullVcsDialogs.RebuildIndex;
begin
  // Ohne Modul kein Branch und nichts neu aufzubauen.
end;

function TAtlasNullVcsDialogs.Progress(AKind: TAtlasVcsKind): TAtlasVcsBranchProgress;
begin
  Result := nil;
end;

function TAtlasNullVcsDialogs.FailureText(AKind: TAtlasVcsKind; const ASteps: TArray<TAtlasVcsBranchStep>;
  const ARun: TAtlasVcsBranchRun): string;
begin
  Result := '';
end;

initialization
  GLock := TCriticalSection.Create;

finalization
  GService := nil;
  GDialogs := nil;
  FreeAndNil(GLock);

end.
