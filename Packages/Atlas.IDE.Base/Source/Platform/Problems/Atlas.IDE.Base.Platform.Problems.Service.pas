/// <summary>Fenster „Atlas-Prüfung“, IDE-Seite: füllt den Frame aus demselben Speicher wie Wellenlinien und
/// Hover.</summary>
/// <remarks>
/// Fenster „Atlas-Prüfung“ (#909), IDE-Seite: füllt den Frame aus demselben
/// Speicher wie Wellenlinien und Hover (TAtlasProblemsController.Current);
/// es gibt keine zweite Prüfung. Ein Zeitgeber (250 ms) baut die Liste nur
/// neu, wenn sich Speicher, Bereich oder obere Datei geändert haben, und nur
/// bei sichtbarem Fenster. Bereich „Projekt“ = Dateien des aktiven bzw. des
/// gewählten Einzelprojekts (#1843), „Projektgruppe“ = Dateien aller Projekte
/// der Gruppe (TAtlasIdeProblemFiles; workspace/diagnostic liefert die
/// ungeöffneten Units im Hintergrund), „aktuelle Datei“ = oberer Editor. Der
/// Takt gibt dem Frame die Projekte der Gruppe für die Bereichsliste.
/// Zeilentext ungeöffneter Dateien liest TAtlasFindingLines in einem eigenen
/// Thread von der Platte und hält ihn je Datei und Änderungszeit; bis er da
/// ist, bleibt die Spalte „Zeile“ leer, und der nächste Takt baut die Datei mit
/// ihm neu. Vorher las jeder Neuaufbau im Hauptthread (Hänger von Sekunden).
/// Statuszeile: Anzahl Befunde und Dateien, letzte Prüfung (Datei, Dauer,
/// Uhrzeit, TAtlasProblemsController.LastCheck) und „a von b Units geprüft“
/// für das Projekt. Rechts „Live“ bzw. „Angehalten“ nach problems.live.
/// Aktionen: Springen (TAtlasIdeNavigation), Schnellkorrektur über die
/// Code-Aktion mit Kennung (Hook ApplyTagged, Rules.CodeActions),
/// „Regel erklären“ zeigt den Katalogtext (Hook Command,
/// atlas.server.settingsCatalog im Hintergrund, #874). „Regel einstellen…“,
/// „Für diese Zeile unterdrücken“ und „Regel abschalten“ liefert das Modul
/// Prüfregeln (Hooks.Rules, #1755); ohne Modul fehlen die Einträge. „Alle sicheren Treffer
/// von &lt;Regel&gt; korrigieren …“ (#1352) bietet das Modul Prüfregeln über
/// IAtlasBulkFixer an (#1455); ohne laufendes Modul fehlt der Eintrag. „Als Auftrag für KI-Assistenten
/// kopieren“ (#2570) schickt die Argumente des Fensters (markierte Befunde) an atlas.server.findingsPrompt (Hook
/// Command); den Text legt das Fenster in die Zwischenablage, gemeldet wird in der Meldungsansicht.
/// Markierung folgt dem Cursor (problems.window.followCursor); F8/Umschalt+F8
/// gehen bei sichtbarem Fenster durch dessen gefilterte Liste (StepWindow).
/// Offene Units zuerst (#1108): Der Takt gibt dem Frame die Datei des oberen
/// Editors und alle in der IDE geöffneten Module (.dfm/.fmx als ihre .pas,
/// das ordnet das Modell zu); geänderte Eingaben bauen die Liste neu, sonst
/// nichts. Statuszeile dann „n Befunde · a offene Units (b) · c nicht geöffnete
/// Units (d)“ bzw. „… ausgeblendet“. Schnellkorrektur und Unterdrücken öffnen
/// eine nicht geöffnete Unit zuerst.
/// Bereich, Einzelprojekt, Gruppierung, Spalten und „Offene zuerst“ landen in
/// den Einstellungen (problems.window.scope/scopeProject/groupBy/columns/
/// openFirst). Mit
/// problems.window aus gibt es weder Menüeintrag noch Fenster. Nur im
/// Hauptthread verwenden.
/// Nur neuer Code (#2374, problems.newCode): Der Takt fragt auch bei verborgenem Fenster TAtlasIdeNewCode
/// (Arbeitskopie der Datei im oberen Editor, ungespeicherte Zeilen offener Puffer); das Fenster filtert mit ihren
/// Zeilen, die Statuszeile nennt „n neu · m gesamt · Basis“ bzw. den Grund einer Sperre.</remarks>
unit Atlas.IDE.Base.Platform.Problems.Service;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Findings,
  Atlas.Plugin.Settings.ProblemsUpdate;

