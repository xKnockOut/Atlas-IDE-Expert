/// <summary>Setzt die Befehle von „Bezeichner live mitziehen“ aus dem Hosting zusammen.</summary>
/// <remarks>
/// Setzt die Befehle des Features „Bezeichner mitziehen“ (#658) aus dem Hosting zusammen (TAtlasLinkedEditingActions);
/// Install meldet das Hosting mit der Sitzung aus der Shell an, Uninstall meldet es ab. Die Befehle setzt die Shell.
/// </remarks>
unit Atlas.IDE.Editor.LinkedEditing.Composition;

interface

uses
  System.SysUtils,
  Atlas.ToolsApi.Editor.Surfaces,
  Atlas.IDE.Editor.LinkedEditing.Contract,
  Atlas.IDE.Editor.LinkedEditing.Hosting.Query,
  Atlas.IDE.Editor.LinkedEditing.Hosting.Editor;

type
  TAtlasLinkedEditingComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasLinkedEditingActions; static;
    /// <summary>Bezeichner mitziehen (#658; ABusy: gesperrt, ASession: laufende Sitzung, AStatus: Statusfeld,
    /// ASurfaceOf: Puffer einer Ansicht) anmelden.</summary>
    class procedure Install(const ABusy: TFunc<Boolean>; const ASession: TAtlasLinkedSessionFunc;
      const AStatus: TAtlasLinkedStatusProc; const ASurfaceOf: TAtlasEditSurfaceFactory); static;
    /// <summary>Hosting abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.IDE.Editor.LinkedEditing.Providers.Rules;

{ TAtlasLinkedEditingComposition }

class function TAtlasLinkedEditingComposition.Actions: TAtlasLinkedEditingActions;
begin
  Result := Default(TAtlasLinkedEditingActions);
  Result.Dismiss :=
    procedure
    begin
      TAtlasIdeLinkedEditing.Dismiss;
    end;
  Result.Modified :=
    procedure(AView: IInterface)
    begin
      TAtlasIdeLinkedEditing.ViewModified(AView);
    end;
end;

class procedure TAtlasLinkedEditingComposition.Install(const ABusy: TFunc<Boolean>;
  const ASession: TAtlasLinkedSessionFunc; const AStatus: TAtlasLinkedStatusProc;
  const ASurfaceOf: TAtlasEditSurfaceFactory);
begin
  TAtlasIdeLinkedEditing.Install(ABusy, ASession, AStatus, TAtlasLinkedEditingRules.New, ASurfaceOf);
end;

class procedure TAtlasLinkedEditingComposition.Uninstall;
begin
  TAtlasIdeLinkedEditing.Uninstall;
end;

end.
