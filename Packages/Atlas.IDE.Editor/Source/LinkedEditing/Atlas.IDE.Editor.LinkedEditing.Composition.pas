unit Atlas.IDE.Editor.LinkedEditing.Composition;

// Setzt die Befehle des Features „Bezeichner mitziehen“ (#658) aus dem Hosting zusammen (TAtlasLinkedEditingActions);
// die Composition des Moduls reicht sie beim Start an TAtlasEditorFeatureActions und leert sie beim Stop.

interface

uses
  Atlas.IDE.Editor.LinkedEditing.Contract;

type
  TAtlasLinkedEditingComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasLinkedEditingActions; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Editor.LinkedEditing.Hosting.Editor;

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
    procedure(const AView: IInterface)
    var
      mView: IOTAEditView;
    begin
      if Supports(AView, IOTAEditView, mView) then
      begin
        TAtlasIdeLinkedEditing.EditorModified(mView);
      end;
    end;
end;

end.