type
  TAtlasProblemsCommandProc = reference to procedure(const ACommand, AArgumentsJson: string;
    const ADone: TProc<TJSONValue>);
  /// <summary>Baut der Server gerade den Index auf? APercent: Fortschritt, -1 = unbekannt.</summary>
  TAtlasProblemsIndexingFunc = reference to function(out APercent: Integer): Boolean;

  /// <summary>„Regel einstellen…“, „Für diese Zeile unterdrücken“ und „Regel abschalten“ (#1755): Beiträge des
  /// Moduls Prüfregeln, die die Shell über die Registry fragt; nil bzw. False = ohne Modul.</summary>
  TAtlasProblemsRuleHooks = record
    /// <summary>Bietet ein laufendes Modul die Aktionen an?</summary>
    Available: TFunc<Boolean>;
    /// <summary>Einstellungen der Regel zeigen.</summary>
    Configure: TProc<string>;
    /// <summary>Befund in der Datei (Name, Befund) für diese Zeile unterdrücken.</summary>
    Suppress: TProc<string, TAtlasProblem>;
    /// <summary>Regel abschalten.</summary>
    Disable: TProc<string>;
    /// <summary>„Fehlalarm melden …“ (#2604): Befund in der Datei (Name, Befund); CanReportFalseAlarm sagt, ob der
    /// Eintrag erscheint.</summary>
    ReportFalseAlarm: TProc<string, TAtlasProblem>;
    CanReportFalseAlarm: TFunc<Boolean>;
  end;

  /// <summary>Was das Fenster von anderen Features braucht; setzt die Composition (keine Zyklen).</summary>
  TAtlasIdeProblemsHooks = record
    /// <summary>Code-Aktion mit Kennung (data.tag) am Befund im oberen Editor anwenden.</summary>
    ApplyTagged: TProc<TAtlasProblem, string>;
    /// <summary>Befehl an den laufenden Server im Hintergrund; ADone im Hauptthread (nil ohne Server).</summary>
    Command: TAtlasProblemsCommandProc;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Message: TProc<string>;
    /// <summary>Indexaufbau des Servers; projektweite Regeln (unused-public-member, #1102) schweigen so lange.
    /// nil = unbekannt.</summary>
    Indexing: TAtlasProblemsIndexingFunc;
    /// <summary>„Für diesen Befund ein Issue anlegen …“ (#1268) mit den markierten Befunden; nil = kein Eintrag.
    /// </summary>
    CreateIssue: TProc<TArray<TAtlasFinding>>;
    /// <summary>Eintrag sichtbar (issues.create).</summary>
    CanCreateIssue: TFunc<Boolean>;
    /// <summary>Webadresse im Browser öffnen: DocWiki-Link im Dialog „Erklären“ (#54); nil = kein Knopf.</summary>
    OpenUrl: TProc<string>;
    /// <summary>Aktionen der Regeln des Moduls Prüfregeln (#1755).</summary>
    Rules: TAtlasProblemsRuleHooks;
    /// <summary>Sammelkorrektur (#1352) eines laufenden Moduls; nil ohne. Beim Klick neu fragen (Regel 3).</summary>
    BulkFixer: TFunc<IAtlasBulkFixer>;
    /// <summary>Fehler der IDE werden gezeigt (problems.ideErrors und Modul Prüfregeln, #1819).</summary>
    IdeErrorsEnabled: TFunc<Boolean>;
    /// <summary>Sichere Korrektur einer Compilermeldung (#2618) eines laufenden Moduls; nil ohne. Beim Klick neu fragen
    /// (Regel 3).</summary>
    CompilerFixer: TFunc<IAtlasCompilerFixer>;
  end;

  TAtlasIdeProblems = class
  public
    /// <summary>Startet das Fenster mit den Haken AHooks.</summary>
    class procedure Start(const AHooks: TAtlasIdeProblemsHooks); static;
    /// <summary>Speichert das Layout und gibt Fenster und Zustand frei.</summary>
    class procedure Release; static;
    /// <summary>problems.* geändert: Fenster schließen (aus) bzw. Bereich, Gruppierung, Spalten übernehmen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Übernimmt das IDE-Thema in das Fenster.</summary>
    class procedure ThemeChanged; static;
    /// <summary>„Atlas-Prüfung“ zeigen (Menü, Palette, Taste).</summary>
    class procedure ShowWindow; static;
    /// <summary>„Atlas-Prüfung“ mit Bereich „aktuelle Datei“ zeigen (Doppelklick auf die Zähler der
    /// Atlas-Statusleiste, #1155); der Bereich bleibt wie nach einer Wahl im Fenster gespeichert.</summary>
    class procedure ShowCurrentFile; static;
    /// <summary>Klick auf eine Zahl der Leiste oben im Editor (#2571): „Atlas-Prüfung“ mit Bereich „aktuelle Datei“ und
    /// nur den Befunden der Art AKind, dazu im Editor zum ersten davon springen; Bereich und Art bleiben wie nach
    /// einer Wahl im Fenster gespeichert.</summary>
    class procedure ShowFileKind(AKind: TAtlasFindingKind); static;
    /// <summary>Alle sicher behebbaren Befunde von AFileName beheben (#2571, „Alle behebbaren beheben“ in der Leiste
    /// oben im Editor): Vorschau des Moduls Prüfregeln; ohne laufendes Modul geschieht nichts.</summary>
    class procedure FixUnit(const AFileName: string); static;
    /// <summary>F8/Umschalt+F8 (#637): bei sichtbarem Fenster nächster bzw. vorheriger Befund der gefilterten
    /// Liste, auch in anderen Dateien. False, wenn das Fenster nicht sichtbar ist (dann gilt die Datei).</summary>
    class function StepWindow(AForward: Boolean): Boolean; static;
    /// <summary>problems.window an.</summary>
    class function Enabled: Boolean; static;
    /// <summary>Wann die offene Datei geprüft wird (problems.update).</summary>
    class function UpdateMode: TAtlasProblemsUpdate; static;
    /// <summary>„Datei jetzt prüfen“: Der Controller prüft die Datei des oberen Editors im nächsten Takt, auch
    /// ungespeichert und ohne Live-Prüfung.</summary>
    class procedure CheckFileNow; static;
    /// <summary>„Mit Atlas prüfen“ (#1817): AFiles im nächsten Takt prüfen lassen, auch ungeöffnete, und das
    /// Fenster zeigen.</summary>
    class procedure CheckFiles(const AFiles: TArray<string>); static;
    /// <summary>Fortschritt der Projektprüfung (#1232): geprüfte und alle Units des aktiven Projekts wie in der
    /// Statuszeile des Fensters. False ohne Projekt oder Speicher. Die Projektliste höchstens alle 2 s neu.</summary>
    class function ProjectProgress(out AChecked, ATotal: Integer): Boolean; static;
    /// <summary>Katalog des Servers mit Regeln und Compilermeldungen (#54, TAtlasRuleExplanation.Find). Fehlt er
    /// noch, fragt der Aufruf ihn im Hintergrund an und liefert nil; der nächste Hover hat ihn.</summary>
    class function Catalog: TJSONValue; static;
    /// <summary>Katalog an ADone im Hauptthread (#145): sofort der gemerkte, sonst nach der Antwort des Servers;
    /// nil ohne Server. Der Wert gehört dem Dienst.</summary>
    class procedure WithCatalog(const ADone: TProc<TJSONValue>); static;
    /// <summary>„Erklären“ im Hover (#54): Dialog mit Erklärung, Ursache, Beispiel und DocWiki-Link.</summary>
    class procedure Explain(const AProblem: TAtlasProblem); static;
    /// <summary>„Pfad zeigen“ im Hover (#2574): zeigt den Weg zum Befund im Editor (Marken ①②③, Leiste) und springt
    /// zum ersten Schritt.</summary>
    class procedure ShowPath(const AProblem: TAtlasProblem); static;
  end;

implementation

uses
  Atlas.Plugin.Problems.CompilerFixes,
  Atlas.Plugin.Problems.FindingsCache,
  Atlas.Plugin.Problems.Refresh,
  System.Classes,
  System.Math,
  System.Generics.Collections,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Problems.Store,
  Atlas.Plugin.Problems.UnitSummary,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Platform.Problems.Texts,
  Atlas.IDE.Base.Platform.Problems.Frame,
  Atlas.IDE.Base.Platform.Problems.Explain,
  Atlas.IDE.Base.Platform.Problems.Controller,
  Atlas.IDE.Base.Platform.Problems.Window,
  Atlas.IDE.Base.Platform.Problems.Files,
  Atlas.IDE.Base.Platform.Problems.PathTrace,
  Atlas.IDE.Base.Platform.Problems.UnitSummary,
  Atlas.IDE.Base.Platform.Problems.NewCodeIde,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TProblemsServiceText = (AtlasCheck);
{$SCOPEDENUMS OFF}

const
  /// <summary>Serverbefehl für den Regelkatalog.</summary>
  cCatalogCommand = 'atlas.server.settingsCatalog';
  /// <summary>Serverbefehl für die Erklärung einer Compilermeldung an ihrer Stelle (#2618).</summary>
  cExplainCommand = 'atlas.server.explainCompilerMessage';
  cTexts: array[TAtlasLanguage, TProblemsServiceText] of string = (
    ('Atlas-Prüfung: '),
    ('Atlas check: '));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TProblemsServiceText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

const
  cTickMs = 250;

type
  TState = class
  private
    FHooks: TAtlasIdeProblemsHooks;
    FTimer: TTimer;
    FVersion: Integer;
    FInputs: string;
    FCursor: string;
    FStatus: string;
    FFindings: TAtlasFindingsCache;
    FLines: TAtlasFindingLines;
    FCatalog: TJSONValue;
    FCatalogLanguage: TAtlasLanguage;
    FCatalogLoading: Boolean;
    FSafeKeys: TArray<string>;
    FSafeSerial: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Tick(Sender: TObject);
    property Hooks: TAtlasIdeProblemsHooks read FHooks write FHooks;
    /// <summary>Zuletzt gezeigter Stand: Version des Speichers und Eingaben (Bereich, Dateien, obere Datei).</summary>
    property Version: Integer read FVersion write FVersion;
    property Inputs: string read FInputs write FInputs;
    /// <summary>Datei und Zeile des Cursors beim letzten Folgen.</summary>
    property Cursor: string read FCursor write FCursor;
    property Status: string read FStatus write FStatus;
    /// <summary>Befunde je Datei: Neu gebaut (und von der Platte gelesen) werden nur Dateien mit neuem Stand.
    /// </summary>
    property Findings: TAtlasFindingsCache read FFindings;
    /// <summary>Zeilen ungeöffneter Dateien, gelesen im eigenen Thread.</summary>
    property Lines: TAtlasFindingLines read FLines;
    property Catalog: TJSONValue read FCatalog write FCatalog;
    property CatalogLanguage: TAtlasLanguage read FCatalogLanguage write FCatalogLanguage;
    /// <summary>Eine Anfrage nach dem Katalog läuft (Hover fragt nur einmal, #54).</summary>
    property CatalogLoading: Boolean read FCatalogLoading write FCatalogLoading;
    /// <summary>Compilermeldungen mit sicherer Korrektur (#2631, Schlüssel nach TAtlasCompilerFixes.KeyOf).</summary>
    property SafeKeys: TArray<string> read FSafeKeys write FSafeKeys;
    /// <summary>Zähler der Suche danach: Eine Antwort einer älteren Anfrage gilt nicht mehr.</summary>
    property SafeSerial: Integer read FSafeSerial write FSafeSerial;
  end;

