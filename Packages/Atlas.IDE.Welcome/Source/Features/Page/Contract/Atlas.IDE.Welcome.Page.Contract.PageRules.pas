/// <summary>Vertrag der kleineren Karten, des Projektverlaufs und der Suche zwischen Shell und Feature.</summary>
/// <remarks>
/// Zustand, Einrichtung, Entdecken, Hilfe, Gruß, Projektliste, Projektverlauf und Suche: Was die Shell vom Feature
/// braucht, ohne dessen Logik selbst einzubinden. Umgesetzt in Atlas.IDE.Welcome.Page.Providers.*; die Shell erzeugt
/// die Umsetzung.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.PageRules;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Views;

const
  /// <summary>Kleinste und größte Anzahl für welcomePage.maxProjects.</summary>
  cAtlasProjectsMinCount = 1;
  cAtlasProjectsMaxCount = 30;
  /// <summary>„Atlas unterstützen“: Spendenseite (PayPal), fest; nichts wird gesendet.</summary>
  cAtlasDonateUrl = 'https://www.paypal.com/paypalme/xKnockOut288';

type
  /// <summary>Gewählte Reihen des Projektverlaufs.</summary>
  TAtlasTrendSeriesList = TArray<TAtlasTrendSeries>;

  /// <summary>Projektverlauf: Reihen der Einstellung, Projektwahl und Ansicht.</summary>
  IAtlasTrendRules = interface
    ['{6C850DDF-E39D-5955-907C-26D03F025A31}']
    /// <summary>Reihen aus einer Liste von Namen (Komma, Semikolon oder Leerzeichen; Groß-/Kleinschreibung egal),
    /// in der Reihenfolge der Kacheln, jede einmal; unbekannte fallen weg.</summary>
    function ParseSeries(const AText: string): TAtlasTrendSeriesList;
    /// <summary>Umkehrung von ParseSeries: "warnings,todos".</summary>
    function SeriesText(const ASeries: TAtlasTrendSeriesList): string;
    /// <summary>Normierte Liste: bekannte Namen in Kachel-Reihenfolge, durch Komma getrennt.</summary>
    function NormalizeSeries(const AText: string): string;
    /// <summary>Projekt für den Verlauf: ASelected, wenn es in AProjects steht, sonst das oberste; '' ohne.</summary>
    function Choose(const AProjects: TArray<string>; const ASelected: string): string;
    /// <summary>Ansicht für die Zusammenfassung ASummary mit den Reihen ASeries und höchstens ALimit Punkten.
    /// </summary>
    function View(const ASummary: TAtlasProjectSummary; const ASeries: TAtlasTrendSeriesList;
      ALimit: Integer): TAtlasTrendView;
  end;

  /// <summary>Suche im Kopf: Treffer bewerten und zuletzt geöffnete Projekte.</summary>
  IAtlasHitRules = interface
    ['{75FA9C20-8607-510E-BBE7-A5BC283FE1B9}']
    /// <summary>Gruppen in fester Reihenfolge, je begrenzt auf die Obergrenze der Gruppe; Gruppen ohne Treffer fehlen,
    /// außer Symbole mit ASymbolHint.</summary>
    function Search(const APattern: string; const ACandidates: TArray<TAtlasWelcomeHit>;
      const ASymbolHint: string): TArray<TAtlasWelcomeSearchResult>;
    /// <summary>Projektdateien aus den Werten von „Closed Projects“ (Name, Text), zuletzt geöffnete zuerst,
    /// ohne Duplikate.</summary>
    function RecentProjects(const AValues: TArray<TPair<string, string>>): TArray<string>;
    /// <summary>Ist AFileName eine Projektdatei (.dproj, .dpr, .dpk, .groupproj)?</summary>
    function IsProjectFile(const AFileName: string): Boolean;
  end;

  /// <summary>Kleinere Karten: Zustand, Einrichtung, Entdecken, Hilfe, Gruß und Projektliste.</summary>
  IAtlasCardRules = interface
    ['{AF6D9811-11F7-5953-B35C-F3EE08945B69}']
    /// <summary>Die fünf Zeilen in fester Reihenfolge aus den Zeilen des Statusfelds (#591).</summary>
    function StateRows(const AItems: TArray<IAtlasStatusItem>): TAtlasStateRows;
    /// <summary>Fingerabdruck alles Sichtbaren (Zustand, Text, Zusatz, Tooltip, Aktion je Zeile).</summary>
    function StateSignature(const ARows: TAtlasStateRows): string;
    /// <summary>Kachel zeigen: AEnabled (welcomePage.statusTile) und, mit AOnlyProblems
    /// (welcomePage.statusTile.onlyProblems), nur bei einer gelben oder roten Zeile.</summary>
    function StateVisible(AEnabled, AOnlyProblems: Boolean; const ARows: TAtlasStateRows): Boolean;
    /// <summary>Lauf nach dem Ende eines Schritts.</summary>
    function SetupFinished(ASucceeded: Boolean): TAtlasSetupRun;
    /// <summary>Alter der letzten Nutzung ALastUsed bei ATotal gezählten Aufrufen; ohne Zählung (ATracking) kein
    /// Hinweis.</summary>
    function TipAge(ATracking: Boolean; ATotal: Integer; ALastUsed, ANow: TDateTime): TAtlasDiscoverAge;
    /// <summary>Lokale Doku oder die Seite im Netz.</summary>
    function DocsTarget(const APluginDir: string; const AExists: TFunc<string, Boolean>): string;
    /// <summary>Vorname aus ADisplayName („Anna Muster“, „Muster, Anna“), sonst aus AUserName
    /// („anna.muster“, „DOMÄNE\anna“); '' ohne beides.</summary>
    function FirstName(const ADisplayName, AUserName: string): string;
    /// <summary>Einträge zu ARecent (Reihenfolge der IDE), jedes Projekt einmal, ohne entfernte, höchstens AMax
    /// (auf die Grenzen der Einstellung begrenzt).</summary>
    function ProjectEntries(const ARecent: TArray<string>; const ALoad: TAtlasProjectSummaryLoader;
      AMax: Integer): TAtlasProjectEntries;
  end;

implementation

end.
