/// <summary>Bereich „Projekt für Atlas einrichten“ in der IDE: Quelle der Karte und Bereich atlas.setup.</summary>
/// <remarks>
/// Bereich „&lt;Projekt&gt; für Atlas einrichten“ in der IDE (#759): Quelle des
/// Bereichs (IAtlasSetupSource) und Bereich atlas.setup der Willkommensseite.
/// - Ziel ist das aktive Projekt; ohne offenes Projekt das oberste nicht
///   ausgeblendete der Liste „Wieder öffnen“ (kann eine Projektgruppe sein).
///   Ein noch nie gespeichertes Projekt hat keine Karte.
/// - Schritt 2 „atlas.json anlegen“: Vorlage aus dem Ordner Vorlagen der
///   Installation (sonst die eingebaute Fassung), vorher gegen
///   atlas.schema.json geprüft und im Dialog gezeigt; geschrieben als UTF-8
///   ohne BOM mit CRLF neben die .dproj bzw. .groupproj. Eine vorhandene
///   atlas.json oder delphi-lsp.json wird nie überschrieben.
/// - Schritt 3 „Baseline erzeugen“: derselbe Weg wie „Baseline des Projekts
///   aktualisieren“ (#97, atlas.updateBaseline, die Komposition reicht ihn
///   herein); danach stehen die neuen Treffer der Zusammenfassung auf 0.
/// - Schritt 4 „Suchpfade und Defines prüfen“: Projektkontext der aktiven
///   Konfiguration (#396), Dateien des Projekts und .dproj im Hintergrund
///   (Atlas.IDE.Welcome.Core.PathCheck); das Ergebnis kommt in den Abschnitt
///   "setup" der Projekt-Zusammenfassung. Ein Klick öffnet die Projektoptionen.
///   $(…) in Suchpfaden löst TAtlasIdeProjectContext.Macros auf (IDE vor
///   Prozess); bleibt ein Makro unbekannt, fällt der Pfad weg und die Funde
///   gelten als unsicher (mit dem Makro in der Karte).
///   Projektgruppe: Ist eine Gruppe mit mehreren Projekten geöffnet (oder das
///   Ziel eine .groupproj), läuft die Prüfung für jedes ihrer Projekte; die
///   Funde stehen je Projekt in dessen Zusammenfassung, die Karte fasst sie
///   zusammen (TAtlasWelcomeSetup.Combined).
/// - „Für dieses Projekt nicht mehr fragen“ steht ebenfalls dort
///   ("setup.dismissed") und gilt dauerhaft; der Befehl „Projekt für Atlas
///   einrichten“ (Atlas.ProjectSetup) hebt es auf.
/// - „Neu mit Atlas“: die Komposition reicht das Erzeugen-Menü mit den
///   Dateivorlagen herein (Atlas.ToolsApi.Generate.NewFile).
/// - welcomePage.projectSetup aus: kein Bereich, kein Befehl; mit
///   welcomePage.newFromTemplate aus fehlen nur die Knöpfe „Neu mit Atlas“.
/// Jeder Schritt läuft nur auf Klick. Meldungen mit Pfaden nur in die
/// Meldungsansicht; ins Protokoll kommt nur, was ohne Pfade auskommt.
/// Pfadprüfung, Gruppen und Lesen von Dateien: Atlas.IDE.Welcome.Adapters.Setup.Internals.Paths.</remarks>
unit Atlas.IDE.Welcome.Adapters.Setup;

interface

uses
  Atlas.Plugin.Projects.Setup,
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.GenerateMenu.FileTemplates,
  Atlas.IDE.Welcome.Core.ProjectSetup,
  Atlas.IDE.Welcome.Adapters.Setup.Internals.Paths,
  Atlas.IDE.Welcome.Core.ProjectEvents,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Access;