var
  State: TState;

function Settings: TAtlasPluginSettings;
begin
  Result := TAtlasSettings.Current;
end;

/// <summary>Sichere Korrektur einer Compilermeldung (#2618, #2631) eines laufenden Moduls; False ohne.</summary>
function CompilerFixer(out AFixer: IAtlasCompilerFixer): Boolean;
begin
  AFixer := nil;
  if (State <> nil) and Assigned(State.Hooks.CompilerFixer) then
  begin
    AFixer := State.Hooks.CompilerFixer();
  end;
  Result := AFixer <> nil;
end;

procedure Say(const AText: string);
begin
  if (State <> nil) and Assigned(State.Hooks.Message) then
  begin
    State.Hooks.Message(AText);
  end;
end;

function TopFile(out ALine: Integer): string;
var
  mEditors: IOTAEditorServices;
  mView: IOTAEditView;
begin
  Result := '';
  ALine := -1;
  if Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    mView := mEditors.TopView;
    if (mView <> nil) and (mView.Buffer <> nil) then
    begin
      Result := mView.Buffer.FileName;
      ALine := mView.CursorPos.Line - 1;
    end;
  end;
end;

/// <summary>Alle in der IDE geöffneten Module (#1108), auch Projektdateien und Includes.</summary>
function OpenFiles: TArray<string>;
var
  mModules: IOTAModuleServices;
  mIndex: Integer;
  mModule: IOTAModule;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  for mIndex := 0 to mModules.ModuleCount - 1 do
  begin
    mModule := mModules.Modules[mIndex];
    if (mModule <> nil) and (mModule.FileName <> '') then
    begin
      Result := Result + [mModule.FileName];
    end;
  end;
end;

function ClosedUnitsOf(const AText: string): TAtlasClosedUnits;
begin
  TAtlasFindings.TryParseClosedUnits(AText, Result);
end;

function ScopeOf(const AText: string): TAtlasFindingScope;
begin
  TAtlasFindings.TryParseScope(AText, Result);
end;

function GroupingOf(const AText: string): TAtlasFindingGrouping;
begin
  TAtlasFindings.TryParseGrouping(AText, Result);
end;

/// <summary>Bereich, Gruppierung und Spalten des Frames in die Einstellungen.</summary>
procedure SaveLayout(AFrame: TAtlasProblemsFrame);
var
  mNext: TAtlasPluginSettings;
  mStored, mLayout: TAtlasFindingsLayout;
begin
  if AFrame = nil then
  begin
    Exit;
  end;
  mNext := TAtlasSettings.Stored;
  mStored := TAtlasFindingsLayout.FromSettings(mNext);
  mLayout := TAtlasFindingsLayout.Create(mStored, AFrame.Scope, AFrame.ScopeProject, AFrame.Grouping,
    AFrame.ColumnsText, AFrame.OpenFirst);
  mLayout.HiddenControls := AFrame.HiddenControlsText;
  if mLayout.Same(mStored) then
  begin
    Exit;
  end;
  mLayout.ApplyTo(mNext);
  TAtlasSettings.Update(mNext);
end;

type
  /// <summary>Eingaben eines Refresh: obere Datei und Zeile, Dateien des Bereichs, geöffnete Module.</summary>
  TRefreshInputs = record
    Current: string;
    Line: Integer;
    Files: TArray<string>;
    Project: TArray<string>;
    Opened: TArray<string>;
    Checked: Boolean;
    /// <summary>Alles zusammen als Text: Ändert er sich, wird neu aufgebaut.</summary>
    Key: string;
  end;

function GatherInputs(AFrame: TAtlasProblemsFrame; AStore: TAtlasProblemStore): TRefreshInputs;
var
  mFilesKey: string;
begin
  Result := Default(TRefreshInputs);
  Result.Current := TopFile(Result.Line);
  // Projekte der Gruppe für die Bereichsliste (#1843); fehlt das gewählte Einzelprojekt, gilt danach das aktive.
  AFrame.SetScopeProjects(TAtlasIdeProblemFiles.Projects);
  if AFrame.Scope <> TAtlasFindingScope.CurrentFile then
  begin
    Result.Project := TAtlasIdeProblemFiles.FilesOf(AFrame.ScopeProject);
  end;
  if AFrame.Scope = TAtlasFindingScope.Project then
  begin
    Result.Files := Result.Project;
  end;
  mFilesKey := string.Join(';', Result.Files);
  if AFrame.Scope = TAtlasFindingScope.Group then
  begin
    Result.Files := TAtlasIdeProblemFiles.GroupFiles(mFilesKey);
  end;
  // Offene Units zuerst (#1108): geöffnete Module gehören zu den Eingaben; die Modulliste ist billig.
  if AFrame.OpenFirst then
  begin
    Result.Opened := OpenFiles;
  end;
  // Zeigt der Editor das Formular, gilt die Unit: Hat der Server die .pas schon geliefert?
  Result.Checked := (AStore <> nil) and (Result.Current <> '') and (AStore.Contains(Result.Current) or
    AStore.Contains(ChangeFileExt(Result.Current, '.pas')));
  Result.Key := TAtlasFindingsWindow.InputsKey(AFrame.Scope, Result.Current, mFilesKey, Result.Opened, Result.Checked);
end;

/// <summary>Schlüssel der Meldungen mit sicherer Korrektur übernehmen und die Liste neu zeichnen (#2631).</summary>
procedure SetSafeKeys(const AKeys: TArray<string>);
var
  mFrame: TAtlasProblemsFrame;
begin
  if State = nil then
  begin
    Exit;
  end;
  State.SafeKeys := AKeys;
  mFrame := TAtlasIdeProblemsWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.Refill;
  end;
end;

/// <summary>Antwort der Suche nach Meldungen mit sicherer Korrektur (Hauptthread): gilt nur, wenn keine neuere
/// Anfrage gestellt wurde. Eigene Routine, damit der Rahmen nur die Nummer der Anfrage hält.</summary>
function SafeScanDone(ASerial: Integer): TProc<TArray<string>>;
begin
  Result :=
    procedure(AKeys: TArray<string>)
    begin
      if (State <> nil) and (State.SafeSerial = ASerial) then
      begin
        SetSafeKeys(AKeys);
      end;
    end;
end;

/// <summary>Glühbirne (#2631): fragt das Modul, welche der Compilermeldungen unter AFindings eine sichere Korrektur
/// haben, wenn die Befunde sich geändert haben. Ohne Compilermeldungen, ohne Modul und mit fix.compilerBulk aus
/// bleibt die Liste ohne Marke.</summary>
procedure ScanSafeFixes(const AFindings: TArray<TAtlasFinding>);
var
  mFixer: IAtlasCompilerFixer;
  mMessages: TArray<TAtlasFinding>;
