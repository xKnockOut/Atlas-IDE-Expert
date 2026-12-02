unit Atlas.IDE.Editor.Unwrap.Composition;

// Setzt die Befehle des Features „Umschließung entfernen“ (#657) aus dem Hosting zusammen (TAtlasUnwrapActions); die
// Composition des Moduls reicht sie beim Start an TAtlasEditorFeatureActions und leert sie beim Stop.

interface

uses
  Atlas.IDE.Editor.Unwrap.Contract;

type
  TAtlasUnwrapComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasUnwrapActions; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Unwrap.Hosting.Command;

{ TAtlasUnwrapComposition }

class function TAtlasUnwrapComposition.Actions: TAtlasUnwrapActions;
begin
  Result := Default(TAtlasUnwrapActions);
  Result.Command :=
    procedure
    begin
      TAtlasIdeUnwrap.Run;
    end;
  Result.Dismiss :=
    procedure
    begin
      TAtlasIdeUnwrap.Dismiss;
    end;
  Result.Modified :=
    procedure
    begin
      TAtlasIdeUnwrap.EditorModified;
    end;
end;

end.