type
  /// <summary>Titel der Karte ACard.</summary>
  TAtlasSetupTitle = reference to function(const ACard: TAtlasSetupCard): string;

  /// <summary>Name der Vorlage ATemplate.</summary>
  TAtlasSetupTemplateCaption = reference to function(ATemplate: TAtlasSetupTemplate): string;

  /// <summary>Zeigt den Text AText der Vorlage ATemplate für AConfigName vor dem Anlegen; True zum Anlegen.</summary>
  TAtlasSetupConfirm = reference to function(const AConfigName, AProjectName, ATemplate, AText: string): Boolean;

  /// <summary>Was die Komposition der Karte mitgibt.</summary>
  TAtlasIdeSetupHooks = record
    /// <summary>atlas.updateBaseline (#97); nil = ohne Wirkung.</summary>
    StartBaseline: TAtlasSetupBaselineStart;
    /// <summary>Erzeugen-Menü mit den Dateivorlagen; nil = ohne Wirkung.</summary>
    NewFile: TAtlasSetupNewFile;
    TitleText: TAtlasSetupTitle;
    TemplateCaption: TAtlasSetupTemplateCaption;
    /// <summary>Vorschau der atlas.json.</summary>
    Confirm: TAtlasSetupConfirm;
  end;

  TAtlasIdeSetup = class(TInterfacedObject, IAtlasSetupSource)
  public const
    /// <summary>Reihenfolge außerhalb des Atlas-Layouts: vor „Projekte“.</summary>
    cOrder = 15;
  private type
    /// <summary>Baseline-Lauf dieser Sitzung (gilt nur für sein Projekt).</summary>
    TBaselineRun = record
      Project: string;
      Run: TAtlasSetupRun;
      Started: UInt64;
      Total: Integer;
      Files: Integer;
      Error: string;
    end;

    /// <summary>Pfadprüfung dieser Sitzung (gilt nur für ihr Projekt).</summary>
    TPathsRun = record
      Project: string;
      Run: TAtlasSetupRun;
      Started: UInt64;
      Error: string;
    end;
  private
    // Regeln, Bereiche und Einstellungen; reicht die Shell herein.
    FPage: TAtlasPageAccess;
    FMessage: TAtlasMessageSink;
    FHooks: TAtlasIdeSetupHooks;
    FStarted: Boolean;
    FTitle: string;
    FShown: Boolean;
    FListener: Integer;
    FQueued: Boolean;
    /// <summary>Meldet ein anderes aktives Projekt und geöffnete oder geschlossene Projekte, statt jede Sekunde
    /// mit Dateizugriffen im Hauptthread zu vergleichen.</summary>
    FEvents: TAtlasIdeSetupProjectEvents;
    FWatched: string;
    FBaseline: TBaselineRun;
    FPaths: TPathsRun;
    FThread: TThread;
    /// <summary>Ziel der Karte kann sich geändert haben: neu bestimmen.</summary>
    procedure TargetMayChange;
    /// <summary>„Projekte“ geändert: Ziel einmal über die Nachrichtenschleife neu bestimmen.</summary>
    procedure ProjectsChanged(const AId: string);
    /// <summary>Baseline für AProject fertig: Ergebnis in die Karte und die Zusammenfassung.</summary>
    procedure BaselineFinished(const AProject: string; ASucceeded: Boolean; ATotal, AFiles: Integer;
      const AError: string);
    /// <summary>Pfadprüfung für AProject fertig: Funde zählen und in die Karte schreiben.</summary>
    procedure PathsFinished(const AProject: string; const ARuns: TArray<TAtlasSetupPathRun>);
    /// <summary>Karte zeigen: Bereich aktiv und Karte sichtbar?</summary>
    function ShouldShow: Boolean;
  public
    /// <summary>APage: Regeln, Bereiche und Einstellungen; AMessage: Zeile in die Meldungsansicht; AHooks: Baseline,
    /// Dateivorlagen, Texte und Vorschau.</summary>
    constructor Create(const APage: TAtlasPageAccess; const AMessage: TProc<string>;
      const AHooks: TAtlasIdeSetupHooks);
    destructor Destroy; override;
    /// <summary>Bereich, Fabrik und Beobachter anmelden.</summary>
    procedure Start;
    /// <summary>Alles abmelden (beim Entladen); wartet kurz auf eine laufende Prüfung.</summary>
    procedure Stop;
    /// <summary>Nach geänderten Einstellungen, Projekten oder Schritten: Titel, Sichtbarkeit und Inhalt neu.
    /// </summary>
    procedure Refresh;
    /// <summary>Anmeldung des Bereichs „Projekt einrichten“ mit Titel, Spalte und Schalter.</summary>
    function Section: TAtlasWelcomeSection;
    /// <summary>Befehl „Projekt für Atlas einrichten“: hebt „nicht mehr fragen“ für das Ziel auf.</summary>
    procedure Ask;
    /// <summary>welcomePage.enabled und welcomePage.projectSetup an?</summary>
    function Active: Boolean;
    { IAtlasSetupSource }
    /// <inheritdoc/>
    function Card: TAtlasSetupCard;
    /// <inheritdoc/>
    procedure CreateConfig(ATemplate: TAtlasSetupTemplate);
    /// <inheritdoc/>
    procedure StartBaseline;
    /// <inheritdoc/>
    procedure CheckPaths;
    /// <inheritdoc/>
    procedure OpenOptions;
    /// <inheritdoc/>
    procedure OpenProject;
    /// <inheritdoc/>
    procedure Dismiss;
    /// <inheritdoc/>
    procedure NewFile(AKind: TAtlasNewFileKind);
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Projects.Summary,
  Atlas.Plugin.Projects.Baseline,
  Atlas.IDE.Welcome.Core.Texts,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Vcl.Diagnostics.Edition,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.Welcome.Adapters.Setup.Internals.Template,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.Plugin.Settings.Access;