begin
  if State = nil then
  begin
    Exit;
  end;
  State.SafeSerial := State.SafeSerial + 1;
  mMessages := TAtlasCompilerFixes.Messages(AFindings);
  if (mMessages = nil) or not CompilerFixer(mFixer) or not mFixer.CanFixMessages then
  begin
    if State.SafeKeys <> nil then
    begin
      SetSafeKeys(nil);
    end;
    Exit;
  end;
  mFixer.ScanMessages(mMessages, SafeScanDone(State.SafeSerial));
end;

/// <summary>Befunde neu aus dem Speicher, wenn sich Speicher oder Eingaben geändert haben.</summary>
procedure UpdateFindings(AFrame: TAtlasProblemsFrame; AStore: TAtlasProblemStore; const AInputs: TRefreshInputs;
  AForce: Boolean);
var
  mFiles: TArray<string>;
  mChanged, mInputsChanged: Boolean;
  mFindings: TArray<TAtlasFinding>;
  mReadLines: TFunc<string, TArray<string>>;
begin
  if AStore = nil then
  begin
    AFrame.SetFindings(nil, AInputs.Current, AInputs.Files, AInputs.Opened, False);
    Exit;
  end;
  mInputsChanged := AForce or (AInputs.Key <> State.Inputs);
  if not mInputsChanged and (AStore.Version = State.Version) then
  begin
    Exit;
  end;
  State.Version := AStore.Version;
  State.Inputs := AInputs.Key;
  if AForce then
  begin
    State.Findings.Clear;
  end;
  // Nie die Platte im Hauptthread: Fehlt der Text noch, liest ihn der Lader, und LinesArrived baut die Datei neu.
  mReadLines :=
    function(AFileName: string): TArray<string>
    begin
      Result := State.Lines.Lines(AFileName);
    end;
  // Neue Version des Speichers heißt oft nur: eine andere Datei hat neue Befunde. Liste und Ansicht
  // nur neu aufbauen, wenn sich an den gezeigten Dateien etwas geändert hat.
  mFiles := TAtlasFindingsWindow.ShownFiles(AFrame.Scope, AInputs.Current, AInputs.Files);
  mFindings := State.Findings.Build(AStore, mFiles, mReadLines, mChanged);
  if mChanged or mInputsChanged then
  begin
    AFrame.SetFindings(mFindings, AInputs.Current, AInputs.Files, AInputs.Opened, AInputs.Checked);
    ScanSafeFixes(mFindings);
  end;
end;

/// <summary>Zähler der Statuszeile: mit Stufen geöffnet/nicht geöffnet, sonst Befunde und Dateien.</summary>
function CountsStatus(AFrame: TAtlasProblemsFrame): string;
var
  mCounts: TAtlasFindingCounts;
begin
  mCounts := AFrame.View.Counts;
  // Nur neu (#2374): „n neu · m gesamt · Basis: …“ bzw. der Grund der Sperre.
  if TAtlasIdeNewCode.Status(0, 0) <> '' then
  begin
    Exit(TAtlasIdeNewCode.Status(mCounts.Total, mCounts.AllAges));
  end;
  if not AFrame.View.TiersActive then
  begin
    Exit(TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsStatusCount, [mCounts.Total, mCounts.Files]));
  end;
  Result := TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsStatusTiers, [mCounts.Total, mCounts.OpenUnits,
    mCounts.OpenFindings, mCounts.ClosedUnits, mCounts.ClosedFindings]);
  if mCounts.HiddenUnits > 0 then
  begin
    Result := Result + ' · ' + TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsStatusHidden,
      [mCounts.HiddenUnits]);
  end;
end;

function StatusText(AFrame: TAtlasProblemsFrame; AStore: TAtlasProblemStore;
  const AProject: TArray<string>): string;
var
  mCheck: TAtlasProblemsCheck;
  mPercent: Integer;
begin
  Result := CountsStatus(AFrame);
  mCheck := TAtlasProblemsController.LastCheck;
  if mCheck.FileName <> '' then
  begin
    Result := Result + ' · ' + TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsStatusLast,
      [FormatDateTime('hh":"nn":"ss', mCheck.At), ExtractFileName(mCheck.FileName), Integer(mCheck.DurationMs)]);
  end;
  if (AStore <> nil) and (Length(AProject) > 0) then
  begin
    Result := Result + ' · ' + TAtlasStrings.Fmt(TAtlasTextId.ProblemsStatusProject,
      [TAtlasFindings.CheckedCount(AStore, AProject), Length(AProject)]);
  end;
  // Projektweite Regeln (#1102) prüfen erst mit vollständigem Index; bis dahin fehlen ihre Befunde.
  if (State <> nil) and Assigned(State.Hooks.Indexing) and State.Hooks.Indexing(mPercent) then
  begin
    Result := Result + ' · ' + TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsStatusWaiting, [Max(mPercent,
      0)]);
  end;
end;

procedure Refresh(AForce: Boolean);
var
  mFrame: TAtlasProblemsFrame;
  mStore: TAtlasProblemStore;
  mInputs: TRefreshInputs;
  mStatus, mCursor: string;
begin
  mFrame := TAtlasIdeProblemsWindow.ExistingFrame;
  if (mFrame = nil) or not TAtlasIdeProblemsWindow.Visible then
  begin
    Exit;
  end;
  mStore := TAtlasProblemsController.Current;
  mInputs := GatherInputs(mFrame, mStore);
  mFrame.SetUpdate(TAtlasIdeProblems.UpdateMode);
  TAtlasIdeNewCode.ShowIn(mFrame);
  UpdateFindings(mFrame, mStore, mInputs, AForce);
  mStatus := StatusText(mFrame, mStore, mInputs.Project);
  if mStatus <> State.Status then
  begin
    State.Status := mStatus;
    mFrame.SetStatus(mStatus);
  end;
  // Markierung folgt dem Cursor.
  mCursor := mInputs.Current + ':' + mInputs.Line.ToString;
  if Settings.ProblemsWindowFollowCursor and (mInputs.Current <> '') and (State.Cursor <> mCursor) then
  begin
    State.Cursor := mCursor;
    mFrame.FollowCursor(mInputs.Current, mInputs.Line);
  end;
end;

procedure Open(const AFinding: TAtlasFinding);
begin
  TAtlasIdeNavigation.GoToLocation(AFinding.FileName, AFinding.Problem.StartLine, AFinding.Problem.StartCharacter);
end;

procedure ApplyTag(const AFinding: TAtlasFinding; const ATag: string);
begin
  // Die Code-Aktion gilt für den oberen Editor: erst hin, dann anwenden.
  Open(AFinding);
  if (State <> nil) and Assigned(State.Hooks.ApplyTagged) then
  begin
    State.Hooks.ApplyTagged(AFinding.Problem, ATag);
  end;
end;

procedure ShowExplanation(ACatalog: TJSONValue; const AKey: string);
var
  mExplanation: TAtlasRuleExplanation;
begin
  if TAtlasRuleExplanation.Find(ACatalog, AKey, mExplanation) then
  begin
    TAtlasRuleExplainDialog.Execute(mExplanation, State.Hooks.OpenUrl);
  end
  else
  begin
    Say(TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsExplainUnknown, [AKey]));
  end;
end;

/// <summary>Delphi-Version der IDE als BDS-Nummer für den DocWiki-Link (#54): Delphi 13 ist 37.0, ältere
/// Versionen zählen 13 unter CompilerVersion (Delphi 12: 36 → 23.0).</summary>
function BdsVersion: string;
begin
  {$IF CompilerVersion >= 37.0}
  Result := Format('%d.0', [Trunc(CompilerVersion)]);
  {$ELSE}
  Result := Format('%d.0', [Trunc(CompilerVersion) - 13]);
  {$IFEND}
