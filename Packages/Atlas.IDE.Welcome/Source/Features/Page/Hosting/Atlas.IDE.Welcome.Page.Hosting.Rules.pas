/// <summary>Ablage der Regeln, nach denen die Ansichten der Willkommensseite entscheiden und formatieren.</summary>
/// <remarks>
/// Die Regeln, nach denen die Ansichten der Willkommensseite entscheiden und formatieren
/// (Atlas.IDE.Welcome.Page.Contract.Rules). Die Shell setzt sie beim Anmelden des Moduls mit Use und nimmt sie
/// beim Abmelden mit Release zurück; die Ansichten fragen nur hier.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.Rules;

interface

uses
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.IDE.Welcome.Page.Contract.Rules;

type
  TAtlasWelcomeRules = class
  strict private
    class var FSet: TAtlasWelcomeRuleSet;
  public
    /// <summary>Übernimmt die Regeln ASet beim Anmelden des Moduls.</summary>
    class procedure Use(const ASet: TAtlasWelcomeRuleSet); static;
    /// <summary>Gibt die Regeln beim Abmelden des Moduls frei.</summary>
    class procedure Release; static;
    /// <summary>Regeln der Tafel.</summary>
    class function Board: IAtlasWelcomeBoardRules; static;
    /// <summary>Regeln des Bereichs „Weiterarbeiten“.</summary>
    class function Work: IAtlasWelcomeContinueRules; static;
    /// <summary>Regeln von Kopf, Hilfe und Tipps.</summary>
    class function Header: IAtlasWelcomeHeaderRules; static;
    /// <summary>Regeln des Bereichs „Projekte“.</summary>
    class function Projects: IAtlasWelcomeProjectRules; static;
    /// <summary>Regeln der Schnellaktionen.</summary>
    class function QuickActions: IAtlasWelcomeQuickActionRules; static;
    /// <summary>Regeln des Suchfelds.</summary>
    class function Search: IAtlasWelcomeSearchRules; static;
    /// <summary>Regeln der Karte „Projekt einrichten“.</summary>
    class function Setup: IAtlasWelcomeSetupRules; static;
    /// <summary>Regeln der Bereiche „Zustand“, „Trends“, „Ungesichert“ und „Neu in Atlas“.</summary>
    class function Status: IAtlasWelcomeStatusRules; static;
    /// <summary>Schritte beim Scrollen der Seite.</summary>
    class function Scroll: IAtlasWelcomeScrollRules; static;
    /// <summary>Eingaben des Dialogs „Kachel bearbeiten“.</summary>
    class function OwnTiles: IAtlasOwnTileInputRules; static;
  end;

implementation

{ TAtlasWelcomeRules }

class procedure TAtlasWelcomeRules.Use(const ASet: TAtlasWelcomeRuleSet);
begin
  FSet := ASet;
end;

class procedure TAtlasWelcomeRules.Release;
begin
  FSet := Default(TAtlasWelcomeRuleSet);
end;

class function TAtlasWelcomeRules.Board: IAtlasWelcomeBoardRules;
begin
  Result := FSet.Board;
end;

class function TAtlasWelcomeRules.Work: IAtlasWelcomeContinueRules;
begin
  Result := FSet.Work;
end;

class function TAtlasWelcomeRules.Header: IAtlasWelcomeHeaderRules;
begin
  Result := FSet.Header;
end;

class function TAtlasWelcomeRules.Projects: IAtlasWelcomeProjectRules;
begin
  Result := FSet.Projects;
end;

class function TAtlasWelcomeRules.QuickActions: IAtlasWelcomeQuickActionRules;
begin
  Result := FSet.QuickActions;
end;

class function TAtlasWelcomeRules.Search: IAtlasWelcomeSearchRules;
begin
  Result := FSet.Search;
end;

class function TAtlasWelcomeRules.Setup: IAtlasWelcomeSetupRules;
begin
  Result := FSet.Setup;
end;

class function TAtlasWelcomeRules.Status: IAtlasWelcomeStatusRules;
begin
  Result := FSet.Status;
end;

class function TAtlasWelcomeRules.Scroll: IAtlasWelcomeScrollRules;
begin
  Result := FSet.Scroll;
end;

class function TAtlasWelcomeRules.OwnTiles: IAtlasOwnTileInputRules;
begin
  Result := FSet.OwnTiles;
end;

initialization

finalization
  TAtlasWelcomeRules.Release;

end.