{ Hilfen }

function FileThere(const AFileName: string): Boolean;
begin
  Result := FileExists(AFileName);
end;

/// <summary>Projektdatei eines Eintrags aus „Wieder öffnen“; '' fehlt sie oder ist sie ausgeblendet.</summary>
function RecentTarget(const ARecent: string): string;
var
  mSummary: TAtlasProjectSummary;
begin
  Result := TAtlasIdeProjectSummaries.ProjectFileOf(ARecent);
  // „Aus Liste entfernen“ (#592) gilt auch hier.
  if not FileExists(Result) or (TAtlasProjectSummaries.Load(TAtlasIdeProjectSummaries.Folder, Result, mSummary) and
    mSummary.Hidden) then
  begin
    Result := '';
  end;
end;

/// <summary>Ziel der Karte; AOpen = es ist in der IDE geöffnet. '' ohne Projekt.</summary>
function Target(ASelf: TAtlasIdeSetup; out AOpen: Boolean): string;
var
  mProject: IOTAProject;
  mRecent: string;
begin
  Result := '';
  AOpen := False;
  mProject := GetActiveProject;
  if mProject <> nil then
  begin
    // Noch nie gespeichert: kein Ordner für atlas.json, keine Karte.
    Result := TAtlasIdeProjectSummaries.ProjectFileOf(mProject.FileName);
    AOpen := FileExists(Result);
    if not AOpen then
    begin
      Result := '';
    end;
    Exit;
  end;
  try
    for mRecent in ASelf.FPage.Projects.Closed() do
    begin
      Result := RecentTarget(mRecent);
      if Result <> '' then
      begin
        AOpen := TAtlasIdeSetupPaths.OpenProjectOf(Result) <> nil;
        Exit;
      end;
    end;
  except
    // Registry nicht lesbar: ohne Ziel statt eines Fehlers in der Willkommensseite.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.WelcomePage, E);
  end;
  Result := '';
end;

/// <summary>Ziel der Karte; '' mit Meldung, wenn es keins gibt.</summary>
function TargetOrReport(ASelf: TAtlasIdeSetup; out AOpen: Boolean): string;
begin
  Result := Target(ASelf, AOpen);
  if Result = '' then
  begin
    ASelf.FMessage.Say(TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.WelcomeSetupNoProject));
  end;
end;

/// <summary>Dateien neben AProject und Abschnitte der Zusammenfassung.</summary>
function FactsOf(const AProject: string; out ASummary: TAtlasProjectSummary): TAtlasSetupFacts;
begin
  Result := Default(TAtlasSetupFacts);
  Result.Setup := TAtlasProjectSetup.Empty;
  ASummary := TAtlasProjectSummary.Create(AProject);
  if AProject = '' then
  begin
    Exit;
  end;
  Result.Project := AProject;
  Result.ConfigExists := TAtlasProjectSetups.ExistingConfig(AProject, FileThere) <> '';
  Result.BaselineExists := TAtlasProjectBaselines.FileIn(ExtractFileDir(AProject),
    function(const AFileName: string): Boolean
    begin
      Result := FileExists(AFileName);
    end) <> '';
  if TAtlasProjectSummaries.Load(TAtlasIdeProjectSummaries.Folder, AProject, ASummary) then
  begin
    Result.Setup := ASummary.Setup;
  end;
end;

/// <summary>Projektgruppe: Prüfung je Projekt, die Karte fasst sie zusammen.</summary>
procedure CombineGroup(var ACard: TAtlasSetupCard; const AMembers: TArray<string>);
var
  mOther: TAtlasProjectSummary;
  mMember: string;
  mItem: TAtlasSetupMember;
  mCombined: TArray<TAtlasSetupMember>;