end;

/// <summary>Katalog in der Sprache der Oberfläche vorhanden?</summary>
function CatalogReady: Boolean;
begin
  Result := (State <> nil) and (State.Catalog <> nil) and (State.CatalogLanguage = TAtlasStrings.Language);
end;

/// <summary>Sprache der Oberfläche für Anfragen an den Server: "de" oder "en".</summary>
function LanguageCode: string;
begin
  Result := TAtlasCompilerFixes.LanguageCode;
end;

/// <summary>Holt den Katalog (Regeln und Compilermeldungen) im Hintergrund; ADone danach im Hauptthread, nur wenn
/// er da ist. Ohne ADone (Hover) höchstens eine Anfrage zur Zeit und keine Meldung ohne Server.</summary>
procedure LoadCatalog(const ADone: TProc);
begin
  if (State = nil) or not Assigned(State.Hooks.Command) or (State.CatalogLoading and not Assigned(ADone)) then
  begin
    Exit;
  end;
  State.CatalogLoading := True;
  State.Hooks.Command(cCatalogCommand, '["' + LanguageCode + '", "' + BdsVersion + '"]',
    procedure(AValue: TJSONValue)
    begin
      if State = nil then
      begin
        Exit;
      end;
      State.CatalogLoading := False;
      if AValue = nil then
      begin
        if Assigned(ADone) then
        begin
          Say(TAtlasStrings.Text(TAtlasTextId.ProblemsNoServer));
        end;
        Exit;
      end;
      // Der Wert gehört dem Absender: eine Kopie merken.
      State.Catalog.Free;
      State.Catalog := AValue.Clone as TJSONValue;
      State.CatalogLanguage := TAtlasStrings.Language;
      if Assigned(ADone) then
      begin
        ADone();
      end;
    end);
end;

/// <summary>Erklärung zu AKey (Regel-ID oder Meldungsnummer) im Dialog; holt den Katalog bei Bedarf.</summary>
procedure ExplainKey(const AKey: string);
begin
  if AKey = '' then
  begin
    Exit;
  end;
  if CatalogReady then
  begin
    ShowExplanation(State.Catalog, AKey);
    Exit;
  end;
  LoadCatalog(
    procedure
    begin
      ShowExplanation(State.Catalog, AKey);
    end);
end;

/// <summary>„Korrigieren …“ im Dialog: Vorschau und Anwenden über das Modul (#2618); nil ohne Korrektur oder Modul.
/// Eigene Routine, damit der Rahmen nur Titel und Antwort hält.</summary>
function FixAction(const AExplanation: TAtlasRuleExplanation): TProc;
var
  mFixer: IAtlasCompilerFixer;
  mTitle, mAnswer: string;
begin
  Result := nil;
  if not AExplanation.HasFix or not CompilerFixer(mFixer) then
  begin
    Exit;
  end;
  mTitle := AExplanation.FixTitle;
  mAnswer := AExplanation.FixPreviewAnswer;
  Result :=
    procedure
    begin
      mFixer.FixOne(mTitle, mAnswer);
    end;
end;

/// <summary>„Zur Regel“ im Dialog: Erklärung der Regel (#2618).</summary>
function OpenRuleAction: TProc<string>;
begin
  Result :=
    procedure(ARule: string)
    begin
      ExplainKey(ARule);
    end;
end;

procedure ShowLocationExplanation(const AExplanation: TAtlasRuleExplanation);
begin
  TAtlasRuleExplainDialog.Execute(AExplanation, State.Hooks.OpenUrl, FixAction(AExplanation), OpenRuleAction());
end;

/// <summary>Antwort von atlas.server.explainCompilerMessage: der Dialog mit der Stelle; ohne lesbare Antwort (alter
/// Server, Fehler) der Katalogtext zu AKey wie bisher.</summary>
function LocationAnswer(const AKey: string): TProc<TJSONValue>;
begin
  Result :=
    procedure(AValue: TJSONValue)
    var
      mExplanation: TAtlasRuleExplanation;
    begin
      if State = nil then
      begin
        Exit;
      end;
      if TAtlasRuleExplanation.FromLocation(AValue, mExplanation) then
      begin
        ShowLocationExplanation(mExplanation);
      end
      else
      begin
        ExplainKey(AKey);
      end;
    end;
end;

/// <summary>Erklärung der Compilermeldung AProblem in AFileName (#2618): der Server schaut den Code an der Stelle an
/// und nennt die wahrscheinliche Falle. Ohne Meldungsnummer, ohne Datei, mit hover.explainAtLocation aus oder ohne
/// Server der Katalogtext wie bisher.</summary>
procedure ExplainAtLocation(const AProblem: TAtlasProblem; const AFileName: string);
var
  mKey: string;
begin
  mKey := TAtlasRuleExplanation.Key(AProblem);
  if (TAtlasRuleExplanation.MessageCode(AProblem) = '') or (AFileName = '') or (State = nil) or
    not Assigned(State.Hooks.Command) or not Settings.HoverExplainAtLocation then
  begin
    ExplainKey(mKey);
    Exit;
  end;
  State.Hooks.Command(cExplainCommand, TAtlasRuleExplanation.LocationArguments(AProblem, AFileName, LanguageCode,
    BdsVersion), LocationAnswer(mKey));
end;

procedure ExplainFinding(const AFinding: TAtlasFinding);
var
  mKey: string;
begin
  // Compilermeldung: ihre Nummer (#54), an der Stelle (#2618); Regelbefund: die Regel.
  mKey := TAtlasRuleExplanation.Key(AFinding.Problem);
  if mKey = '' then
  begin
    mKey := AFinding.Rule;
  end;
  if TAtlasRuleExplanation.MessageCode(AFinding.Problem) <> '' then
  begin
    ExplainAtLocation(AFinding.Problem, AFinding.FileName);
    Exit;
  end;
  ExplainKey(mKey);
end;

/// <summary>Sammelkorrektur (#1352) eines laufenden Moduls; False ohne.</summary>
function BulkFixer(out AFixer: IAtlasBulkFixer): Boolean;
begin
  AFixer := nil;
  if (State <> nil) and Assigned(State.Hooks.BulkFixer) then
  begin
    AFixer := State.Hooks.BulkFixer();
  end;
  Result := AFixer <> nil;
end;

/// <summary>Fehler der IDE zeigen (#1819); False ohne Dienst.</summary>
function IdeErrorsShown: Boolean;
begin
  Result := (State <> nil) and Assigned(State.Hooks.IdeErrorsEnabled) and State.Hooks.IdeErrorsEnabled();
end;

/// <summary>Aktionen der Regeln (#1755) verfügbar?</summary>
function RuleActionsAvailable: Boolean;
begin
  Result := (State <> nil) and Assigned(State.Hooks.Rules.Available) and State.Hooks.Rules.Available();
end;

/// <summary>Einstellungen des Fensters aus den Plugin-Einstellungen.</summary>
procedure WireSettings(AFrame: TAtlasProblemsFrame);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  AFrame.ShowCompilerCode := mSettings.ProblemsShowCompilerCode;
  AFrame.View.ShowPath := mSettings.ProblemsFindingPath;
  AFrame.ShowIdeErrors := IdeErrorsShown;
  AFrame.ApplySettings(ScopeOf(mSettings.ProblemsWindowScope), GroupingOf(mSettings.ProblemsWindowGroupBy),
    mSettings.ProblemsWindowColumns, mSettings.ProblemsWindowCompiler);
  AFrame.ApplyScopeSettings(mSettings.ProblemsWindowScopeProjects, mSettings.ProblemsWindowScopeProject);
  AFrame.ApplyTierSettings(mSettings.ProblemsWindowOpenFirst, ClosedUnitsOf(mSettings.ProblemsWindowClosedUnits),
    mSettings.ProblemsWindowShowCleanActive);
  AFrame.ApplyBarSettings(mSettings.ProblemsWindowHiddenControls);
