unit Atlas.IDE.CodeInsight.Manager.Editors;

// Anbindungen des Code Insight-Managers an den Editor: Probleme (#398, nach außen über IAtlasProblemsAt) und
// Code-Metriken (#66) besitzt er selbst;
// Vervollständigung (#410), Parameter-Hint (#436), Hover (#442), Inlay-Hints (#401) und Code Lens zur Testunit (#189)
// legt ProvideSources an und meldet sie über die Verträge aus Atlas.IDE.Base.Foundation.CodeInsight an (#2935). Sie
// fragen die Sitzung über die Haken des Managers; beim Beenden der Sitzung ruft er die angemeldeten
// IAtlasCodeInsightSessionClient. Abgebaut wird in der Reihenfolge, die StopSession und Shutdown brauchen.

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Core.Lsp.Session,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Editor.MetricsSource,
  Atlas.IDE.Problems.Controller;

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

  /// <summary>Legt die Editor-Features an und meldet sie in der Registry an (#2935).</summary>
  TAtlasEditorSourcesProvider = reference to function(const AHooks: TAtlasCodeInsightEditorHooks):
    TAtlasEditorFeatureParts;

  /// <summary>Editor-Anbindungen des Managers.</summary>
  TAtlasCodeInsightEditors = class
  private
    FHooks: TAtlasCodeInsightEditorHooks;
    FProblems: TAtlasProblemsController;
    FMetricsSource: TAtlasEditorMetricsSource;
    FFeatures: TAtlasEditorFeatureParts;
    FProblemsAt: IAtlasRegistration;
    procedure CreateProblems(const AProvideProblems: TAtlasProblemsAtProvider);
    procedure CreateMetrics;
    procedure ProvideSources(const AProvide: TAtlasEditorSourcesProvider);
    procedure RevokeSources;
  public
    /// <summary>Probleme und Metriken anlegen, die Probleme über AProvideProblems und die Editor-Features über
    /// AProvide anmelden (nil = nicht).</summary>
    constructor Create(const AHooks: TAtlasCodeInsightEditorHooks; const AProvide: TAtlasEditorSourcesProvider;
      const AProvideProblems: TAtlasProblemsAtProvider);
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
  Atlas.IDE.Base.Core.Modules.Registry;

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

{ TAtlasCodeInsightEditors }

constructor TAtlasCodeInsightEditors.Create(const AHooks: TAtlasCodeInsightEditorHooks;
  const AProvide: TAtlasEditorSourcesProvider; const AProvideProblems: TAtlasProblemsAtProvider);
begin
  inherited Create;
  FHooks := AHooks;
  CreateProblems(AProvideProblems);
  CreateMetrics;
  ProvideSources(AProvide);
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

procedure TAtlasCodeInsightEditors.ProvideSources(const AProvide: TAtlasEditorSourcesProvider);
begin
  // Der Manager findet die Editor-Features über die Registry (#2935).
  if Assigned(AProvide) then
  begin
    FFeatures := AProvide(FHooks);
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
  // Erst abmelden: Danach erreicht der Manager die Features nicht mehr.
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
