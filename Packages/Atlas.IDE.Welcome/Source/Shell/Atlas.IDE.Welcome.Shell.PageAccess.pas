/// <summary>Zugang der Shell zu den Regeln und zur Liste der Bereiche des Features Page.</summary>
/// <remarks>
/// Die Shell nutzt die Logik der Willkommensseite nur über die Verträge Atlas.IDE.Welcome.Page.Contract.*. Hier
/// erzeugt sie die Umsetzungen. Die Regeln (TAtlasPageRules) haben keinen Zustand, deshalb je Aufruf eine eigene. So
/// gibt es nichts, was beim Abmelden des Moduls zu lösen wäre, und Abfragen im Hintergrund dürfen sie auch danach noch
/// benutzen.
/// TAtlasWelcomeSections hält die eine Liste der Bereiche (#753): Default legt sie beim ersten Zugriff an,
/// ReleaseDefault löst sie beim Abmelden des Moduls; nur im Hauptthread.</remarks>
unit Atlas.IDE.Welcome.Shell.PageAccess;

interface

uses
  Atlas.IDE.Welcome.Page.Contract.Layouts,
  Atlas.IDE.Welcome.Page.Contract.News,
  Atlas.IDE.Welcome.Page.Contract.PageRules,
  Atlas.IDE.Welcome.Page.Contract.QuickActions,
  Atlas.IDE.Welcome.Page.Contract.Rules,
  Atlas.IDE.Welcome.Page.Contract.Sections,
  Atlas.IDE.Welcome.Page.Contract.Unsaved,
  Atlas.IDE.Welcome.Page.Contract.Work;

type
  /// <summary>Regeln des Features nach Bereichen.</summary>
  TAtlasPageRules = class
  public
    /// <summary>Schritte von „Weiterarbeiten“: Arbeitsstand bilden, Plan zum Fortsetzen, Abfragen.</summary>
    class function Steps: IAtlasContinueStepRules; static;
    /// <summary>Arbeitsstände je Issue: lesen, schreiben, auswählen.</summary>
    class function Issues: IAtlasIssueWorkRules; static;
    /// <summary>Gemerkte Stellen: Fundstelle eines Favoriten und Projekte einer Gruppe.</summary>
    class function Saved: IAtlasSavedRules; static;
    /// <summary>Bereich „Nicht gesichert“: Stand abfragen, zusammenführen, speichern und anzeigen.</summary>
    class function Unsaved: IAtlasUnsavedRules; static;
    /// <summary>Schnellaktionen: Einstellungen lesen, Knöpfe, Ziele, Testprojekte und nächster Schritt.</summary>
    class function QuickActions: IAtlasQuickActionStepRules; static;
    /// <summary>Leere Stände der Schnellaktionen; AKeyOf bildet den Schlüssel eines Projekts.</summary>
    class function NewQuickActionRuns(const AKeyOf: TAtlasQuickActionKeyOf): IAtlasQuickActionRuns; static;
    /// <summary>Karte „Neu in Atlas“: Datei lesen, Versionen auswählen, Einstellung.</summary>
    class function News: IAtlasWhatsNewRules; static;
    /// <summary>Projektverlauf: Reihen der Einstellung, Projektwahl und Ansicht.</summary>
    class function Trends: IAtlasTrendRules; static;
    /// <summary>Suche im Kopf: Treffer bewerten und zuletzt geöffnete Projekte.</summary>
    class function Hits: IAtlasHitRules; static;
    /// <summary>Kleinere Karten: Zustand, Einrichtung, Entdecken, Hilfe, Gruß und Projektliste.</summary>
    class function Cards: IAtlasCardRules; static;
    /// <summary>Layouts lesen, schreiben und ändern.</summary>
    class function Layouts: IAtlasWelcomeLayoutRules; static;
    /// <summary>Anordnung der Bereiche (Spalten, Breiten, Verschieben).</summary>
    class function Board: IAtlasWelcomeBoardRules; static;
  end;

  /// <summary>Zugang zur Liste der Bereiche.</summary>
  TAtlasWelcomeSections = class
  strict private
    class var FDefault: IAtlasWelcomeSections;
  public
    /// <summary>Bereiche des Plugins; Tests legen eigene an.</summary>
    class function Default: IAtlasWelcomeSections; static;
    /// <summary>Löst die gemeinsame Liste.</summary>
    class procedure ReleaseDefault; static;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Providers.LayoutRules,
  Atlas.IDE.Welcome.Page.Providers.NewsRules,
  Atlas.IDE.Welcome.Page.Providers.PageRules,
  Atlas.IDE.Welcome.Page.Providers.QuickActionRules,
  Atlas.IDE.Welcome.Page.Providers.QuickActionRuns,
  Atlas.IDE.Welcome.Page.Providers.Rules,
  Atlas.IDE.Welcome.Page.Providers.Sections,
  Atlas.IDE.Welcome.Page.Providers.UnsavedRules,
  Atlas.IDE.Welcome.Page.Providers.WorkRules;

{ TAtlasPageRules }

class function TAtlasPageRules.Steps: IAtlasContinueStepRules;
begin
  Result := TAtlasContinueStepRules.Create;
end;

class function TAtlasPageRules.Issues: IAtlasIssueWorkRules;
begin
  Result := TAtlasIssueWorkRules.Create;
end;

class function TAtlasPageRules.Saved: IAtlasSavedRules;
begin
  Result := TAtlasSavedRules.Create;
end;

class function TAtlasPageRules.Unsaved: IAtlasUnsavedRules;
begin
  Result := TAtlasUnsavedRules.Create;
end;

class function TAtlasPageRules.QuickActions: IAtlasQuickActionStepRules;
begin
  Result := TAtlasQuickActionStepRules.Create;
end;

class function TAtlasPageRules.NewQuickActionRuns(const AKeyOf: TAtlasQuickActionKeyOf): IAtlasQuickActionRuns;
begin
  Result := TAtlasQuickActionRuns.Create(AKeyOf);
end;

class function TAtlasPageRules.News: IAtlasWhatsNewRules;
begin
  Result := TAtlasWhatsNewRules.Create;
end;

class function TAtlasPageRules.Trends: IAtlasTrendRules;
begin
  Result := TAtlasTrendRules.Create;
end;

class function TAtlasPageRules.Hits: IAtlasHitRules;
begin
  Result := TAtlasHitRules.Create;
end;

class function TAtlasPageRules.Cards: IAtlasCardRules;
begin
  Result := TAtlasCardRules.Create;
end;

class function TAtlasPageRules.Layouts: IAtlasWelcomeLayoutRules;
begin
  Result := TAtlasWelcomeLayoutRules.Create;
end;

class function TAtlasPageRules.Board: IAtlasWelcomeBoardRules;
begin
  Result := TAtlasWelcomeBoardRules.Create;
end;

{ TAtlasWelcomeSections }

class function TAtlasWelcomeSections.Default: IAtlasWelcomeSections;
begin
  if FDefault = nil then
  begin
    FDefault := TAtlasWelcomeSectionList.Create;
  end;
  Result := FDefault;
end;

class procedure TAtlasWelcomeSections.ReleaseDefault;
begin
  FDefault := nil;
end;

end.