end;

/// <summary>Sichere Korrekturen der Compilermeldungen mit der Nummer von AFinding unter AFindings (#2631): Vorschau
/// und Anwenden über das Modul Prüfregeln; welche Meldungen sicher sind, entscheidet der Server.</summary>
procedure FixMessagesOfCode(const AFindings: TArray<TAtlasFinding>; const AFinding: TAtlasFinding);
var
  mFixer: IAtlasCompilerFixer;
  mCode: string;
  mFinding: TAtlasFinding;
  mSame: TArray<TAtlasFinding>;
begin
  if (State = nil) or not CompilerFixer(mFixer) then
  begin
    Exit;
  end;
  mCode := TAtlasRuleExplanation.MessageCode(AFinding.Problem);
  mSame := nil;
  for mFinding in AFindings do
  begin
    if SameText(TAtlasRuleExplanation.MessageCode(mFinding.Problem), mCode) then
    begin
      mSame := mSame + [mFinding];
    end;
  end;
  mFixer.FixMessages(mCode, mSame);
end;

/// <summary>Öffnen, Beheben und Unterdrücken aus der Liste.</summary>
procedure WireFixes(AFrame: TAtlasProblemsFrame);
begin
  AFrame.OnOpen :=
    procedure(const AFinding: TAtlasFinding)
    begin
      TAtlasGuard.Run(TAtlasFeature.Problems,
        procedure
        begin
          Open(AFinding);
        end);
    end;
  AFrame.OnFix :=
    procedure(const AFinding: TAtlasFinding)
    begin
      TAtlasGuard.Run(TAtlasFeature.Problems,
        procedure
        begin
          ApplyTag(AFinding, AFinding.Problem.FixTag);
        end);
    end;
  AFrame.OnFixAll :=
    procedure(const AFinding: TAtlasFinding)
    begin
      TAtlasGuard.Run(TAtlasFeature.Problems,
        procedure
        var
          mFixer: IAtlasBulkFixer;
        begin
          // Compilermeldung (#2631): alle ihrer Nummer, sonst alle Treffer der Regel (#1352). Beim Klick neu fragen
          // (Regel 3): Das Modul kann inzwischen fort sein.
          if TAtlasRuleExplanation.MessageCode(AFinding.Problem) <> '' then
          begin
            FixMessagesOfCode(AFrame.View.Visible, AFinding);
          end
          else if (State <> nil) and BulkFixer(mFixer) then
          begin
            mFixer.FixAll(AFinding.Rule, AFrame.View.Visible);
          end;
        end);
    end;
  AFrame.OnFixSafe :=
    procedure(const AFinding: TAtlasFinding)
    begin
      TAtlasGuard.Run(TAtlasFeature.Problems,
        procedure
        begin
          FixMessagesOfCode(TArray<TAtlasFinding>.Create(AFinding), AFinding);
        end);
    end;
  AFrame.SafeFix :=
    function(AFinding: TAtlasFinding): Boolean
    begin
      Result := (State <> nil) and TAtlasCompilerFixes.IsSafe(AFinding, State.SafeKeys);
    end;
  AFrame.CanFixAll :=
    function: Boolean
    var
      mFixer: IAtlasBulkFixer;
    begin
      Result := (State <> nil) and BulkFixer(mFixer) and mFixer.CanFixAll;
    end;
end;

/// <summary>Klicks auf die Leiste mit den Befundzahlen der Unit oben im Editor (#2571).</summary>
function SummaryActions: TAtlasUnitSummaryActions;
begin
  Result := Default(TAtlasUnitSummaryActions);
  Result.ShowKind :=
    procedure(AKind: TAtlasFindingKind)
    begin
      TAtlasGuard.Run(TAtlasFeature.Problems,
        procedure
        begin
          TAtlasIdeProblems.ShowFileKind(AKind);
        end);
    end;
  Result.FixUnit :=
    procedure(AFileName: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.Problems,
        procedure
        begin
          TAtlasIdeProblems.FixUnit(AFileName);
        end);
    end;
  Result.CanFix :=
    function: Boolean
    var
      mFixer: IAtlasBulkFixer;
    begin
      Result := (State <> nil) and BulkFixer(mFixer) and mFixer.CanFixAll;
    end;
end;

/// <summary>Regel einstellen, unterdrücken und abschalten: Beiträge des Moduls Prüfregeln (#1755).</summary>
procedure WireRuleActions(AFrame: TAtlasProblemsFrame);
begin
  AFrame.CanRuleActions :=
    function: Boolean
    begin
      Result := RuleActionsAvailable;
    end;
  AFrame.OnSuppress :=
    procedure(const AFinding: TAtlasFinding)
    begin
      TAtlasGuard.Run(TAtlasFeature.Problems,
        procedure
        begin
          // Die Code-Aktion gilt für den oberen Editor: Das Modul springt erst hin.
          if RuleActionsAvailable and Assigned(State.Hooks.Rules.Suppress) then
          begin
            State.Hooks.Rules.Suppress(AFinding.FileName, AFinding.Problem);
          end;
        end);
    end;
  AFrame.OnConfigure :=
    procedure(const AFinding: TAtlasFinding)
    begin
      TAtlasGuard.Run(TAtlasFeature.Problems,
        procedure
        begin
          if RuleActionsAvailable and Assigned(State.Hooks.Rules.Configure) then
          begin
            State.Hooks.Rules.Configure(AFinding.Rule);
          end;
        end);
    end;
  AFrame.OnDisable :=
    procedure(const AFinding: TAtlasFinding)
    begin
      TAtlasGuard.Run(TAtlasFeature.Problems,
        procedure
        begin
          if RuleActionsAvailable and Assigned(State.Hooks.Rules.Disable) then
          begin
            State.Hooks.Rules.Disable(AFinding.Rule);
          end;
        end);
    end;
end;

/// <summary>„Fehlalarm melden …“ (#2604): Beitrag des Moduls Prüfregeln; der Eintrag erscheint nur, wenn das Modul die
/// Funktion anbietet.</summary>
procedure WireFalseAlarm(AFrame: TAtlasProblemsFrame);
begin
  AFrame.OnReportFalseAlarm :=
    procedure(const AFinding: TAtlasFinding)
    begin
      TAtlasGuard.Run(TAtlasFeature.Problems,
        procedure
        begin
          if RuleActionsAvailable and Assigned(State.Hooks.Rules.ReportFalseAlarm) then
          begin
            State.Hooks.Rules.ReportFalseAlarm(AFinding.FileName, AFinding.Problem);
          end;
        end);
    end;
  AFrame.CanReportFalseAlarm :=
    function: Boolean
    begin
      Result := RuleActionsAvailable and Assigned(State.Hooks.Rules.CanReportFalseAlarm) and
        State.Hooks.Rules.CanReportFalseAlarm();
    end;
end;

/// <summary>„Als Auftrag für KI-Assistenten kopieren“ (#2570): Den Text erzeugt der Server (Katalog, Editorpuffer),
/// das Plugin legt ihn in die Zwischenablage und meldet das in der Meldungsansicht.</summary>
procedure CopyPrompt(const ACommand, AArgumentsJson: string; ACount: Integer; const ACopy: TFunc<TJSONValue, Boolean>);
begin
  if (State = nil) or not Assigned(State.Hooks.Command) then
  begin
    Say(TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsPromptFailed));
    Exit;
  end;
  State.Hooks.Command(ACommand, AArgumentsJson,
    procedure(AAnswer: TJSONValue)
    begin
      if not ACopy(AAnswer) then
      begin
        Say(TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsPromptFailed));
        Exit;
      end;
      Say(TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsPromptCopied, [ACount]));
    end);
