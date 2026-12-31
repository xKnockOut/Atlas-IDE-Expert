/// <summary>Was die Quellen der Willkommensseite vom Feature und von der Shell bekommen: Regeln, Bereiche,
/// Einstellungen.</summary>
/// <remarks>
/// Die Quellen der Bereiche sind Host-Adapters und binden Providers und Hosting nicht ein. Die Shell erzeugt die
/// Umsetzungen, füllt diesen Record (Atlas.IDE.Welcome.Shell.AdapterAccess) und gibt ihn jeder Quelle im Konstruktor
/// mit. Die Regeln haben keinen Zustand und gelten auch für Abfragen im Hintergrund.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.Access;

interface

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Foundation.Settings,
  Atlas.IDE.Welcome.Page.Contract.News,
  Atlas.IDE.Welcome.Page.Contract.PageRules,
  Atlas.IDE.Welcome.Page.Contract.QuickActions,
  Atlas.IDE.Welcome.Page.Contract.Sections,
  Atlas.IDE.Welcome.Page.Contract.Unsaved,
  Atlas.IDE.Welcome.Page.Contract.Work;

type
  /// <summary>Leere Stände der Schnellaktionen; AKeyOf bildet den Schlüssel eines Projekts.</summary>
  TAtlasQuickActionRunsCreate = reference to function(const AKeyOf: TAtlasQuickActionKeyOf): IAtlasQuickActionRuns;

  /// <summary>Zuletzt geöffnete Projekte der IDE; eine nicht lesbare Registry wirft eine Ausnahme.</summary>
  TAtlasPageProjectLists = record
    /// <summary>Liste „Wieder öffnen“.</summary>
    Closed: TFunc<TArray<string>>;
    /// <summary>Favoriten der Willkommensseite zuerst, dann „Wieder öffnen“.</summary>
    Recent: TFunc<TArray<string>>;
  end;

  /// <summary>Zugang einer Quelle; alle Felder sind gesetzt.</summary>
  TAtlasPageAccess = record
    /// <summary>Schritte von „Weiterarbeiten“: Arbeitsstand bilden, Plan zum Fortsetzen, Abfragen.</summary>
    Steps: IAtlasContinueStepRules;
    /// <summary>Arbeitsstände je Issue: lesen, schreiben, auswählen.</summary>
    Issues: IAtlasIssueWorkRules;
    /// <summary>Gemerkte Stellen: Fundstelle eines Favoriten und Projekte einer Gruppe.</summary>
    Saved: IAtlasSavedRules;
    /// <summary>Bereich „Nicht gesichert“: Stand abfragen, zusammenführen, speichern und anzeigen.</summary>
    Unsaved: IAtlasUnsavedRules;
    /// <summary>Schnellaktionen: Einstellungen lesen, Knöpfe, Ziele, Testprojekte und nächster Schritt.</summary>
    QuickActions: IAtlasQuickActionStepRules;
    /// <summary>Karte „Neu in Atlas“: Datei lesen, Versionen auswählen, Einstellung.</summary>
    News: IAtlasWhatsNewRules;
    /// <summary>Projektverlauf: Reihen der Einstellung, Projektwahl und Ansicht.</summary>
    Trends: IAtlasTrendRules;
    /// <summary>Suche im Kopf: Treffer bewerten und zuletzt geöffnete Projekte.</summary>
    Hits: IAtlasHitRules;
    /// <summary>Kleinere Karten: Zustand, Einrichtung, Entdecken, Hilfe, Gruß und Projektliste.</summary>
    Cards: IAtlasCardRules;
    /// <summary>Liste der Bereiche des Plugins.</summary>
    Sections: IAtlasWelcomeSections;
    /// <summary>Legt die Stände der Schnellaktionen an.</summary>
    NewRuns: TAtlasQuickActionRunsCreate;
    /// <summary>Legt die Liste der gemerkten Stellen an; angeheftete Favoriten liest sie bei jedem Collect
    /// neu.</summary>
    NewSavedList: TFunc<IAtlasSavedList>;
    /// <summary>Einstellungen der Willkommensseite.</summary>
    Settings: TAtlasWelcomeSettingsAccess;
    /// <summary>Zuletzt geöffnete Projekte.</summary>
    Projects: TAtlasPageProjectLists;
  end;

implementation

end.
