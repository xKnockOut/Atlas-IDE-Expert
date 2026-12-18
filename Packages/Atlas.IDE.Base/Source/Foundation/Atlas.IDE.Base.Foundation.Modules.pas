/// <summary>Allgemeine Verträge zwischen Base und den Modulen des Plugins: Interfaces mit GUID, Records und
/// Konstanten.</summary>
/// <remarks>
/// Allgemeine Verträge zwischen Base und den Modulen des Plugins (#1455,
/// Modulregeln 1–9 in docs/Architektur.md „Module und Verträge des
/// Plugins“). Nur Interfaces mit GUID, Records und Konstanten; Base versteht
/// nicht, was ein Modul anbietet, und kennt keine Modulnamen (Regel 9).
/// - IAtlasModule: Deskriptor, den ein Modul in seinem Register anmeldet;
///   gestartet und gestoppt wird nur über Base (Regel 1).
/// - IAtlasModuleScope: sammelt jede Anmeldung eines Moduls und löst sie beim
///   Abmelden rückwärts (Regel 4); danach erreicht nichts mehr das Modul
///   (Regel 3).
/// - IAtlasModuleRegistry: Modulliste aus Anmeldungen, Objekte nach
///   Interface-GUID (Provide/FindAll) und Änderungsmeldung (Regel 2).
/// - cAtlasCoreContractVersion: Versions-Handschlag (Regel 7); folgt der
///   Atlas-Version (Tools/Check-ContractVersion.ps1).</remarks>
unit Atlas.IDE.Base.Foundation.Modules;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract;

const
  /// <summary>Vertragsversion von Base (Regel 7). Delphi prüft die Binärschnittstelle zwischen Packages nicht.
  /// Base und Module kommen immer aus demselben Bau; die Nummer nennt deshalb das Release, zu dem Base gehört:
  /// Major * 10000 + Minor * 100 + Patch (2.4.0 = 20400, 2.3.5 = 20305). So tragen Hauptzweig und
  /// Wartungszweige nie dieselbe Nummer. Ändert sich ein Vertrag (Interface, Record, Konstante) und nennt sie
  /// noch das letzte Release, auf das kommende setzen, sonst nicht anfassen; Tools/Set-Version.ps1 setzt sie
  /// beim Release (Tools/Check-ContractVersion.ps1). Bis 2.3.4 zählte sie fortlaufend (bis 40); was sich
  /// geändert hat, steht im Changelog, die Liste unten wird nicht weitergeführt.</summary>
  /// 2 (#1903): IAtlasSettingsContribution, TAtlasWelcomeTileInfo.SwitchKey/SettingsKey, neue Texte.
  /// 3 (#1905): IAtlasLineChanges und TAtlasLineChangeMarks (Atlas.IDE.Base.Foundation.LineChanges).
  /// 4 (#1906): IAtlasBuildRequests.Forget.
  /// 5 (#1817): TAtlasMenuPlace.ProjectContext.
  /// 6 (#1821): TAtlasMenuPlace.Gallery.
  /// 7 (#1819): IAtlasIdeErrors (Atlas.IDE.Base.Foundation.Rules), TAtlasIdeError (Atlas.Plugin.Problems.Contract),
  /// TAtlasProblem.IdeConfirmed.
  /// 8 (#2052): IAtlasIssueWork und IAtlasIssueWorkSource, welcomePage.continue.issues(.count).
  /// 9: TAtlasMenuEntry.Group und When, TAtlasMenuContext, TAtlasMenuWhen (Kontextmenü des Editors).
  /// 10 (#2127): IAtlasIssueWork.Restore, issues.reopened, issues.reviewStates.
  /// 11 (#2126): issues.reviewBuild, issues.reviewComment.
  /// 12 (#2135): IAtlasIssueWork.Forget.
  /// 13 (#1772): TAtlasProjectTests.Slowest, tests.showDuration, tests.slowMs; dazu die Einstellungen tests.stale
  /// (#1770), tests.failureAtAssert, tests.failureInline (#1771), tests.compare (#1779).
  /// 14 (#1820, #587): debug.moduleOfAddress, debug.deadlocks.
  /// 15 (#1775): IAtlasFollowsSaves, tests.onSave und tests.onSave.max.
  /// 16 (#1779): IAtlasTestValues (Atlas.IDE.Base.Foundation.Tests), „Vergleichen“ im Hover und auf der
  /// Willkommensseite.
  /// 17 (#837): debug.parallelStacks(.waitRoutines, .maxThreads).
  /// 18 (#852): TAtlasDrawnElement.ThreadsInSource, debug.threadsInSource, debug.threadFreeze.
  /// 19 (#1774): tests.leaks.
  /// 20 (#859): debug.asyncOrigin, debug.asyncOrigin.maxPerSite.
  /// 21 (#2134): issues.github.stateTarget, issues.github.project, issues.github.addToProject.
  /// 22 (#2138): issues.github.linkBranch.
  /// 23 (#2136): issues.github.createPr, issues.github.prBase, issues.github.prBody, issues.github.prDraft.
  /// 24 (#2137): issues.create.templates, issues.github.templateFields, .atlas tracker.templateFields.
  /// 25 (#1873): IAtlasDebugStopSource (Atlas.IDE.Base.Foundation.DebugStop), tests.fromDebugStop(.fields, .properties,
  /// .maxArray).
  /// 26 (#1783): TAtlasDrawnElement.CodeLensUntested, codeLens.untested, tests.untested.warnPercent.
  /// 27 (#526, #1878, #2169, #868): TAtlasDebugValue.Actions, TAtlasEditorHover.OnDebugActions/OnDebugAction,
  /// debug.pinnedValues, debug.whyHere(.depth), debug.predictConditions(.dimSkipped, .lines), debug.editValues.
  /// 28 (#584): debug.dataBreakpoints.
  /// 29 (#895): TAtlasDebugValue.OldText/Expandable/Expanded/Rows, TAtlasEditorHover.OnDebugTree/OnDebugRow,
  /// debug.hoverExpand, debug.hoverChanges, debug.hoverMaxChildren.
  cAtlasCoreContractVersion = 20600;
  /// <summary>Name der exportierten Funktion, die cAtlasCoreContractVersion liefert
  /// (Atlas.IDE.Base.Core.Modules.Handshake); ein Modul fragt sie über GetProcAddress ab.</summary>
  cAtlasCoreContractExport = 'AtlasCoreContractVersion';

