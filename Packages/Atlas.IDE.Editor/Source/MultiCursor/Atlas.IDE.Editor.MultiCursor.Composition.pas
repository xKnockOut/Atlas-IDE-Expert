unit Atlas.IDE.Editor.MultiCursor.Composition;

// Setzt die Befehle des Features „Mehrere Einfügemarken“ (#589) aus dem Hosting zusammen (TAtlasMultiCursorActions);
// die Composition des Moduls reicht sie beim Start an TAtlasEditorFeatureActions und leert sie beim Stop.

interface

uses
  Atlas.IDE.Editor.MultiCursor.Contract;

type
  TAtlasMultiCursorComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasMultiCursorActions; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Editor.MultiCursor.Hosting.Editor;

{ TAtlasMultiCursorComposition }

class function TAtlasMultiCursorComposition.Actions: TAtlasMultiCursorActions;
begin
  Result := Default(TAtlasMultiCursorActions);
  Result.Dismiss :=
    procedure
    begin
      TAtlasIdeMultiCursor.Dismiss;
    end;
  Result.Modified :=
    procedure(const AView: IInterface)
    var
      mView: IOTAEditView;
    begin
      if Supports(AView, IOTAEditView, mView) then
      begin
        TAtlasIdeMultiCursor.EditorModified(mView);
      end;
    end;
  Result.TryNext :=
    function: Boolean
    begin
      Result := TAtlasIdeMultiCursor.TryNext;
    end;
  Result.TryLineEnds :=
    function: Boolean
    begin
      Result := TAtlasIdeMultiCursor.TryLineEnds;
    end;
  Result.TryVertical :=
    function(AUp: Boolean): Boolean
    begin
      Result := TAtlasIdeMultiCursor.TryVertical(AUp);
    end;
end;

end.
