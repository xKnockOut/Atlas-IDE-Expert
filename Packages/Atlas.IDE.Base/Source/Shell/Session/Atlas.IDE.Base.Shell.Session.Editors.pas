/// <summary>Anbindungen des Code Insight-Managers an den Editor: Probleme (#398) und Code-Metriken (#66).</summary>
/// <remarks>
/// Anbindungen des Code Insight-Managers an den Editor: Probleme (#398, nach außen über IAtlasProblemsAt) und
/// Code-Metriken (#66) führt er mit der Sitzung, angelegt über die Fabriken der Kompositionswurzel
/// (TAtlasEditorSessionParts);
/// Vervollständigung (#410), Parameter-Hint (#436), Hover (#442), Inlay-Hints (#401) und Code Lens zur Testunit (#189)
/// legt die angemeldete Quelle IAtlasEditorFeatureSource an und meldet sie über die Verträge aus
/// Atlas.IDE.Base.Foundation.CodeInsight an (#2935); kommt die Quelle später oder geht sie, folgen die Anbindungen
/// der Registry (Modulregel 2). Sie
/// fragen die Sitzung über die Haken des Managers; beim Beenden der Sitzung ruft er die angemeldeten
/// IAtlasCodeInsightSessionClient. Abgebaut wird in der Reihenfolge, die StopSession und Shutdown brauchen.</remarks>
unit Atlas.IDE.Base.Shell.Session.Editors;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Store;