begin
  mCombined := nil;
  for mMember in AMembers do
  begin
    mItem.Project := mMember;
    mItem.Setup := TAtlasProjectSetup.Empty;
    if TAtlasIdeSetupPaths.SameProject(mMember, ACard.Project) then
    begin
      mItem.Setup := ACard.Facts.Setup;
    end
    else if TAtlasProjectSummaries.Load(TAtlasIdeProjectSummaries.Folder, mMember, mOther) then
    begin
      mItem.Setup := mOther.Setup;
    end;
    mCombined := mCombined + [mItem];
  end;
  ACard.GroupProjects := Length(AMembers);
  ACard.Facts.Setup := TAtlasWelcomeSetup.Combined(ACard.Project, ACard.Facts.Setup, mCombined, ACard.GroupChecked);
end;

/// <summary>Läufe dieser Sitzung gelten nur für ihr Projekt.</summary>
procedure AddRuns(ASelf: TAtlasIdeSetup; var ACard: TAtlasSetupCard);
begin
  if TAtlasIdeSetupPaths.SameProject(ASelf.FBaseline.Project, ACard.Project) then
  begin
    ACard.Baseline := ASelf.FBaseline.Run;
    ACard.BaselineStarted := ASelf.FBaseline.Started;
    ACard.BaselineTotal := ASelf.FBaseline.Total;
    ACard.BaselineFiles := ASelf.FBaseline.Files;
    ACard.BaselineError := ASelf.FBaseline.Error;
  end;
  if TAtlasIdeSetupPaths.SameProject(ASelf.FPaths.Project, ACard.Project) then
  begin
    ACard.Paths := ASelf.FPaths.Run;
    ACard.PathsStarted := ASelf.FPaths.Started;
    ACard.PathsError := ASelf.FPaths.Error;
  end;
end;

/// <summary>False mit Meldung, wenn es neben AProject schon eine atlas.json gibt.</summary>
function ConfigMissing(ASelf: TAtlasIdeSetup; const AProject: string): Boolean;
var
  mExisting: string;
begin
  mExisting := TAtlasProjectSetups.ExistingConfig(AProject, FileThere);
  Result := mExisting = '';
  if not Result then
  begin
    ASelf.FMessage.Say(TAtlasWelcomeHostStrings.Fmt(TAtlasWelcomeHostTextId.WelcomeSetupConfigExists,
      [mExisting]));
    ASelf.Refresh;
  end;
end;

/// <summary>atlas.json schreiben: UTF-8 ohne BOM, wie atlas.json im Repository; atomar.</summary>
function WriteConfig(ASelf: TAtlasIdeSetup; const AConfigFile, AText: string): Boolean;
begin
  Result := True;
  try
    TAtlasDataFile.Write(AConfigFile, AText);
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Einrichtung: atlas.json nicht geschrieben (' + E.ClassName + ')');
      ASelf.FMessage.Say(TAtlasWelcomeHostStrings.Fmt(TAtlasWelcomeHostTextId.WelcomeSetupConfigFailed,
        [AConfigFile,
        E.Message]));
      Result := False;
    end;
  end;
end;

/// <summary>Ziel für einen Schritt, der das geöffnete Projekt braucht; ist es zu, wird es geöffnet und das
/// Ergebnis ist ''.</summary>
function OpenTarget(ASelf: TAtlasIdeSetup): string;
var
  mOpen: Boolean;
begin
  Result := '';
  mOpen := False;
  if ASelf.Active then
  begin
    Result := TargetOrReport(ASelf, mOpen);
  end;
  if (Result <> '') and (not mOpen or (TAtlasIdeSetupPaths.OpenProjectOf(Result) = nil)) then
  begin
    ASelf.OpenProject;
    Result := '';
  end;
end;

/// <summary>Im Hauptthread: Optionen der aktiven Konfiguration, Dateien und Makros; bei einer Gruppe je Projekt.
/// </summary>
function JobsFor(ASelf: TAtlasIdeSetup; const AProject: string): TArray<TAtlasSetupPathJob>;
var
  mMember: string;
  mIde: IOTAProject;
begin
  Result := nil;
  for mMember in TAtlasIdeSetupPaths.GroupOf(ASelf.FPage.Saved, AProject) do
  begin
    mIde := TAtlasIdeSetupPaths.OpenProjectOf(mMember);
    if mIde <> nil then
    begin
      Result := Result + [TAtlasIdeSetupPaths.JobOf(mIde)];
    end;
  end;
  if Length(Result) = 0 then
  begin
    Result := [TAtlasIdeSetupPaths.JobOf(TAtlasIdeSetupPaths.OpenProjectOf(AProject))];
  end;