end;

/// <summary>Regel erklären; Issue anlegen; Auftrag für KI-Assistenten kopieren.</summary>
procedure WireRules(AFrame: TAtlasProblemsFrame);
begin
  AFrame.OnExplain :=
    procedure(const AFinding: TAtlasFinding)
    begin
      TAtlasGuard.Run(TAtlasFeature.Problems,
        procedure
        begin
          ExplainFinding(AFinding);
        end);
    end;
  AFrame.OnCreateIssue :=
    procedure(const AFindings: TArray<TAtlasFinding>)
    begin
      if (State <> nil) and Assigned(State.Hooks.CreateIssue) then
      begin
        State.Hooks.CreateIssue(AFindings);
      end;
    end;
  AFrame.OnCopyPrompt :=
    procedure(const ACommand, AArgumentsJson: string; ACount: Integer; const ACopy: TFunc<TJSONValue, Boolean>)
    begin
      TAtlasGuard.Run(TAtlasFeature.Problems,
        procedure
        begin
          CopyPrompt(ACommand, AArgumentsJson, ACount, ACopy);
        end);
    end;
  AFrame.CanCreateIssue :=
    function: Boolean
    begin
      Result := (State <> nil) and Assigned(State.Hooks.CreateIssue) and Assigned(State.Hooks.CanCreateIssue) and
        State.Hooks.CanCreateIssue();
    end;
end;

/// <summary>Takt von „Nur neu“ (#2374), auch bei verborgenem Fenster: Die Statusleiste folgt dem Schalter.</summary>
procedure UpdateNewCode;
var
  mLine: Integer;
  mOpen: TArray<string>;
begin
  mOpen := nil;
  // Ausgeschaltet zählt nur, ob es eine Arbeitskopie gibt.
  if TAtlasIdeProblems.Enabled and Settings.ProblemsNewCode then
  begin
    mOpen := OpenFiles;
  end;
  TAtlasIdeNewCode.Update(TAtlasIdeProblems.Enabled, TopFile(mLine), TAtlasIdeFiles.ActiveProjectFile, mOpen);
end;

/// <summary>Schalter „Nur neu“ und Klappmenü der Basis (#2374): merken, dann gleich neu filtern.</summary>
procedure WireNewCode(AFrame: TAtlasProblemsFrame);
begin
  AFrame.NewCodeBar.OnSwitch :=
    procedure
    begin
      TAtlasIdeNewCode.Save(AFrame.NewCodeBar.SwitchedOn, Settings.ProblemsNewCodeBase);
      UpdateNewCode;
      Refresh(True);
    end;
  AFrame.NewCodeBar.OnBase :=
    procedure(ABase: string)
    begin
      TAtlasIdeNewCode.Save(Settings.ProblemsNewCode, ABase);
      UpdateNewCode;
      Refresh(True);
    end;
end;

procedure Wire(AFrame: TAtlasProblemsFrame);
begin
  WireNewCode(AFrame);
  WireSettings(AFrame);
  WireFixes(AFrame);
  WireRuleActions(AFrame);
  WireFalseAlarm(AFrame);
  WireRules(AFrame);
  AFrame.OnScope :=
    procedure(AScope: TAtlasFindingScope)
    begin
      Refresh(True);
    end;
  AFrame.OnLayout :=
    procedure
    begin
      SaveLayout(AFrame);
      // „Offene zuerst“ braucht die geöffneten Module: gleich neu füllen statt beim nächsten Takt.
      Refresh(True);
    end;
end;

/// <summary>Im Hauptthread: Zeilen sind angekommen; ihre Dateien baut der nächste Takt neu.</summary>
procedure LinesArrived;
var
  mFiles: TArray<string>;
begin
  if State = nil then
  begin
    Exit;
  end;
  mFiles := State.Lines.TakeLoaded;
  if mFiles <> nil then
  begin
    State.Findings.Forget(mFiles);
    // Anderer Stand als der des Speichers: UpdateFindings baut neu, auch ohne neue Befunde.
    State.Version := -1;
  end;
end;

{ TState }

constructor TState.Create;
begin
  inherited Create;
  FFindings := TAtlasFindingsCache.Create;
  FLines := TAtlasIdeProblemFiles.NewLines(LinesArrived);
  Version := -1;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TState.Destroy;
begin
  FTimer.Free;
  // Zuerst den Lader anhalten: Danach reiht er nichts mehr ein.
  FLines.Free;
  FFindings.Free;
  FCatalog.Free;
  inherited Destroy;
end;

procedure TState.Tick(Sender: TObject);
begin
  if TAtlasGuard.Disabled(TAtlasFeature.Problems) then
  begin
    Exit;
  end;
  // Über Run: Ohne zählte der Takt im Diagnose-Fenster nirgends, und ein Hänger hier stand dort als „–“.
  TAtlasGuard.Run(TAtlasFeature.Problems,
    procedure
    begin
      try
        UpdateNewCode;
        Refresh(False);
      except
        on E: Exception do
        begin
          Say(UiText(TProblemsServiceText.AtlasCheck) + E.Message);
          raise;
        end;
      end;
    end);
end;

{ TAtlasIdeProblems }

class procedure TAtlasIdeProblems.Start(const AHooks: TAtlasIdeProblemsHooks);
begin
  if State = nil then
  begin
    State := TState.Create;
  end;
  State.Hooks := AHooks;
  TAtlasIdeUnitSummary.SetActions(SummaryActions);
  TAtlasIdeProblemsWindow.OnFrame :=
    procedure(AFrame: TAtlasProblemsFrame)
    begin
      // Neuer Frame: Stand des Schalters neu zeigen.
      TAtlasIdeNewCode.ResetFrame;
      Wire(AFrame);
      Refresh(True);
    end;
  TAtlasIdeProblemsWindow.OnSave :=
    procedure
    begin
      SaveLayout(TAtlasIdeProblemsWindow.ExistingFrame);
    end;
  // Früh anmelden: Die IDE speichert das Fenster im Desktop und legt es beim Laden selbst an (#879).
  if Enabled then
  begin
    TAtlasIdeProblemsWindow.Prepare;
  end;
end;

class procedure TAtlasIdeProblems.ApplySettings;
var
  mFrame: TAtlasProblemsFrame;
begin
  if not Enabled then
  begin
    TAtlasIdeProblemsWindow.Hide;
    Exit;
  end;
  TAtlasIdeProblemsWindow.Prepare;
  mFrame := TAtlasIdeProblemsWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.ShowCompilerCode := Settings.ProblemsShowCompilerCode;
    mFrame.View.ShowPath := Settings.ProblemsFindingPath;
    mFrame.ShowIdeErrors := IdeErrorsShown;
    mFrame.ApplySettings(ScopeOf(Settings.ProblemsWindowScope), GroupingOf(Settings.ProblemsWindowGroupBy),
      Settings.ProblemsWindowColumns, Settings.ProblemsWindowCompiler);
    mFrame.ApplyScopeSettings(Settings.ProblemsWindowScopeProjects, Settings.ProblemsWindowScopeProject);
    mFrame.ApplyTierSettings(Settings.ProblemsWindowOpenFirst, ClosedUnitsOf(Settings.ProblemsWindowClosedUnits),
      Settings.ProblemsWindowShowCleanActive);
    mFrame.ApplyBarSettings(Settings.ProblemsWindowHiddenControls);
    Refresh(True);
  end;
