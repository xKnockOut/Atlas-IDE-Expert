unit Atlas.IDE.Editor.Outline.Composition;

// Setzt das Feature Gliederungsfenster (#537) zusammen: die Befehle des Hostings als TAtlasOutlineActions.

interface

uses
  Atlas.IDE.Editor.Outline.Contract;

type
  TAtlasOutlineComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasOutlineActions; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Outline.Hosting.Service;

{ TAtlasOutlineComposition }

class function TAtlasOutlineComposition.Actions: TAtlasOutlineActions;
begin
  Result := Default(TAtlasOutlineActions);
  Result.ShowWindow :=
    procedure
    begin
      TAtlasIdeOutline.ShowWindow;
    end;
end;

end.