end;

/// <summary>Im Hintergrund: Pfade auflösen, .dproj und alle Dateien lesen, ein Projekt nach dem anderen; nil beim
/// Entladen.</summary>
function RunJobs(const AJobs: TArray<TAtlasSetupPathJob>; out ARuns: TArray<TAtlasSetupPathRun>): Boolean;
var
  mJob: TAtlasSetupPathJob;
begin
  ARuns := nil;
  for mJob in AJobs do
  begin
    if TAtlasShutdown.Signalled then
    begin
      Exit(False);
    end;
    ARuns := ARuns + [TAtlasIdeSetupPaths.Run(mJob)];
  end;
  Result := not TAtlasShutdown.Signalled;
end;

/// <summary>Funde des Projekts in dessen Zusammenfassung; die Karte einer Gruppe fasst sie zusammen.</summary>
procedure StoreRun(const ARun: TAtlasSetupPathRun; AStamp: TDateTime; var ATotals: TAtlasSetupPathTotals);
var
  mRun: TAtlasSetupPathRun;
begin
  // Kopie: Der Parameter darf nicht in die anonyme Methode.
  mRun := ARun;
  TAtlasProjectSummaries.Update(TAtlasIdeProjectSummaries.Folder, mRun.Project,
    procedure(var ASummary: TAtlasProjectSummary)
    begin
      ASummary.Setup := TAtlasWelcomeSetup.Checked(ASummary.Setup, mRun.Project, mRun.Check, AStamp);
    end);
  ATotals.Add(mRun.Check);
end;

{ TAtlasIdeSetup }

constructor TAtlasIdeSetup.Create(const APage: TAtlasPageAccess; const AMessage: TProc<string>;
  const AHooks: TAtlasIdeSetupHooks);
begin
  inherited Create;
  FPage := APage;
  FMessage := TAtlasMessageSink.Create(AMessage);
  FHooks := AHooks;
  FListener := -1;
end;

destructor TAtlasIdeSetup.Destroy;
begin
  Stop;
  inherited;
end;

procedure TAtlasIdeSetup.TargetMayChange;
var
  mOpen: Boolean;
  mProject: string;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      // Anderes aktives Projekt in der Projektverwaltung: Karte für dieses Projekt.
      mProject := Target(Self, mOpen);
      if TAtlasIdeSetupPaths.SameProject(mProject, FWatched) then
      begin
        Exit;
      end;
      FWatched := mProject;
      Refresh;
    end);
end;

procedure TAtlasIdeSetup.ProjectsChanged(const AId: string);
var
  mKeep: IAtlasSetupSource;
begin
  // Nur auf „Projekte“: Ein eigenes Changed löst hier nichts aus (keine Schleife).
  if not FStarted or (AId <> TAtlasWelcomeIds.cProjects) or FQueued then
  begin
    Exit;
  end;
  FQueued := True;
  // Keep hält die Quelle, bis der Eintrag gelaufen ist.
  mKeep := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      if mKeep = nil then
      begin
        Exit;
      end;
      FQueued := False;
      Refresh;
    end);
end;

procedure TAtlasIdeSetup.BaselineFinished(const AProject: string; ASucceeded: Boolean; ATotal, AFiles: Integer;
  const AError: string);
var
  mStamp: TDateTime;
begin
  if not FStarted then
  begin
    Exit;
  end;
  if ASucceeded then
  begin
    mStamp := TAtlasIdeProjectSummaries.StampUtc;
    // Abnahme: Nach der Baseline sind die neuen Treffer 0 (alle stehen in der Baseline).
    TAtlasProjectSummaries.Update(TAtlasIdeProjectSummaries.Folder, AProject,
      procedure(var ASummary: TAtlasProjectSummary)
      begin
        TAtlasWelcomeSetup.BaselineWritten(ASummary.Rules, mStamp);
      end);
  end;
  if not TAtlasIdeSetupPaths.SameProject(FBaseline.Project, AProject) then
  begin
    Exit;
  end;
  FBaseline.Total := ATotal;
  FBaseline.Files := AFiles;
  FBaseline.Error := AError;
  FBaseline.Run := FPage.Cards.SetupFinished(ASucceeded);
  Refresh;
end;

