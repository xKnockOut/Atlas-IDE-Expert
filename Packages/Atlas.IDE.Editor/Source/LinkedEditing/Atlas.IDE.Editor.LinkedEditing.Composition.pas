unit Atlas.IDE.Editor.LinkedEditing.Composition;

// Setzt die Befehle des Features „Bezeichner mitziehen“ (#658) aus dem Hosting zusammen (TAtlasLinkedEditingActions);
// Install meldet das Hosting an und setzt sie in TAtlasEditorFeatureActions, Uninstall leert sie und meldet das Hosting
// ab.

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.LinkedEditing.Contract,
  Atlas.IDE.Editor.LinkedEditing.Hosting.Editor;

type
  TAtlasLinkedEditingComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasLinkedEditingActions; static;
    /// <summary>Bezeichner mitziehen (#658; ABusy: gesperrt, AStatus: Statusfeld) anmelden und die Befehle
    /// setzen.</summary>
    class procedure Install(const ABusy: TFunc<Boolean>; const AStatus: TAtlasLinkedStatusProc); static;
    /// <summary>Befehle leeren, Hosting abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.IDE.Editor.Commands.FeatureActions,
  Atlas.IDE.Editor.LinkedEditing.Providers.Rules,
  Atlas.IDE.Foundation.Host;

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
    var
      mView: IOTAEditView;
    begin
      if Supports(AView, IOTAEditView, mView) then
      begin
        TAtlasIdeLinkedEditing.EditorModified(mView);
      end;
    end;
end;

class procedure TAtlasLinkedEditingComposition.Install(const ABusy: TFunc<Boolean>;
  const AStatus: TAtlasLinkedStatusProc);
begin
  TAtlasIdeLinkedEditing.Install(ABusy, TAtlasIdeHost.RunningSession, AStatus, TAtlasLinkedEditingRules.New);
  TAtlasEditorFeatureActions.LinkedEditing := Actions;
end;

class procedure TAtlasLinkedEditingComposition.Uninstall;
begin
  TAtlasEditorFeatureActions.LinkedEditing := Default(TAtlasLinkedEditingActions);
  TAtlasIdeLinkedEditing.Uninstall;
end;

end.
