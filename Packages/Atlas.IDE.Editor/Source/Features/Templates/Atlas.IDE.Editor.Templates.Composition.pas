/// <summary>Setzt die Code-Vorlagen mit Atlas-Platzhaltern zusammen und meldet sie an und ab.</summary>
/// <remarks>
/// Setzt die Code-Vorlagen mit Atlas-Platzhaltern (#2656) zusammen: Install meldet das Hosting mit den Rechnungen aus
/// den Providers an und legt den Adapter der Engine an, Scripts liefert ihn (die Shell meldet ihn über den Scope an),
/// Actions die Befehle für Palette und Einstellungen, Uninstall meldet ab.</remarks>
unit Atlas.IDE.Editor.Templates.Composition;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeTemplates,
  Atlas.IDE.Editor.Templates.Contract,
  Atlas.IDE.Editor.Templates.Hosting.Place;

type
  TAtlasTemplatesComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasTemplateActions; static;
    /// <summary>Anmelden: ASession liefert die laufende Sitzung, AIssue das begonnene Issue, AMessage schreibt eine
    /// Zeile in die Meldungsansicht.</summary>
    class procedure Install(const ASession: TAtlasTemplateSessionFunc; const AIssue: TAtlasTemplateIssueFunc;
      const AMessage: TProc<string>); static;
    /// <summary>Anbieter für IAtlasCodeTemplateScripts; nil vor Install.</summary>
    class function Scripts: IAtlasCodeTemplateScripts; static;
    /// <summary>Ist „Atlas-Vorlage einfügen …“ sichtbar (editor.templateScripts an)?</summary>
    class function Visible: Boolean; static;
    /// <summary>Abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Templates.Providers.Rules,
  Atlas.IDE.Editor.Templates.Adapters.Scripts,
  Atlas.IDE.Editor.Templates.Hosting.Scripts;

var
  /// <summary>Anbieter für die Engine; nil, solange nicht angemeldet.</summary>
  GScripts: IAtlasCodeTemplateScripts;

{ TAtlasTemplatesComposition }

class function TAtlasTemplatesComposition.Actions: TAtlasTemplateActions;
begin
  Result := Default(TAtlasTemplateActions);
  Result.Insert :=
    procedure
    begin
      TAtlasIdeTemplateScripts.InsertChosen;
    end;
  Result.ApplySettings :=
    procedure
    begin
      TAtlasIdeTemplateScripts.ApplySettings;
    end;
end;

class procedure TAtlasTemplatesComposition.Install(const ASession: TAtlasTemplateSessionFunc;
  const AIssue: TAtlasTemplateIssueFunc; const AMessage: TProc<string>);
var
  mRules: IAtlasTemplateRules;
  mPlace: IAtlasTemplatePlace;
begin
  mRules := TAtlasTemplateRules.New;
  mPlace := TAtlasIdeTemplatePlace.Create(mRules, ASession);
  GScripts := TAtlasTemplateScriptsAdapter.Create(mRules, mPlace, AIssue,
    function: Boolean
    begin
      // Wer den Anbieter nach dem Abmelden noch hält, bekommt nichts mehr.
      Result := (GScripts <> nil) and TAtlasIdeTemplateScripts.Enabled;
    end);
  TAtlasIdeTemplateScripts.Install(mRules, AMessage);
end;

class function TAtlasTemplatesComposition.Scripts: IAtlasCodeTemplateScripts;
begin
  Result := GScripts;
end;

class function TAtlasTemplatesComposition.Visible: Boolean;
begin
  Result := TAtlasIdeTemplateScripts.Enabled;
end;

class procedure TAtlasTemplatesComposition.Uninstall;
begin
  GScripts := nil;
  TAtlasIdeTemplateScripts.Uninstall;
end;

end.
