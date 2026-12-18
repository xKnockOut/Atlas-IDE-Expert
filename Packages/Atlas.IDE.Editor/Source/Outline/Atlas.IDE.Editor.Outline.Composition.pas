/// <summary>Setzt das Feature Gliederungsfenster zusammen: Befehle des Hostings und Gliederung in der
/// Strukturansicht.</summary>
/// <remarks>
/// Setzt das Feature Gliederungsfenster (#537) zusammen: die Befehle des Hostings als TAtlasOutlineActions und die
/// Gliederung in der Strukturansicht der IDE (#2655) mit den Befunden für ihre Zahlen.</remarks>
unit Atlas.IDE.Editor.Outline.Composition;

interface

uses
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Editor.Outline.Contract;

type
  TAtlasOutlineComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasOutlineActions; static;
    /// <summary>Strukturansicht der IDE bedienen; AProblems (darf nil sein) für die Befundzahlen.</summary>
    class procedure StartStructureView(const AProblems: IAtlasProblemStore); static;
    /// <summary>Kontext der IDE zurückgeben.</summary>
    class procedure StopStructureView; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Outline.Hosting.Service,
  Atlas.IDE.Editor.Outline.Hosting.StructureView;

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

class procedure TAtlasOutlineComposition.StartStructureView(const AProblems: IAtlasProblemStore);
begin
  TAtlasIdeStructureView.Install(AProblems);
end;

class procedure TAtlasOutlineComposition.StopStructureView;
begin
  TAtlasIdeStructureView.Uninstall;
end;

end.