procedure TAtlasIdeSetup.PathsFinished(const AProject: string; const ARuns: TArray<TAtlasSetupPathRun>);
var
  mRun: TAtlasSetupPathRun;
  mStamp: TDateTime;
  mError: string;
  mTotals: TAtlasSetupPathTotals;
begin
  if not FStarted then
  begin
    Exit;
  end;
  mError := '';
  mTotals := Default(TAtlasSetupPathTotals);
  mStamp := TAtlasIdeProjectSummaries.StampUtc;
  for mRun in ARuns do
  begin
    if mRun.Error = '' then
    begin
      StoreRun(mRun, mStamp, mTotals);
    end
    else if mError = '' then
    begin
      mError := mRun.Error;
    end;
  end;
  // Anonym: nur Zahlen, keine Pfade und keine Makronamen.
  TAtlasGuard.Log(Format('Einrichtung: %d Projekte, %d Dateien geprüft, %d Units fehlen, %d Defines ohne Quelle, ' +
    '%d davon unsicher', [Length(ARuns), mTotals.Files, mTotals.Units, mTotals.Defines, mTotals.Uncertain]));
  if TAtlasIdeSetupPaths.SameProject(FPaths.Project, AProject) then
  begin
    FPaths.Run := TAtlasSetupRun.Done;
    if mError <> '' then
    begin
      FPaths.Run := TAtlasSetupRun.Failed;
      FPaths.Error := TAtlasWelcomeHostStrings.Fmt(TAtlasWelcomeHostTextId.WelcomeSetupPathsFailed, [mError]);
    end;
  end;
  Refresh;
end;

function TAtlasIdeSetup.ShouldShow: Boolean;
begin
  Result := Active and Card.Visible;
end;

procedure TAtlasIdeSetup.Start;
begin
  FStarted := True;
  // Projekte geöffnet, geschlossen oder gebaut: Ziel und Schritte neu.
  if FListener < 0 then
  begin
    FListener := FPage.Sections.AddListener(
      procedure(AId: string)
      begin
        ProjectsChanged(AId);
      end);
  end;
  FTitle := '';
  if FEvents = nil then
  begin
    FEvents := TAtlasIdeSetupProjectEvents.Create(
      procedure
      begin
        TargetMayChange;
      end);
  end;
  Refresh;
end;

procedure TAtlasIdeSetup.Stop;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FStarted := False;
  FreeAndNil(FEvents);
  if FListener >= 0 then
  begin
    FPage.Sections.RemoveListener(FListener);
  end;
  FListener := -1;
  FPage.Sections.Remove(TAtlasWelcomeIds.cSetup);
  if FThread <> nil then
  begin
    // ReadText liest nach dem Abbruchsignal nichts mehr; die Prüfung endet gleich.
    TAtlasShutdown.WaitForThreads([FThread]);
    if FThread.Finished then
    begin
      FreeAndNil(FThread);
    end
    else
    begin
      TAtlasOverdueThreads.Adopt(FThread, HInstance);
      FThread := nil;
    end;
  end;
end;

procedure TAtlasIdeSetup.Refresh;
var
  mNext: TAtlasWelcomeSection;
  mShown: Boolean;
begin
  if not FStarted then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      mNext := Section;
      mShown := ShouldShow;
      case TAtlasWelcomeSetup.RefreshStep(mNext.Title, FTitle, mShown, FShown) of
        TAtlasSetupRefresh.Announce:
          begin
            // Titel mit dem Projektnamen (oder nach einem Sprachwechsel): neu anmelden; Add meldet allen
            // Beobachtern.
            FTitle := mNext.Title;
            FShown := mShown;
            FPage.Sections.Add(mNext);
          end;
        TAtlasSetupRefresh.Reorder:
          begin
            // Karte erscheint oder verschwindet: Die Willkommensseite ordnet neu.
            FShown := mShown;
            FPage.Sections.Changed;
          end;
        TAtlasSetupRefresh.Redraw:
          FPage.Sections.Changed(TAtlasWelcomeIds.cSetup);
      end;
    end);
end;

function TAtlasIdeSetup.Section: TAtlasWelcomeSection;
begin
  Result := TAtlasWelcomeSection.Create(TAtlasWelcomeIds.cSetup, FHooks.TitleText(Card), cOrder,
    TAtlasWelcomeColumn.Left,
    function: Boolean
    begin
      // Abnahme: Bei vollständiger Einrichtung (und ohne „Neu mit Atlas“) erscheint keine Karte.
      Result := FStarted and ShouldShow;
      FShown := Result;
    end);