type
  /// <summary>Was die Anbindungen und die Editor-Features vom Manager brauchen.</summary>
  TAtlasCodeInsightEditorHooks = record
    /// <summary>Laufende Sitzung oder Start im Hauptthread; außerhalb des Hauptthreads nur, was schon läuft.
    /// </summary>
    EnsureSession: TFunc<Boolean>;
    /// <summary>Laufende Sitzung oder nil, nie während StopSession; startet keinen Server.</summary>
    RunningSession: TFunc<TLspSession>;
    /// <summary>Server läuft und Sitzung initialisiert; startet keinen Server.</summary>
    ReadySession: TFunc<TLspSession>;
    /// <summary>Befehl im Hintergrund an den laufenden Server (Code Lens); die Antwort im Hauptthread.</summary>
    RunCommandAsync: TAtlasLensCommandProc;
    Diagnose: TProc<string>;
    /// <summary>Bedient Atlas diese Datei?</summary>
    Handles: TFunc<string, Boolean>;
    /// <summary>Editoransicht, in der Code Insight gerade läuft.</summary>
    EditView: TFunc<IOTAEditView>;
  end;

  /// <summary>Probleme in AFileName an ALine/ACharacter (0-basiert).</summary>
  TAtlasProblemsAtFunc = reference to function(const AFileName: string; ALine, ACharacter: Integer):
    TArray<TAtlasProblem>;
  /// <summary>Meldet AProblemsAt als IAtlasProblemsAt in der Registry an (#2935).</summary>
  TAtlasProblemsAtProvider = reference to function(const AProblemsAt: TAtlasProblemsAtFunc): IAtlasRegistration;
  /// <summary>Zur Definition des Bezeichners in AFileName an ALine/ACharacter (0-basiert) springen.</summary>
  TAtlasDefinitionJumpProc = reference to procedure(const AFileName: string; ALine, ACharacter: Integer);
  /// <summary>Meldet AJump als IAtlasDefinitionJump in der Registry an (#2935).</summary>
  TAtlasDefinitionJumpProvider = reference to function(const AJump: TAtlasDefinitionJumpProc): IAtlasRegistration;

  /// <summary>Sitzung für die Probleme; AStart startet sie bei Bedarf (nur im Hauptthread wirksam).</summary>
  TAtlasSessionProblemsSession = reference to function(AStart: Boolean): TLspSession;

  /// <summary>Probleme, die die Editor-Anbindungen mit der Sitzung führen (#398).</summary>
  TAtlasSessionProblems = record
    /// <summary>Probleme an einer Stelle für den Hover.</summary>
    ProblemsAt: TAtlasProblemsAtFunc;
    /// <summary>Speicher der laufenden Probleme (Warnungen zu übersprungenen Anfragen); nil ohne.</summary>
    Store: TFunc<TAtlasProblemStore>;
    /// <summary>Holen anhalten, bevor die Verbindung schließt.</summary>
    BeginShutdown: TProc;
    /// <summary>Nach dem Schließen der Verbindung auf das Ende des Holens warten.</summary>
    WaitShutdown: TProc;
    /// <summary>Probleme freigeben.</summary>
    Release: TProc;
  end;

  /// <summary>Legt die Probleme an (Kompositionswurzel).</summary>
  TAtlasSessionProblemsFactory = reference to function(const ASession: TAtlasSessionProblemsSession;
    const ADiagnose: TProc<string>): TAtlasSessionProblems;
  /// <summary>Legt die Quelle der Code-Metriken an (#66, Kompositionswurzel); Ergebnis gibt sie frei.</summary>
  TAtlasSessionMetricsFactory = reference to function(const AReady: TFunc<TLspSession>;
    const ARun: TAtlasLensCommandProc): TProc;

  /// <summary>Was die Kompositionswurzel für die Editor-Anbindungen einsetzt; jedes Feld darf fehlen.</summary>
  TAtlasEditorSessionParts = record
    /// <summary>Probleme an einer Stelle als IAtlasProblemsAt anmelden (#2935).</summary>
    ProvideProblemsAt: TAtlasProblemsAtProvider;
    NewProblems: TAtlasSessionProblemsFactory;
    NewMetrics: TAtlasSessionMetricsFactory;
  end;

  /// <summary>Was ProvideSources angelegt hat: die Anmeldungen und das Freigeben der Features danach.</summary>
  TAtlasEditorFeatureParts = record
    Registrations: TArray<IAtlasRegistration>;
    /// <summary>Gibt die Features frei; erst nach dem Zurücknehmen der Anmeldungen.</summary>
    Release: TProc;
  end;

  /// <summary>Quelle der Editor-Features (#2935): Der Startpunkt der Editor-Funktionen stellt sie in der Registry
  /// bereit, die Editor-Anbindungen des Managers rufen sie, sobald es beide gibt. Nur im Hauptthread.</summary>
  IAtlasEditorFeatureSource = interface
    ['{6C2E8F41-3B7D-4A95-9E06-D1A4F72B58C3}']
    /// <summary>Editor-Features anlegen und in der Registry anmelden; Ergebnis: die Anmeldungen und das Freigeben.
    /// </summary>
    function Provide(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureParts;
  end;

  /// <summary>Legt die Editor-Features an und meldet sie in der Registry an.</summary>
  TAtlasEditorFeaturesFactory = reference to function(const AHooks: TAtlasCodeInsightEditorHooks):
    TAtlasEditorFeatureParts;

  /// <summary>IAtlasEditorFeatureSource über eine Fabrik: Wer die Editor-Features anlegt, stellt sie damit in der
  /// Registry bereit, ohne den Vertrag selbst zu implementieren.</summary>
  TAtlasEditorFeatureSource = class(TInterfacedObject, IAtlasEditorFeatureSource)
  private
    FNewFeatures: TAtlasEditorFeaturesFactory;
  public
    /// <summary>Quelle mit der Fabrik ANewFeatures anlegen, die Provide aufruft.</summary>
    constructor Create(const ANewFeatures: TAtlasEditorFeaturesFactory);
    /// <inheritdoc/>
    function Provide(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureParts;
  end;

  /// <summary>Editor-Anbindungen des Managers.</summary>
  TAtlasCodeInsightEditors = class
  private
    FHooks: TAtlasCodeInsightEditorHooks;
    FParts: TAtlasEditorSessionParts;
    FProblems: TAtlasSessionProblems;
    FReleaseMetrics: TProc;
    FFeatures: TAtlasEditorFeatureParts;
    FProblemsAt: IAtlasRegistration;
    FSourceWatch: IAtlasRegistration;
    FProviding: Boolean;
    /// <summary>ReleaseViews lief: keine Features mehr anlegen.</summary>
    FReleased: Boolean;
    /// <summary>Probleme über die Fabrik anlegen und für den Hover in der Registry anmelden (#2935); nichts ohne
    /// Fabrik.</summary>
    procedure CreateProblems;
    /// <summary>Code-Metriken (#66) über die Fabrik anlegen; sie fragen den Server im Hintergrund und starten
    /// keinen.</summary>
    procedure CreateMetrics;
    /// <summary>Änderungen der Registry beobachten, um Quellen der Editor-Features zu bemerken.</summary>
    procedure WatchSources;
    /// <summary>Angemeldete oder zurückgezogene Quelle der Editor-Features (IAtlasEditorFeatureSource)
    /// übernehmen.</summary>
    procedure SourcesChanged(const AChange: TAtlasRegistryChange);
    /// <summary>Editor-Features über die erste Quelle der Registry anlegen (#2935); höchstens eine Quelle
    /// zugleich.</summary>
    procedure ProvideSources;
    /// <summary>Anmeldungen der Editor-Features zurücknehmen und sie freigeben.</summary>
    procedure RevokeSources;
  public
    /// <summary>Probleme und Metriken über die Fabriken in AParts anlegen, die Probleme anmelden und die
    /// Editor-Features über die angemeldete IAtlasEditorFeatureSource, sobald es sie gibt.</summary>
    constructor Create(const AHooks: TAtlasCodeInsightEditorHooks; const AParts: TAtlasEditorSessionParts);
    destructor Destroy; override;
    /// <summary>Vor dem Schließen der Verbindung: laufende Anfragen der Editor-Features beenden, Threads der
    /// Probleme anhalten.</summary>
    procedure BeginStop;
    /// <summary>Nach dem Schließen der Verbindung: Editor-Features melden, auf die Probleme warten.</summary>
    procedure EndStop;
    /// <summary>Vor der Sitzung freigeben: wartet auf laufende Anfragen und meldet Tasten und Beobachter ab.</summary>
    procedure ReleaseViews;
    /// <summary>Nach dem Ende der Sitzung: Probleme freigeben.</summary>
    procedure ReleaseProblems;
    /// <summary>Speicher der laufenden Probleme; nil ohne.</summary>
    function ProblemStore: TAtlasProblemStore;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Watch;

/// <summary>Alle angemeldeten Nutzer der Sitzung.</summary>
function SessionClients: TArray<IAtlasCodeInsightSessionClient>;
var
  mItems: TArray<IInterface>;
  mIndex: Integer;
begin
  mItems := TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasCodeInsightSessionClient);
  Result := nil;
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex] := mItems[mIndex] as IAtlasCodeInsightSessionClient;
  end;