end;

class procedure TAtlasIdeProblems.ThemeChanged;
begin
  TAtlasIdeProblemsWindow.ApplyTheme;
end;

class procedure TAtlasIdeProblems.ShowWindow;
begin
  if not Enabled then
  begin
    Exit;
  end;
  if TAtlasIdeProblemsWindow.Show <> nil then
  begin
    Refresh(True);
  end;
end;

var
  // Projektliste für ProjectProgress (#1232): Die Statusleiste fragt alle 250 ms.
  ProgressFiles: TArray<string>;
  ProgressAt: UInt64;

class procedure TAtlasIdeProblems.Release;
begin
  if State <> nil then
  begin
    SaveLayout(TAtlasIdeProblemsWindow.ExistingFrame);
  end;
  TAtlasIdeProblemsWindow.Release;
  TAtlasIdePathTrace.Release;
  TAtlasIdeUnitSummary.Release;
  FreeAndNil(State);
  ProgressFiles := nil;
  ProgressAt := 0;
  TAtlasIdeProblemFiles.Release;
end;

class procedure TAtlasIdeProblems.ShowCurrentFile;
var
  mFrame: TAtlasProblemsFrame;
begin
  if not Enabled then
  begin
    Exit;
  end;
  mFrame := TAtlasIdeProblemsWindow.Show;
  if mFrame = nil then
  begin
    Exit;
  end;
  if mFrame.Scope <> TAtlasFindingScope.CurrentFile then
  begin
    mFrame.ApplySettings(TAtlasFindingScope.CurrentFile, mFrame.Grouping, mFrame.ColumnsText,
      Settings.ProblemsWindowCompiler);
    SaveLayout(mFrame);
  end;
  Refresh(True);
end;

/// <summary>Fenster „Atlas-Prüfung“ mit den Befunden der Art AKind der aktuellen Datei; ist es ausgeschaltet, sagt das
/// eine Zeile in der Meldungsansicht.</summary>
procedure ShowKindInWindow(AKind: TAtlasFindingKind);
var
  mFrame: TAtlasProblemsFrame;
begin
  if not TAtlasIdeProblems.Enabled then
  begin
    Say(TAtlasProblemsStrings.Text(TAtlasProblemsTextId.SummaryWindowOff));
    Exit;
  end;
  mFrame := TAtlasIdeProblemsWindow.Show;
  if mFrame = nil then
  begin
    Exit;
  end;
  mFrame.ShowOnly(TAtlasFindingScope.CurrentFile, AKind);
  SaveLayout(mFrame);
  Refresh(True);
end;

class procedure TAtlasIdeProblems.ShowFileKind(AKind: TAtlasFindingKind);
var
  mFileName: string;
  mLine: Integer;
  mStore: TAtlasProblemStore;
  mTarget: TAtlasProblem;
begin
  // Vor dem Fenster lesen: Es kann den Fokus nehmen.
  mFileName := TopFile(mLine);
  ShowKindInWindow(AKind);
  // Zuletzt springen, unabhängig vom Fenster: Steht es schon offen mit diesem Filter, bliebe der Klick sonst ohne
  // sichtbare Wirkung. Die Markierung im Fenster folgt dem Cursor.
  mStore := TAtlasProblemsController.Current;
  if (mStore <> nil) and (mFileName <> '') and
    TAtlasUnitSummaryPlan.TargetOf(mStore.ForFile(mFileName), AKind, mTarget) then
  begin
    TAtlasIdeNavigation.GoToLocation(mFileName, mTarget.StartLine, mTarget.StartCharacter);
  end;
end;

class procedure TAtlasIdeProblems.FixUnit(const AFileName: string);
var
  mFixer: IAtlasBulkFixer;
begin
  // Beim Klick neu fragen (Regel 3): Das Modul kann inzwischen fort sein.
  if (State <> nil) and BulkFixer(mFixer) then
  begin
    mFixer.FixUnit(AFileName);
  end;
end;

class function TAtlasIdeProblems.StepWindow(AForward: Boolean): Boolean;
var
  mFrame: TAtlasProblemsFrame;
  mFinding: TAtlasFinding;
begin
  Result := False;
  if not Enabled or not TAtlasIdeProblemsWindow.Visible then
  begin
    Exit;
  end;
  mFrame := TAtlasIdeProblemsWindow.ExistingFrame;
  if (mFrame = nil) or not mFrame.Step(AForward, mFinding) then
  begin
    Exit;
  end;
  Open(mFinding);
  // Der Sprung soll die Auswahl nicht gleich wieder dem Cursor nachführen.
  if State <> nil then
  begin
    State.Cursor := mFinding.FileName + ':' + mFinding.Problem.StartLine.ToString;
  end;
  Result := True;
end;

class function TAtlasIdeProblems.Enabled: Boolean;
begin
  Result := Settings.Enabled and Settings.Problems and Settings.ProblemsWindow;
end;

class function TAtlasIdeProblems.UpdateMode: TAtlasProblemsUpdate;
begin
  Result := TAtlasProblemsUpdateSetting.Parse(Settings.ProblemsUpdate);
end;

class procedure TAtlasIdeProblems.CheckFileNow;
begin
  TAtlasProblemsCheckRequest.Request;
end;

class procedure TAtlasIdeProblems.CheckFiles(const AFiles: TArray<string>);
begin
  if not Enabled or (Length(AFiles) = 0) then
  begin
    Exit;
  end;
  TAtlasProblemsCheckRequest.RequestFiles(AFiles);
  ShowWindow;
end;

class function TAtlasIdeProblems.ProjectProgress(out AChecked, ATotal: Integer): Boolean;
const
  cRefreshMs = 2000;
var
  mStore: TAtlasProblemStore;
begin
  AChecked := 0;
  ATotal := 0;
  mStore := TAtlasProblemsController.Current;
  if mStore = nil then
  begin
    Exit(False);
  end;
  if TAtlasFindingsWindow.ProgressDue(ProgressAt, TThread.GetTickCount64, cRefreshMs) then
  begin
    ProgressFiles := TAtlasIdeProblemFiles.ActiveFiles;
    ProgressAt := TThread.GetTickCount64;
  end;
  ATotal := Length(ProgressFiles);
  if ATotal = 0 then
  begin
    Exit(False);
  end;
  AChecked := TAtlasFindings.CheckedCount(mStore, ProgressFiles);
  Result := True;
end;

class function TAtlasIdeProblems.Catalog: TJSONValue;
begin
  Result := nil;
  if CatalogReady then
  begin
    Result := State.Catalog;
  end
  else
  begin
    LoadCatalog(nil);
  end;
end;

class procedure TAtlasIdeProblems.WithCatalog(const ADone: TProc<TJSONValue>);
var
  mDone: TProc<TJSONValue>;
begin
  if CatalogReady then
  begin
    ADone(State.Catalog);
    Exit;
  end;
  if (State = nil) or not Assigned(State.Hooks.Command) then
  begin
    ADone(nil);
    Exit;
  end;
  mDone := ADone;
  LoadCatalog(
    procedure
    begin
      mDone(State.Catalog);
    end);
end;

class procedure TAtlasIdeProblems.Explain(const AProblem: TAtlasProblem);
var
  mLine: Integer;
begin
  // Der Hover steht im oberen Editor: Dessen Datei ist die Stelle (#2618).
  ExplainAtLocation(AProblem, TopFile(mLine));
end;

class procedure TAtlasIdeProblems.ShowPath(const AProblem: TAtlasProblem);
begin
  TAtlasIdePathTrace.Show(AProblem);
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Base.Platform.Problems.Service', cTexts[TAtlasLanguage.German], cTexts[TAtlasLanguage.English]);

end.
