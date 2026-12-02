unit Atlas.IDE.Welcome.Page.Hosting.Rules;

// Die Regeln, nach denen die Ansichten der Willkommensseite entscheiden und formatieren
// (Atlas.IDE.Welcome.Page.Contract.Rules). Die Shell setzt sie beim Anmelden des Moduls mit Use und nimmt sie
// beim Abmelden mit Release zurück; die Ansichten fragen nur hier.

interface

uses
  Atlas.IDE.Welcome.Page.Contract.Rules;

type
  TAtlasWelcomeRules = class
  strict private
    class var FSet: TAtlasWelcomeRuleSet;
  public
    class procedure Use(const ASet: TAtlasWelcomeRuleSet); static;
    class procedure Release; static;
    class function Board: IAtlasWelcomeBoardRules; static;
    class function Work: IAtlasWelcomeContinueRules; static;
    class function Header: IAtlasWelcomeHeaderRules; static;
    class function Projects: IAtlasWelcomeProjectRules; static;
    class function QuickActions: IAtlasWelcomeQuickActionRules; static;
    class function Search: IAtlasWelcomeSearchRules; static;
    class function Setup: IAtlasWelcomeSetupRules; static;
    class function Status: IAtlasWelcomeStatusRules; static;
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

initialization

finalization
  TAtlasWelcomeRules.Release;

end.
