/// <summary>Setzt die Befehle von „Bezeichner live mitziehen“ aus dem Hosting zusammen.</summary>
/// <remarks>
/// Install meldet das Hosting mit der Sitzung aus der Shell an, Uninstall meldet es ab. Die Befehle setzt die Shell.
/// </remarks>
unit Atlas.IDE.Editor.LinkedEditing.Composition;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.Surfaces,
  Atlas.IDE.Editor.LinkedEditing.Contract,
  Atlas.IDE.Editor.LinkedEditing.Hosting.Editor;

type
  /// <summary>Zusammensetzung des Features.</summary>
  TAtlasLinkedEditingComposition = record
  private class var
    FEditing: TAtlasIdeLinkedEditing;
  public
    /// <summary>Befehle des Hostings; ohne Install tun sie nichts.</summary>
    class function Actions: TAtlasLinkedEditingActions; static;
    /// <summary>Werden gerade Bezeichner mitgezogen? Ohne Install False.</summary>
    class function Active: Boolean; static;
    /// <summary>Bezeichner mitziehen (#658; ABusy: gesperrt, ASession: laufende Sitzung, AStatus: Statusfeld,
    /// ASurfaceOf: Puffer einer Ansicht) anmelden.</summary>
    class procedure Install(const ABusy: TFunc<Boolean>; const ASession: TAtlasSessionFunc;
      const AStatus: TAtlasLinkedStatusProc; const ASurfaceOf: TAtlasEditSurfaceFactory); static;
    /// <summary>Hosting abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.IDE.Editor.LinkedEditing.Providers.Query,
  Atlas.IDE.Editor.LinkedEditing.Providers.Rules;

{ TAtlasLinkedEditingComposition }

class function TAtlasLinkedEditingComposition.Actions: TAtlasLinkedEditingActions;
begin
  Result := Default(TAtlasLinkedEditingActions);
  Result.Dismiss :=
    procedure
    begin
      if FEditing <> nil then
      begin
        FEditing.Dismiss;
      end;
    end;
  Result.Modified :=
    procedure(AView: IInterface)
    begin
      if FEditing <> nil then
      begin
        FEditing.ViewModified(AView);
      end;
    end;
end;

class function TAtlasLinkedEditingComposition.Active: Boolean;
begin
  Result := (FEditing <> nil) and FEditing.Active;
end;

class procedure TAtlasLinkedEditingComposition.Install(const ABusy: TFunc<Boolean>;
  const ASession: TAtlasSessionFunc; const AStatus: TAtlasLinkedStatusProc;
  const ASurfaceOf: TAtlasEditSurfaceFactory);
begin
  if FEditing = nil then
  begin
    FEditing := TAtlasIdeLinkedEditing.Create(ABusy, AStatus, TAtlasLinkedEditingRules.New,
      TAtlasLinkedEditingQuery.New(ASession), ASurfaceOf);
  end;
end;

class procedure TAtlasLinkedEditingComposition.Uninstall;
begin
  FreeAndNil(FEditing);
end;

end.
