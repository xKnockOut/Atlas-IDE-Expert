/// <summary>Setzt das Feature „Mausrad im Editor“ zusammen und meldet es an und ab.</summary>
/// <remarks>
/// Setzt das Feature „Mausrad im Editor“ (#3412) zusammen: Install meldet das Hosting mit den Rechnungen aus den
/// Providers an, Uninstall meldet es ab. Aufgerufen von der Shell des Moduls.</remarks>
unit Atlas.IDE.Editor.Wheel.Composition;

interface

type
  TAtlasWheelComposition = record
  public
    /// <summary>Mausrad im Editor anmelden.</summary>
    class procedure Install; static;
    /// <summary>Abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Wheel.Providers.Rules,
  Atlas.IDE.Editor.Wheel.Hosting.Editor;

{ TAtlasWheelComposition }

class procedure TAtlasWheelComposition.Install;
begin
  TAtlasIdeWheel.Install(TAtlasWheelRules.New);
end;

class procedure TAtlasWheelComposition.Uninstall;
begin
  TAtlasIdeWheel.Uninstall;
end;

end.