end;

procedure TAtlasIdeSetup.Ask;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      Project: string;
      Open: Boolean;
    begin
      Project := TargetOrReport(Self, Open);
      if Project = '' then
      begin
        Exit;
      end;
      TAtlasProjectSummaries.Update(TAtlasIdeProjectSummaries.Folder, Project,
        procedure(var ASummary: TAtlasProjectSummary)
        begin
          ASummary.Setup.Dismissed := False;
          ASummary.Setup.DismissedAt := 0;
        end);
      Refresh;
    end);
end;

function TAtlasIdeSetup.Active: Boolean;
begin
  Result := TAtlasSettings.Current.WelcomePage and FPage.Settings.Current().WelcomePageProjectSetup;
end;

function TAtlasIdeSetup.Card: TAtlasSetupCard;
var
  mOpen: Boolean;
  mSummary: TAtlasProjectSummary;
  mMembers: TArray<string>;
begin
  Result := TAtlasSetupCard.Empty;
  if not FStarted or not Active then
  begin
    Exit;
  end;
  Result.ShowNew := TAtlasWelcomeSetup.ShowNew(True, FPage.Settings.Current().WelcomePageNewFromTemplate,
    GetActiveProject <> nil);
  Result.Project := Target(Self, mOpen);
  if Result.Project = '' then
  begin
    Exit;
  end;
  Result.ProjectOpen := mOpen;
  Result.ProjectName := TAtlasWelcomeSetup.NameOf(Result.Project);
  Result.Facts := FactsOf(Result.Project, mSummary);
  mMembers := TAtlasIdeSetupPaths.GroupOf(FPage.Saved, Result.Project);
  if Length(mMembers) > 0 then
  begin
    CombineGroup(Result, mMembers);
  end;
  Result.ConfigName := ExtractFileName(TAtlasProjectSetups.ExistingConfig(Result.Project, FileThere));
  Result.ShowCard := TAtlasWelcomeSetup.ShowCard(True, Result.Facts);
  if TAtlasIdeEdition.CommandLineMissing then
  begin
    Result.Edition := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.EditionSetupLine);
  end;
  if mSummary.Rules.Known then
  begin
    Result.BaselineNewHits := mSummary.Rules.NewHits;
  end;
  AddRuns(Self, Result);
end;

procedure TAtlasIdeSetup.CreateConfig(ATemplate: TAtlasSetupTemplate);
var
  mTemplate: TAtlasSetupTemplate;
begin
  mTemplate := ATemplate;
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      mProject, mText, mConfigFile: string;
      mOpen: Boolean;
    begin
      if not Active then
      begin
        Exit;
      end;
      mProject := TargetOrReport(Self, mOpen);
      if (mProject = '') or not ConfigMissing(Self, mProject) or
        not TAtlasIdeSetupTemplate.TextOf(FMessage, mTemplate, FHooks.TemplateCaption(mTemplate), mText) then
      begin
        Exit;
      end;
      mConfigFile := TAtlasProjectSetups.ConfigTarget(mProject);
      // Während der Vorschau angelegt (etwa im Editor): nicht überschreiben.
      if not FHooks.Confirm(ExtractFileName(mConfigFile), ExtractFileName(mProject),
        FHooks.TemplateCaption(mTemplate), mText) or not ConfigMissing(Self, mProject) or
        not WriteConfig(Self, mConfigFile, mText) then
      begin
        Exit;
      end;
      TAtlasGuard.Log('Einrichtung: atlas.json angelegt (Vorlage ' + TAtlasProjectSetups.TemplateId(mTemplate) + ')');
      FMessage.Say(TAtlasWelcomeHostStrings.Fmt(TAtlasWelcomeHostTextId.WelcomeSetupConfigWritten,
        [mConfigFile]));
      // Abnahme: Schritt 2 ist danach abgehakt.
      Refresh;
    end);
end;

