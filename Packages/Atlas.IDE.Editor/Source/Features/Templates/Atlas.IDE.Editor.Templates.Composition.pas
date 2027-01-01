/// <summary>Setzt die Code-Vorlagen mit Atlas-Platzhaltern zusammen und meldet sie an und ab.</summary>
/// <remarks>Install legt auch den Adapter der Engine an; Scripts liefert ihn, die Shell meldet ihn über den Scope an
/// (#2656).</remarks>
unit Atlas.IDE.Editor.Templates.Composition;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeTemplates,
  Atlas.IDE.Editor.Templates.Contract,
  Atlas.IDE.Editor.Templates.Hosting.Place,
  Atlas.IDE.Editor.Templates.Hosting.Scripts;

type
  /// <summary>Besitzer der Code-Vorlagen.</summary>
  TAtlasTemplatesComposition = record
  private class var
    /// <summary>Anbieter für die Engine; nil, solange nicht angemeldet.</summary>
    FEngine: IAtlasCodeTemplateScripts;
    FScripts: TAtlasIdeTemplateScripts;
  public
    /// <summary>Befehle des Hostings; ohne Install tun sie nichts.</summary>
    class function Actions: TAtlasTemplateActions; static;
    /// <summary>Anmelden: ASession liefert die laufende Sitzung, AIssue das begonnene Issue, AMessage schreibt eine
    /// Zeile in die Meldungsansicht. Meldet eine frühere Anmeldung vorher ab.</summary>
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
  Atlas.IDE.Editor.Templates.Adapters.Scripts;

{ TAtlasTemplatesComposition }

class function TAtlasTemplatesComposition.Actions: TAtlasTemplateActions;
begin
  Result := Default(TAtlasTemplateActions);
  Result.Insert :=
    procedure
    begin
      if FScripts <> nil then
      begin
        FScripts.InsertChosen;
      end;
    end;
  Result.ApplySettings :=
    procedure
    begin
      if FScripts <> nil then
      begin
        FScripts.ApplySettings;
      end;
    end;
end;

class procedure TAtlasTemplatesComposition.Install(const ASession: TAtlasTemplateSessionFunc;
  const AIssue: TAtlasTemplateIssueFunc; const AMessage: TProc<string>);
var
  mRules: IAtlasTemplateRules;
  mPlace: IAtlasTemplatePlace;
begin
  Uninstall;
  mRules := TAtlasTemplateRules.New;
  mPlace := TAtlasIdeTemplatePlace.Create(mRules, ASession);
  FEngine := TAtlasTemplateScriptsAdapter.Create(mRules, mPlace, AIssue,
    function: Boolean
    begin
      // Wer den Anbieter nach dem Abmelden noch hält, bekommt nichts mehr.
      Result := (FEngine <> nil) and TAtlasIdeTemplateScripts.Enabled;
    end);
  FScripts := TAtlasIdeTemplateScripts.Create(mRules, AMessage);
end;

class function TAtlasTemplatesComposition.Scripts: IAtlasCodeTemplateScripts;
begin
  Result := FEngine;
end;

class function TAtlasTemplatesComposition.Visible: Boolean;
begin
  Result := TAtlasIdeTemplateScripts.Enabled;
end;

class procedure TAtlasTemplatesComposition.Uninstall;
begin
  FEngine := nil;
  FreeAndNil(FScripts);
end;

end.