end;

{ TAtlasEditorFeatureSource }

constructor TAtlasEditorFeatureSource.Create(const ANewFeatures: TAtlasEditorFeaturesFactory);
begin
  inherited Create;
  FNewFeatures := ANewFeatures;
end;

function TAtlasEditorFeatureSource.Provide(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureParts;
begin
  Result := FNewFeatures(AHooks);
end;

{ TAtlasCodeInsightEditors }

constructor TAtlasCodeInsightEditors.Create(const AHooks: TAtlasCodeInsightEditorHooks;
  const AParts: TAtlasEditorSessionParts);
begin
  inherited Create;
  FHooks := AHooks;
  FParts := AParts;
  CreateProblems;
  CreateMetrics;
  WatchSources;
  ProvideSources;
end;

destructor TAtlasCodeInsightEditors.Destroy;
begin
  ReleaseViews;
  ReleaseProblems;
  inherited;
end;

procedure TAtlasCodeInsightEditors.CreateProblems;
var
  mEnsure: TFunc<Boolean>;
  mRunning: TFunc<TLspSession>;
  mDiagnose: TProc<string>;
  mProblemsAt: TAtlasProblemsAtFunc;
begin
  if not Assigned(FParts.NewProblems) then
  begin
    Exit;
  end;
  mEnsure := FHooks.EnsureSession;
  mRunning := FHooks.RunningSession;
  mDiagnose := FHooks.Diagnose;
  FProblems := FParts.NewProblems(
    function(AStart: Boolean): TLspSession
    begin
      // Start nur im Hauptthread (Probleme-Takt); EnsureSession kehrt sonst sofort zurück.
      if AStart then
      begin
        mEnsure();
      end;
      Result := mRunning();
    end, mDiagnose);
  // Der Hover fragt die Probleme an seiner Stelle über die Registry (#2935).
  mProblemsAt := FProblems.ProblemsAt;
  if Assigned(FParts.ProvideProblemsAt) and Assigned(mProblemsAt) then
  begin
    FProblemsAt := FParts.ProvideProblemsAt(mProblemsAt);
  end;
end;

procedure TAtlasCodeInsightEditors.CreateMetrics;
var
  mReady: TFunc<TLspSession>;
begin
  if not Assigned(FParts.NewMetrics) then
  begin
    Exit;
  end;
  mReady := FHooks.ReadySession;
  // Code-Metriken für Statusleiste und die Lens im Modul Analyse (#66, #1756); fragt den Server im Hintergrund und
  // startet keinen.
  FReleaseMetrics := FParts.NewMetrics(mReady, FHooks.RunCommandAsync);
end;

procedure TAtlasCodeInsightEditors.WatchSources;
begin
  FSourceWatch := TAtlasRegistryWatch.Subscribe(AtlasModuleRegistry, SourcesChanged);
end;

procedure TAtlasCodeInsightEditors.SourcesChanged(const AChange: TAtlasRegistryChange);
begin
  if not IsEqualGUID(AChange.IID, IAtlasEditorFeatureSource) then
  begin
    Exit;
  end;
  // Die Registry meldet synchron: Beim Zurückziehen ist der Code der Quelle noch geladen.
  if AChange.Kind = rcRevoked then
  begin
    RevokeSources;
  end
  else if AChange.Kind = rcProvided then
  begin
    ProvideSources;
  end;
end;

procedure TAtlasCodeInsightEditors.ProvideSources;
var
  mSource: IAtlasEditorFeatureSource;
begin
  // Der Manager findet die Editor-Features über die Registry (#2935); höchstens eine Quelle zugleich.
  if FProviding or FReleased or (FFeatures.Registrations <> nil) or Assigned(FFeatures.Release) then
  begin
    Exit;
  end;
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasEditorFeatureSource, mSource) then
  begin
    Exit;
  end;
  // Provide meldet selbst in der Registry an; die Meldungen dazu kommen hier wieder an.
  FProviding := True;
  try
    FFeatures := mSource.Provide(FHooks);
  finally
    FProviding := False;
  end;
