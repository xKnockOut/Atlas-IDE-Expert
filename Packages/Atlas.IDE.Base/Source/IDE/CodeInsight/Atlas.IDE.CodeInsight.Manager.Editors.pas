unit Atlas.IDE.CodeInsight.Manager.Editors;

// Anbindungen des Code Insight-Managers an den Editor: Probleme (#398, nach außen über IAtlasProblemsAt) und
// Code-Metriken (#66) besitzt er selbst;
// Vervollständigung (#410), Parameter-Hint (#436), Hover (#442), Inlay-Hints (#401) und Code Lens zur Testunit (#189)
// legt die angemeldete Quelle IAtlasEditorFeatureSource an und meldet sie über die Verträge aus
// Atlas.IDE.Base.Foundation.CodeInsight an (#2935); kommt die Quelle später oder geht sie, folgen die Anbindungen
// der Registry (Modulregel 2). Sie
// fragen die Sitzung über die Haken des Managers; beim Beenden der Sitzung ruft er die angemeldeten
// IAtlasCodeInsightSessionClient. Abgebaut wird in der Reihenfolge, die StopSession und Shutdown brauchen.

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.EditorServices.MetricsSource,
  Atlas.IDE.Base.Platform.Problems.Controller;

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
    constructor Create(const ANewFeatures: TAtlasEditorFeaturesFactory);
    function Provide(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureParts;
  end;

  /// <summary>Editor-Anbindungen des Managers.</summary>
  TAtlasCodeInsightEditors = class
  private
    FHooks: TAtlasCodeInsightEditorHooks;
    FProblems: TAtlasProblemsController;
    FMetricsSource: TAtlasEditorMetricsSource;
    FFeatures: TAtlasEditorFeatureParts;
    FProblemsAt: IAtlasRegistration;
    FSourceWatch: IAtlasRegistration;
    FProviding: Boolean;
    /// <summary>ReleaseViews lief: keine Features mehr anlegen.</summary>
    FReleased: Boolean;
    procedure CreateProblems(const AProvideProblems: TAtlasProblemsAtProvider);
    procedure CreateMetrics;
    procedure WatchSources;
    procedure SourcesChanged(const AChange: TAtlasRegistryChange);
    procedure ProvideSources;
    procedure RevokeSources;
  public
    /// <summary>Probleme und Metriken anlegen, die Probleme über AProvideProblems anmelden (nil = nicht) und die
    /// Editor-Features über die angemeldete IAtlasEditorFeatureSource, sobald es sie gibt.</summary>
    constructor Create(const AHooks: TAtlasCodeInsightEditorHooks; const AProvideProblems: TAtlasProblemsAtProvider);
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
  const AProvideProblems: TAtlasProblemsAtProvider);
begin
  inherited Create;
  FHooks := AHooks;
  CreateProblems(AProvideProblems);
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

procedure TAtlasCodeInsightEditors.CreateProblems(const AProvideProblems: TAtlasProblemsAtProvider);
var
  mEnsure: TFunc<Boolean>;
  mRunning: TFunc<TLspSession>;
  mDiagnose: TProc<string>;
begin
  mEnsure := FHooks.EnsureSession;
  mRunning := FHooks.RunningSession;
  mDiagnose := FHooks.Diagnose;
  FProblems := TAtlasProblemsController.Create(
    function(AStart: Boolean): TLspSession
    begin
      // Start nur im Hauptthread (Probleme-Takt); EnsureSession kehrt sonst sofort zurück.
      if AStart then
      begin
        mEnsure();
      end;
      Result := mRunning();
    end,
    procedure(const AMessage: string)
    begin
      mDiagnose(AMessage);
    end);
  // Der Hover fragt die Probleme an seiner Stelle über die Registry (#2935).
  if Assigned(AProvideProblems) then
  begin
    FProblemsAt := AProvideProblems(
      function(const AFileName: string; ALine, ACharacter: Integer): TArray<TAtlasProblem>
      begin
        Result := FProblems.ProblemsAt(AFileName, ALine, ACharacter);
      end);
  end;
end;

procedure TAtlasCodeInsightEditors.CreateMetrics;
var
  mReady: TFunc<TLspSession>;
begin
  mReady := FHooks.ReadySession;
  // Code-Metriken für Statusleiste und die Lens im Modul Analyse (#66, #1756); fragt den Server im Hintergrund und
  // startet keinen.
  FMetricsSource := TAtlasEditorMetricsSource.Create(
    function: TLspSession
    begin
      Result := mReady();
    end, FHooks.RunCommandAsync);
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
  if FProblems <> nil then
  begin
    FProblems.BeginShutdown;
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
  if FProblems <> nil then
  begin
    FProblems.WaitShutdown;
  end;
end;

procedure TAtlasCodeInsightEditors.ReleaseViews;
begin
  // Zuerst nicht mehr auf neue Quellen hören, dann abmelden: Danach erreicht der Manager die Features nicht mehr.
  FReleased := True;
  if FSourceWatch <> nil then
  begin
    FSourceWatch.Revoke;
    FSourceWatch := nil;
  end;
  RevokeSources;
  FreeAndNil(FMetricsSource);
end;

procedure TAtlasCodeInsightEditors.ReleaseProblems;
begin
  // Erst abmelden: Danach erreicht der Hover die Probleme nicht mehr.
  if FProblemsAt <> nil then
  begin
    FProblemsAt.Revoke;
    FProblemsAt := nil;
  end;
  FreeAndNil(FProblems);
end;

end.