type
{$SCOPEDENUMS ON}
  /// <summary>Stufe des abgesicherten Starts (#722). Normal: alles; Safe: Grundfunktionen (Server, Statusfeld,
  /// Einstellungen, Palette, Menü); Minimal: nur Einstellungsseite und Statusfeld. Steht im Vertrag, weil ein Modul
  /// seine Mindeststufe angibt (TAtlasModuleInfo.MinLevel).</summary>
  TAtlasSafeLevel = (Normal, Safe, Minimal);
  /// <summary>Wo ein Menüeintrag eines Moduls erscheint: Atlas-Menü der IDE, Untermenü „Atlas“ im Kontextmenü des
  /// Editors, Ansicht › Atlas (Fenster) oder Untermenü „Atlas“ im Kontextmenü der Projektverwaltung (#1817; die
  /// Auswahl steht dort in TAtlasProjectMenuContext, Atlas.Plugin.Commands.ProjectSelection) oder Assistent der
  /// Kategorie „Atlas“ in Datei › Neu › Weitere (#1821; eine gesetzte Caption ersetzt den Text des Befehls, seine
  /// Beschreibung steht unter dem Assistenten).</summary>
  TAtlasMenuPlace = (AtlasMenu, EditorContext, ViewMenu, ProjectContext, Gallery);
  /// <summary>Vorrang einer Taste eines Moduls vor fremden Belegungen: Shared folgt keys.editorPriority wie die
  /// Editorbefehle von Base, Take übernimmt die Taste, Yield lässt eine fremde Belegung aktiv.</summary>
  TAtlasKeyPriority = (Shared, Take, Yield);
{$SCOPEDENUMS OFF}

  /// <summary>Bedingung eines Teils der Feature-Tabelle je Stufe des abgesicherten Starts und Einstellung. Ein Typ
  /// für Base und Module: Delphi 12 hält gleich gebaute Methodenreferenztypen auseinander.</summary>
  TAtlasFeatureWanted = reference to function(ALevel: TAtlasSafeLevel): Boolean;

  /// <summary>Angaben eines Moduls. Id ist dauerhaft und eindeutig (z. B. „atlas.debugger“), Name die Anzeige,
  /// Version die des Moduls. Handle ist das HMODULE des Packages (HInstance des Moduls) für die Frage „gehört
  /// das zu Atlas?“ (Regel 8); 0, wenn unbekannt. MinLevel: ab welcher Stufe des abgesicherten Starts das Modul
  /// läuft (Normal = nur im normalen Start, Safe = nicht minimal, Minimal = immer; Regel 1). Switch: Kennung des
  /// Modulschalters (x-module, #1454), z. B. „debug“; '' = ohne Schalter, immer an.</summary>
  TAtlasModuleInfo = record
    Id: string;
    Name: string;
    Version: string;
    Handle: NativeUInt;
    MinLevel: TAtlasSafeLevel;
    Switch: string;
  end;

  /// <summary>Ein Modul, das sich einmal angemeldet hat (Regel 9): Installed, solange es angemeldet ist; sonst
  /// zeigt die Modulseite es als „nicht installiert“. Info.Handle ist bei nicht installierten Modulen 0.</summary>
  TAtlasKnownModule = record
    Info: TAtlasModuleInfo;
    Installed: Boolean;
  end;

  /// <summary>Art einer Änderung in der Registry: Modul an- bzw. abgemeldet, Objekt bereitgestellt bzw. zurückgezogen,
  /// Liste der bekannten Module geändert (Modul vergessen).</summary>
  TAtlasRegistryChangeKind = (rcModuleAdded, rcModuleRemoved, rcProvided, rcRevoked, rcKnownChanged);

  /// <summary>Eine Änderung: ModuleId ist der Besitzer ('' für Base), IID nur bei rcProvided und rcRevoked
  /// gesetzt.</summary>
  TAtlasRegistryChange = record
    Kind: TAtlasRegistryChangeKind;
    ModuleId: string;
    IID: TGUID;
  end;

  /// <summary>Ein bereitgestelltes Objekt mit seinem Besitzer ('' für Base).</summary>
  TAtlasProvided = record
    OwnerId: string;
    Instance: IInterface;
  end;

  /// <summary>Ein Teil der Feature-Tabelle von Base (Regel 4: ein Feature-Slot mit Besitzer). Ein Modul stellt
  /// seine Teile über seinen Scope bereit (Provide mit IAtlasFeaturePart); Base trägt sie in Reihenfolge der
  /// Bereitstellung hinter seinen eigenen Teilen ein, startet sie, wenn Wanted es will und der Modulschalter des
  /// Besitzers an ist, und stoppt sie beim Abmelden. Name ist je Tabelle eindeutig.</summary>
  IAtlasFeaturePart = interface
    /// <summary>Name des Teils, je Tabelle eindeutig.</summary>
    ['{6F0B7E2A-58C4-4D1B-9E37-2A4C8D51F6B0}']
    function Name: string;
    /// <summary>Soll das Teil in der Stufe ALevel und mit den aktuellen Einstellungen laufen?</summary>
    function Wanted(ALevel: TAtlasSafeLevel): Boolean;
    /// <summary>True, solange das Teil läuft.</summary>
    function IsActive: Boolean;
    /// <summary>Startet das Teil.</summary>
    procedure Start;
    /// <summary>Stoppt das Teil.</summary>
    procedure Stop;
  end;

  /// <summary>Ein Befehl eines Moduls für Palette, Atlas-Menü und Tastenkürzel. Id ist eindeutig
  /// („Atlas.DebugEvaluate“), Caption ohne „Atlas: “; Visible nil = immer sichtbar. Run läuft im Hauptthread.
  /// </summary>
  TAtlasModuleCommand = record
    Id: string;
    Caption: string;
    Description: string;
    Run: TProc;
    Visible: TFunc<Boolean>;
    /// <summary>Tastenkürzel (TShortCut) zur Anzeige in Palette und Kontextmenü; nil oder 0 = keins.</summary>
    Key: TFunc<Integer>;
  end;

  /// <summary>Lage beim Öffnen des Kontextmenüs im Editor: Datei der obersten Editoransicht, ob sie eine DUnitX-
  /// Testunit ist, Regionen ({$REGION}) oder ein Formular hat, ob ein Prozess debuggt wird, Zahl ihrer Befunde,
  /// ob ein Projekt geladen ist. Base liest sie bei jedem Öffnen neu. Beim Öffnen des Atlas-Menüs sind nur
  /// Debugging und ProjectOpen gesetzt.</summary>
  TAtlasMenuContext = record
    FileName: string;
    TestUnit: Boolean;
    HasRegions: Boolean;
    HasForm: Boolean;
    Debugging: Boolean;
    ProblemCount: Integer;
    ProjectOpen: Boolean;
  end;

  /// <summary>Passt ein Eintrag im Kontextmenü des Editors zur Lage AContext? Ein Typ für Base und Module.
  /// </summary>
  TAtlasMenuWhen = reference to function(const AContext: TAtlasMenuContext): Boolean;

  /// <summary>Befehle eines Moduls (Regel 4); Base fragt sie bei jedem Öffnen der Palette bzw. des Menüs.</summary>
  IAtlasCommandSource = interface
    /// <summary>Befehle des Moduls.</summary>
    ['{0C9E4B7D-3A61-4F2E-8D05-B6A1E97C2F44}']
    function Commands: TArray<TAtlasModuleCommand>;
  end;

  /// <summary>Ein Eintrag im Atlas-Menü bzw. im Kontextmenü des Editors (Place): Befehl CommandId (aus einer
  /// IAtlasCommandSource) im Untermenü Section ('' = oberste Ebene; im Atlas-Menü der Name des Untermenüs, den das
  /// Modul aus seinen Texten liefert, etwa „Debuggen“); Text und Sichtbarkeit kommen vom Befehl, im Atlas-Menü ohne
  /// „Atlas: “ vorn. CommandId „-“ ist eine Trennlinie, sichtbar nur zwischen sichtbaren Einträgen. Unter
  /// Ansicht › Atlas (ViewMenu) ersetzt eine gesetzte Caption den Text des Befehls.
  /// Eintrag ohne Befehl (nur im Atlas-Menü): CommandId ist eine eindeutige Kennung, Caption der Text, Run die
  /// Aktion (nil = ausgegraut), etwa je Projektaufgabe; Base fragt die Einträge bei jedem Öffnen und beim Klick
  /// neu (Regel 3).
  /// Nur im Kontextmenü des Editors: Group ist die feste Kennung des Untermenüs für
  /// commands.editorContextMenu.groups (z. B. „debug“; '' = immer gezeigt), When blendet den Eintrag aus, solange er
  /// nicht zur Lage passt (nil = passt immer; gilt nur mit commands.editorContextMenu.contextual).
  /// Im Atlas-Menü blendet When den Eintrag ebenso aus (Lage mit Debugging und ProjectOpen; gilt nur mit
  /// commands.atlasMenu.contextual).</summary>
  TAtlasMenuEntry = record
    CommandId: string;
    Section: string;
    Place: TAtlasMenuPlace;
    Caption: string;
    Run: TProc;
    Group: string;
    When: TAtlasMenuWhen;
  end;

  /// <summary>Einträge eines Moduls im Atlas-Menü.</summary>
  IAtlasMenuSource = interface
    /// <summary>Menüeinträge des Moduls.</summary>
    ['{7D2F91A3-6B48-4C0E-A5D7-1E83F4C69B21}']
    function MenuEntries: TArray<TAtlasMenuEntry>;
  end;

  /// <summary>Tastenkürzel eines Moduls im Editor (Key: TShortCut, 0 = keins). Mit Attempt läuft die Taste sofort;
  /// liefert Attempt False, geht sie an die nächste Bindung der IDE. Sonst läuft Run nach der Tastenverarbeitung.
  /// Id ist eindeutig (Tastenkürzel-Tipps; Base sucht die Taste beim Drücken darüber neu).</summary>
  TAtlasModuleKey = record
    Id: string;
    Caption: string;
    Key: Integer;
    Priority: TAtlasKeyPriority;
    Attempt: TFunc<Boolean>;
    Run: TProc;
  end;

  /// <summary>Tastenkürzel eines Moduls; Base fragt sie bei jedem Neubelegen der Tasten (nach Einstellungen und
  /// nach jeder Änderung der Registry).</summary>
  IAtlasKeySource = interface
    /// <summary>Tasten des Moduls.</summary>
    ['{5E1A7C93-2B06-4D8F-91E4-C3A0F68B2D57}']
    function Keys: TArray<TAtlasModuleKey>;
  end;

  /// <summary>Wird gerufen, wenn der Editor eine andere Ansicht zeigt (Listen und Tooltips der alten schließen).
  /// </summary>
  IAtlasFollowsEditorView = interface
    /// <summary>Der Editor zeigt eine andere Ansicht.</summary>
    ['{9F4D2B61-E8A3-47C5-B02E-6A17D3C85F90}']
    procedure EditorViewActivated;
  end;

  /// <summary>Übernimmt geänderte Einstellungen (nach jedem Speichern der Optionen und jedem Schnellschalter).
  /// </summary>
  IAtlasAppliesSettings = interface
    /// <summary>Die Einstellungen haben sich geändert und gelten jetzt.</summary>
    ['{A41C6E08-95D3-4B7F-8E2A-0F6D3B9C7E15}']
    procedure ApplySettings;
  end;

  /// <summary>Folgt dem Thema der IDE (hell, dunkel, eigene Farben).</summary>
  IAtlasFollowsTheme = interface
    /// <summary>Das Thema der IDE hat sich geändert.</summary>
    ['{E6B8302D-4F17-49A5-B3C1-82D0A7F5E946}']
    procedure ThemeChanged;
  end;

  /// <summary>Wird nach dem Speichern einer Datei in der IDE gerufen (Hauptthread), z. B. für Tests im Hintergrund
  /// (#1775).</summary>
  IAtlasFollowsSaves = interface
    ['{F0748BBB-E71A-40E5-B507-196F749659F7}']
    /// <summary>AFileName: voller Pfad der gespeicherten Datei.</summary>
    procedure FileSaved(const AFileName: string);
  end;

  /// <summary>Führt DUnitX-Tests aus (Modul Tests, #69). Base fragt ihn für „Betroffene Tests ausführen“ der
  /// Auswirkungsanalyse (#1120), Module etwa für „Fehlgeschlagene erneut ausführen“ der Willkommensseite. Ohne
  /// Anbieter sind die Tests aus. Hauptthread.</summary>
  IAtlasTestRunner = interface
    ['{88CE7F4C-2648-4187-BF73-C976328E6C9B}']
    /// <summary>ATests (volle Namen für --run) aus dem Testprojekt von AFileName (Unit oder .dproj) ausführen;
    /// leer = alle.</summary>
    procedure RunTests(const AFileName: string; const ATests: TArray<string>);
  end;

  /// <summary>Ein Befund für „Issue anlegen“ (#1268) aus dem Fenster „Atlas-Prüfung“: Regelkennung bzw.
  /// Meldungsnummer, Meldung, Fundstelle („Unit1.pas:12:5“) und betroffene Zeile ('' = unbekannt).</summary>
  TAtlasIssueFinding = record
    Rule: string;
    Message: string;
    Location: string;
    LineText: string;
  end;

  /// <summary>Textdatei für ein neues Issue (#1355): Name beim Tracker und Inhalt; nach dem Anlegen zum Anhängen
  /// vorgewählt (#1276).</summary>
  TAtlasIssueTextFile = record
    Name: string;
    Text: string;
  end;

  /// <summary>„Issue anlegen“ (#1268) für Base: aus Befunden des Fensters „Atlas-Prüfung“ und aus einem
  /// Absturzfall des Servers (#1355). Stellt das Modul Tracker bereit; ohne Anbieter oder mit Enabled = False
  /// zeigt Base die Einträge nicht bzw. öffnet den Ordner des Falls. Hauptthread.</summary>
  IAtlasIssueCreation = interface
    ['{09578943-8085-41BC-BFA2-8C20E7D2CCB8}']
    /// <summary>issues.create an und das Modul bereit.</summary>
    function Enabled: Boolean;
    /// <summary>Dialog mit den Befunden; mehrere ergeben ein Issue mit Liste.</summary>
    procedure FromFindings(const AFindings: TArray<TAtlasIssueFinding>);
    /// <summary>Dialog mit ATitle und ADescription; AFiles nach dem Anlegen zum Anhängen vorgewählt.</summary>
    procedure FromCrash(const ATitle, ADescription: string; const AFiles: TArray<TAtlasIssueTextFile>);
  end;

  /// <summary>Wert eines Ausdrucks im Tooltip beim Debuggen (Visualisierer, eigene Darstellungen): '' = kein Beitrag.
  /// ATypeChain: Typ und seine Vorfahren, AText: Wert der IDE.</summary>
  IAtlasHoverValueSource = interface
    /// <summary>Wert für den Ausdruck AExpression vom Typ ATypeChain statt des Werts AText der IDE; leer heißt
    /// keiner.</summary>
    ['{3B57C0E9-1D82-4A6F-9C34-D7E2058AB613}']
    function HoverValue(const AExpression: string; const ATypeChain: TArray<string>; const AText: string): string;
  end;

  /// <summary>Hört auf die Änderungsmeldung der Registry (Regel 2). Wird im Thread der Änderung gerufen (Hauptthread
  /// der IDE), nie unter einer Sperre der Registry.</summary>
  IAtlasRegistryListener = interface
    /// <summary>Die Registry hat sich geändert, beschrieben in AChange.</summary>
    ['{3ADBAB46-113E-4AF3-A0E8-E211F8547C66}']
    procedure RegistryChanged(const AChange: TAtlasRegistryChange);
  end;

  /// <summary>Rückruf für jede Änderung der Registry, ohne eigene Klasse mit IAtlasRegistryListener.</summary>
  TAtlasRegistryChangeProc = reference to procedure(const AChange: TAtlasRegistryChange);

  /// <summary>Alles, was ein Modul in Base anmeldet, läuft hierüber und trägt dessen Id (Regel 4). Beim Abmelden
  /// des Moduls löst Base jede Anmeldung in umgekehrter Reihenfolge; danach ist der Scope geschlossen.</summary>
  IAtlasModuleScope = interface
    /// <summary>Kennung des Moduls, dem der Scope gehört.</summary>
    ['{41487819-8DA7-4E6E-AC2B-AB584E0930E7}']
    function ModuleId: string;
    /// <summary>Offen bis zum Abmelden des Moduls.</summary>
    function IsOpen: Boolean;
    /// <summary>ARegistration übernehmen und beim Abmelden lösen. Ist der Scope schon geschlossen, wird sie sofort
    /// gelöst: Nach dem Abmelden bleibt nichts vom Modul angemeldet (Regel 3).</summary>
    procedure Own(const ARegistration: IAtlasRegistration);
    /// <summary>AObject unter AIID mit diesem Modul als Besitzer bereitstellen; AObject muss AIID
    /// unterstützen.</summary>
    function Provide(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;
    /// <summary>Auf Änderungen der Registry hören, bis zum Abmelden des Moduls.</summary>
    function Subscribe(const AListener: IAtlasRegistryListener): IAtlasRegistration;
  end;

  /// <summary>Deskriptor eines Moduls (Regel 1). Das Register eines Moduls meldet ihn nur an; Start, Stop und
  /// IsActive ruft allein Base (Feature-Tabelle).</summary>
  IAtlasModule = interface
    /// <summary>Beschreibung des Moduls: Kennung, Name, Version und Schalter.</summary>
    ['{BE36778B-C910-418F-AE72-CE1C9AD251AB}']
    function Info: TAtlasModuleInfo;
    /// <summary>Startet das Modul.</summary>
    procedure Start;
    /// <summary>Stoppt das Modul.</summary>
    procedure Stop;
    /// <summary>True, solange das Modul läuft.</summary>
    function IsActive: Boolean;
  end;

  /// <summary>Modulliste aus Anmeldungen (Regel 9) und Ablage für Objekte nach Interface-GUID. Besteht ab der
  /// Unit-Initialisierung von Base (Regel 1).</summary>
  IAtlasModuleRegistry = interface
    ['{AC5A806A-1AEF-41E1-B78F-4B039EA312C9}']
    /// <summary>AModule anmelden; liefert seinen Scope. Leere oder schon angemeldete Id:
    /// EAtlasModuleRegistry.</summary>
    function RegisterModule(const AModule: IAtlasModule): IAtlasModuleScope;
    /// <summary>Modul AModuleId abmelden: stoppen, wenn aktiv, dann seinen Scope rückwärts lösen. Ein Fehler hält
    /// den Abbau nicht an; Ergebnis: die fehlgeschlagenen Schritte als „Schritt: Klasse: Meldung“.</summary>
    function UnregisterModule(const AModuleId: string): TArray<string>;
    /// <summary>Angemeldete Module in Reihenfolge der Anmeldung.</summary>
    function Modules: TArray<IAtlasModule>;
    /// <summary>Angemeldetes Modul AModuleId; False, wenn es nicht angemeldet ist.</summary>
    function FindModule(const AModuleId: string; out AModule: IAtlasModule): Boolean;
    /// <summary>Jedes Modul, das sich einmal angemeldet hat, in Reihenfolge der ersten Anmeldung (Regel 9).</summary>
    function Known: TArray<TAtlasKnownModule>;
    /// <summary>Nicht installiertes Modul aus der Liste der bekannten entfernen (der Benutzer räumt auf). False,
    /// wenn es angemeldet oder unbekannt ist.</summary>
    function ForgetModule(const AModuleId: string): Boolean;
    /// <summary>Gehört AHandle zu einem angemeldeten Modul (Regel 8)?</summary>
    function IsModuleHandle(AHandle: NativeUInt): Boolean;
    /// <summary>AObject unter AIID mit Base als Besitzer bereitstellen; Module nehmen
    /// IAtlasModuleScope.Provide.</summary>
    function Provide(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;
    /// <summary>Alle unter AIID bereitgestellten Objekte in Reihenfolge der Bereitstellung.</summary>
    function FindAll(const AIID: TGUID): TArray<IInterface>;
    /// <summary>Wie FindAll, mit dem Besitzer jedes Objekts.</summary>
    function Provisions(const AIID: TGUID): TArray<TAtlasProvided>;
    /// <summary>Auf Änderungen hören; Module nehmen IAtlasModuleScope.Subscribe.</summary>
    function Subscribe(const AListener: IAtlasRegistryListener): IAtlasRegistration;
  end;

  /// <summary>AOnChange bei jeder Änderung von ARegistry rufen, bis Revoke der Anmeldung; ohne Registry nil. Die
  /// Shell reicht so das Hören auf die Registry an Teile, die keinen eigenen Hörer anlegen.</summary>
  TAtlasRegistrySubscribe = reference to function(const ARegistry: IAtlasModuleRegistry;
    const AOnChange: TAtlasRegistryChangeProc): IAtlasRegistration;

  /// <summary>Falsche Benutzung der Registry (leere oder doppelte Modul-Id, Objekt ohne das Interface).</summary>
  EAtlasModuleRegistry = class(Exception);

implementation

end.