end;

procedure TAtlasCodeInsightEditors.RevokeSources;
var
  mSource: IAtlasRegistration;
  mRelease: TProc;
begin
  for mSource in FFeatures.Registrations do
  begin
    mSource.Revoke;
  end;
  mRelease := FFeatures.Release;
  FFeatures := Default(TAtlasEditorFeatureParts);
  if Assigned(mRelease) then
  begin
    mRelease();
  end;
end;

procedure TAtlasCodeInsightEditors.BeginStop;
var
  mClient: IAtlasCodeInsightSessionClient;
begin
  // Laufende Anfragen der Editor-Features nutzen die Sitzung noch.
  for mClient in SessionClients do
  begin
    mClient.SessionClosing;
  end;
  // Probleme: Threads anhalten, Verbindung schließen (laufende Anfragen kehren sofort zurück), warten.
  if Assigned(FProblems.BeginShutdown) then
  begin
    FProblems.BeginShutdown();
  end;
end;

procedure TAtlasCodeInsightEditors.EndStop;
var
  mClient: IAtlasCodeInsightSessionClient;
begin
  for mClient in SessionClients do
  begin
    mClient.SessionClosed;
  end;
  if Assigned(FProblems.WaitShutdown) then
  begin
    FProblems.WaitShutdown();
  end;
end;

procedure TAtlasCodeInsightEditors.ReleaseViews;
var
  mRelease: TProc;
begin
  // Zuerst nicht mehr auf neue Quellen hören, dann abmelden: Danach erreicht der Manager die Features nicht mehr.
  FReleased := True;
  if FSourceWatch <> nil then
  begin
    FSourceWatch.Revoke;
    FSourceWatch := nil;
  end;
  RevokeSources;
  mRelease := FReleaseMetrics;
  FReleaseMetrics := nil;
  if Assigned(mRelease) then
  begin
    mRelease();
  end;
end;

procedure TAtlasCodeInsightEditors.ReleaseProblems;
var
  mRelease: TProc;
begin
  // Erst abmelden: Danach erreicht der Hover die Probleme nicht mehr.
  if FProblemsAt <> nil then
  begin
    FProblemsAt.Revoke;
    FProblemsAt := nil;
  end;
  mRelease := FProblems.Release;
  FProblems := Default(TAtlasSessionProblems);
  if Assigned(mRelease) then
  begin
    mRelease();
  end;
end;

function TAtlasCodeInsightEditors.ProblemStore: TAtlasProblemStore;
begin
  Result := nil;
  if Assigned(FProblems.Store) then
  begin
    Result := FProblems.Store();
  end;
end;

end.