procedure TAtlasIdeSetup.StartBaseline;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      mProject, mReason: string;
      mKeep: IAtlasSetupSource;
    begin
      if not Assigned(FHooks.StartBaseline) then
      begin
        Exit;
      end;
      mProject := OpenTarget(Self);
      if (mProject = '') or ((FBaseline.Run = TAtlasSetupRun.Running) and
        TAtlasIdeSetupPaths.SameProject(FBaseline.Project, mProject)) then
      begin
        Exit;
      end;
      FBaseline := Default(TBaselineRun);
      FBaseline.Project := mProject;
      // Keep hält die Quelle bis zur Antwort des Servers.
      mKeep := Self;
      mReason := FHooks.StartBaseline(mProject,
        procedure(ASucceeded: Boolean; ATotal, AFiles: Integer; const AError: string)
        begin
          if mKeep <> nil then
          begin
            BaselineFinished(mProject, ASucceeded, ATotal, AFiles, AError);
          end;
        end);
      if mReason <> '' then
      begin
        FBaseline.Run := TAtlasSetupRun.Failed;
        FBaseline.Error := mReason;
      end
      else
      begin
        FBaseline.Run := TAtlasSetupRun.Running;
        FBaseline.Started := TThread.GetTickCount64;
      end;
      Refresh;
    end);
end;

procedure TAtlasIdeSetup.CheckPaths;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      mProject: string;
      mJobs: TArray<TAtlasSetupPathJob>;
      mKeep: IAtlasSetupSource;
    begin
      mProject := OpenTarget(Self);
      if (mProject = '') or ((FThread <> nil) and not FThread.Finished) then
      begin
        Exit;
      end;
      FreeAndNil(FThread);
      mJobs := JobsFor(Self, mProject);
      FPaths := Default(TPathsRun);
      FPaths.Project := mProject;
      FPaths.Run := TAtlasSetupRun.Running;
      FPaths.Started := TThread.GetTickCount64;
      Refresh;
      // Keep hält die Quelle, bis das Ergebnis im Hauptthread angekommen ist.
      mKeep := Self;
      FThread := TThread.CreateAnonymousThread(
        procedure
        var
          mRuns: TArray<TAtlasSetupPathRun>;
        begin
          if not RunJobs(mJobs, mRuns) then
          begin
            Exit;
          end;
          TAtlasMainThread.Queue(TAtlasFeature.WelcomePage,
            procedure
            begin
              if mKeep <> nil then
              begin
                PathsFinished(mProject, mRuns);
              end;
            end);
        end);
      FThread.FreeOnTerminate := False;
      FThread.Start;
    end);
end;

procedure TAtlasIdeSetup.OpenOptions;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      Project: string;
      Open: Boolean;
      Ide: IOTAProject;
    begin
      Project := Target(Self, Open);
      Ide := TAtlasIdeSetupPaths.OpenProjectOf(Project);
      if Ide = nil then
      begin
        OpenProject;
        Exit;
      end;
      // Dialog „Projektoptionen“ der IDE (Suchpfade unter Delphi-Compiler, Defines unter Bedingungen).
      if Ide.ProjectOptions <> nil then
      begin
        Ide.ProjectOptions.EditOptions;
      end;
      Refresh;
    end);
end;

procedure TAtlasIdeSetup.OpenProject;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      Project: string;
      Open: Boolean;
      Actions: IOTAActionServices;
    begin
      Project := TargetOrReport(Self, Open);
      if (Project <> '') and not Open and Supports(BorlandIDEServices, IOTAActionServices, Actions) then
      begin
        TAtlasGuard.RunIde(
          procedure
          begin
            Actions.OpenProject(Project, True);
          end);
      end;
    end);
end;

procedure TAtlasIdeSetup.Dismiss;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      Project: string;
      Open: Boolean;
      Stamp: TDateTime;
    begin
      Project := Target(Self, Open);
      if Project = '' then
      begin
        Exit;
      end;
      Stamp := TAtlasIdeProjectSummaries.StampUtc;
      // Abnahme: „Nicht mehr fragen“ wirkt dauerhaft (Projekt-Zusammenfassung, nicht die Sitzung).
      TAtlasProjectSummaries.Update(TAtlasIdeProjectSummaries.Folder, Project,
        procedure(var ASummary: TAtlasProjectSummary)
        begin
          ASummary.Setup.Known := True;
          ASummary.Setup.Dismissed := True;
          ASummary.Setup.DismissedAt := Stamp;
        end);
      Refresh;
    end);
end;

procedure TAtlasIdeSetup.NewFile(AKind: TAtlasNewFileKind);
var
  mKind: TAtlasNewFileKind;
begin
  mKind := AKind;
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      // Abnahme: newFromTemplate aus schaltet nur die Knöpfe ab, projectSetup aus alles.
      if not Active or not FPage.Settings.Current().WelcomePageNewFromTemplate or not Assigned(FHooks.NewFile) then
      begin
        Exit;
      end;
      FHooks.NewFile(mKind);
    end);
end;

end.
