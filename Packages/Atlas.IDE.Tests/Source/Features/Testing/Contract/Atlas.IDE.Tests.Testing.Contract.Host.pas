/// <summary>Dienste, die das Feature Testing von seinem Host braucht: Meldungen, Server, Projekte, Änderungen, IDE,
/// Fenster und Prozesse.</summary>
/// <remarks>
/// Das Feature sieht den IDE-Teil von Base nicht (#3093). Die Shell füllt TAtlasTestsHostServices beim Anmelden und
/// reicht sie an IAtlasTestsLifetime.Attach; nach dem Abmelden gilt keiner mehr (Modulregel 3).</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Host;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Contract.BreakingSearch,
  Atlas.IDE.Tests.Testing.Contract.Dialogs,
  Atlas.IDE.Tests.Testing.Contract.Explorer,
  Atlas.IDE.Tests.Testing.Contract.Ide,
  Atlas.IDE.Tests.Testing.Contract.Lens,
  Atlas.IDE.Tests.Testing.Contract.Traces;

type
  /// <summary>Befehl im Hintergrund an den laufenden Server; ADone im Hauptthread, solange AScope offen ist.</summary>
  TAtlasTestsServerCommandFunc = reference to function(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
    const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;

  /// <summary>Anfrage an den laufenden Server: Methode, Parameter (JSON), Zeitlimit, Abbruch.</summary>
  TAtlasTestsServerRequest = record
    Method: string;
    ParamsJson: string;
    TimeoutMs: Cardinal;
    Cancelled: TFunc<Boolean>;
    /// <summary>Anfrage AMethod mit AParamsJson, Zeitgrenze ATimeoutMs und Abbruchfrage ACancelled.</summary>
    class function Create(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal;
      const ACancelled: TFunc<Boolean>): TAtlasTestsServerRequest; static;
  end;

  /// <summary>Anfrage ARequest im Hintergrund an den laufenden Server, abbrechbar über ARequest.Cancelled.</summary>
  TAtlasTestsServerRequestFunc = reference to function(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
    const ARequest: TAtlasTestsServerRequest; const ADone: TProc<string>): Boolean;

  /// <summary>Betroffene Tests (#1353) aus der Sitzung eines Servers; blockiert, nur im Arbeiter-Thread. Fehler des
  /// Servers kommen als Exception.</summary>
  IAtlasTestsAffectedQuery = interface
    ['{2F9A4C61-7B3D-4E58-A0C6-D81B5E7F3A92}']
    /// <summary>Betroffene Tests aller Änderungen im Arbeitsbereich von AFileName gegenüber der Vorgabe-Basis.
    /// </summary>
    function OfWorkspace(const AFileName: string): TAtlasAffectedTests;
    /// <summary>Betroffene Tests nur der Dateien AFiles (nicht leer) seit dem letzten Commit (#1775).</summary>
    function OfFiles(const AFiles: TArray<string>): TAtlasAffectedTests;
  end;

  /// <summary>Übernimmt AEdit als Aktion AAction; APolicy für nicht geöffnete Dateien.</summary>
  TAtlasTestsApplyEditFunc = reference to function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
    const AAction: string): TAtlasWorkspaceEditResult;
  /// <summary>Vorschau von AEdit; True, wenn der Benutzer übernimmt.</summary>
  TAtlasTestsConfirmEditFunc = reference to function(const ATitle, AHint, AApply: string;
    const AEdit: TLspWorkspaceEdit): Boolean;

  /// <summary>Startparameter von AProject vorübergehend über AParameters setzen und „Start“ (mit ADebugger im
  /// Debugger) auslösen; False mit Grund.</summary>
  TAtlasTestsRunTemporaryFunc = reference to function(const AProject: string;
    const AParameters: TFunc<string, string>; ADebugger: Boolean; out AReason: string): Boolean;
  /// <summary>Vorübergehende Startparameter zurückstellen; AChanged: während des Laufs geändert, sie bleiben.
  /// </summary>
  TAtlasTestsEndTemporaryFunc = reference to function(const AProject: string; out AChanged: Boolean): Boolean;

  /// <summary>Zuletzt rechts geklickte Zeile (ab 0) der Rinne in AFileName; einmal lesbar, False ohne.</summary>
  TAtlasTestsTakeLineFunc = reference to function(const AFileName: string; out ALine: Integer): Boolean;

  /// <summary>Ergebnis eines Laufs von AProject in die Projekt-Zusammenfassung schreiben (#69).</summary>
  TAtlasTestsRecordProc = reference to procedure(const AProject: string; const ATests: TAtlasProjectTests);

  /// <summary>Erzeugt den Prozessläufer eines Laufs; ACancelled wird während des Laufs gefragt.</summary>
  TAtlasTestsRunnerFactory = reference to function(ACancelled: TFunc<Boolean>): IAtlasVcsRunner;

  /// <summary>Marken hinter dem Zeilenende, wie der Host sie zeichnen soll.</summary>
  TAtlasTestsLensModels = record
    /// <summary>„Test ausführen“ (#69, #585).</summary>
    Tests: IAtlasTestsLensModel;
    /// <summary>„getestet von“ (#1778).</summary>
    CoveredBy: IAtlasTestsLensModel;
    /// <summary>„n von m Methoden getestet“ (#1783).</summary>
    Untested: IAtlasTestsLensModel;
  end;

  /// <summary>Dienste von Base; die Shell setzt sie.</summary>
  TAtlasTestsHostServices = record
    Message: TProc<string>;
    Warning: TProc<string>;
    ShowMessages: TProc;
    /// <summary>Scope des Moduls; nil, solange es nicht angemeldet ist.</summary>
    ScopeOf: TFunc<IAtlasModuleScope>;
    /// <summary>Läuft eine Sitzung des Servers?</summary>
    ServerReady: TFunc<Boolean>;
    /// <summary>Betroffene Tests aus der laufenden Sitzung; nil ohne Server.</summary>
    AffectedTests: TFunc<IAtlasTestsAffectedQuery>;
    /// <summary>Pfad des Atlas-Servers (Hook pre-commit, #1353).</summary>
    ServerPath: TFunc<string>;
    RunServerCommand: TAtlasTestsServerCommandFunc;
    RunRequest: TAtlasTestsServerRequestFunc;
    /// <summary>Läuft ein Build des Benutzers oder auf Auftrag?</summary>
    Compiling: TFunc<Boolean>;
    PopupArea: TFunc<TRect>;
    ExecuteCommand: TProc<string>;
    SetStatusItem: TProc<TAtlasStatusExtra>;
    /// <summary>Ordner der Projekt-Zusammenfassungen von Base.</summary>
    SummaryFolder: TFunc<string>;
    RecordTests: TAtlasTestsRecordProc;
    /// <summary>Schlüssel eines Projekts (Dateiname ohne Endung) wie in der Projekt-Zusammenfassung.</summary>
    ProjectKey: TFunc<string, string>;
    /// <summary>Versionsverwaltung des Ordners (Einstellungen von Base); nil ohne.</summary>
    VcsForFolder: TFunc<string, IAtlasVersionControl>;
    ApplyEdit: TAtlasTestsApplyEditFunc;
    ConfirmEdit: TAtlasTestsConfirmEditFunc;
    /// <summary>Text der Datei: Puffer der IDE, sonst Platte.</summary>
    CurrentText: TFunc<string, string>;
    /// <summary>Beiträge laufender Module unter einer Interface-Kennung.</summary>
    Contributions: TFunc<TGUID, TArray<IInterface>>;
    /// <summary>Projekt des Kontextmenüs der Projektverwaltung; '' ohne.</summary>
    SelectedProject: TFunc<string>;
    /// <summary>Gewählte Units im Kontextmenü der Projektverwaltung; nil ohne.</summary>
    SelectedUnits: TFunc<TArray<string>>;
    /// <summary>Dateien aller Projekte der Projektgruppe.</summary>
    GroupFiles: TFunc<TArray<string>>;
    /// <summary>Zeilen einer Datei von der Platte; nil, wenn sie fehlt oder sich nicht lesen lässt.</summary>
    DiskLines: TFunc<string, TArray<string>>;
    /// <summary>Die IDE (Projekte, Editor, Rückfragen, Meldungsansicht, Debugger).</summary>
    Ide: IAtlasTestsIde;
    RunTemporary: TAtlasTestsRunTemporaryFunc;
    EndTemporary: TAtlasTestsEndTemporaryFunc;
    TakeGutterLine: TAtlasTestsTakeLineFunc;
    /// <summary>Rinne des Editors neu zeichnen.</summary>
    InvalidateGutter: TProc;
    /// <summary>Dialoge des Features.</summary>
    Dialogs: IAtlasTestsDialogs;
    /// <summary>Andockfenster „Atlas-Tests“.</summary>
    ExplorerWindow: IAtlasTestsExplorerWindow;
    /// <summary>Fenster der Suchen nach Commit und Block (#3932, #4003).</summary>
    BreakingWindows: IAtlasBreakingWindows;
    /// <summary>Marken hinter dem Zeilenende zeichnen, bis HideLenses kommt.</summary>
    ShowLenses: TProc<TAtlasTestsLensModels>;
    /// <summary>Marken hinter dem Zeilenende wegnehmen und die Modelle loslassen.</summary>
    HideLenses: TProc;
    NewRunner: TAtlasTestsRunnerFactory;
    /// <summary>Neue Quelle für Spuren in der Registry (#2625).</summary>
    NewRegistryTraces: TFunc<IAtlasTraceSource>;
  end;

implementation

{ TAtlasTestsServerRequest }

class function TAtlasTestsServerRequest.Create(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal;
  const ACancelled: TFunc<Boolean>): TAtlasTestsServerRequest;
begin
  Result := Default(TAtlasTestsServerRequest);
  Result.Method := AMethod;
  Result.ParamsJson := AParamsJson;
  Result.TimeoutMs := ATimeoutMs;
  Result.Cancelled := ACancelled;
end;

end.
