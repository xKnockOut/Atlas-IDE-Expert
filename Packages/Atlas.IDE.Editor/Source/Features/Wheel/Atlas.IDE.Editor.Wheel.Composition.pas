/// <summary>Setzt das Feature „Mausrad im Editor“ zusammen und meldet es an und ab.</summary>
/// <remarks>
/// Setzt das Feature „Mausrad im Editor“ (#3412) zusammen: Install legt das Hosting mit den Rechnungen aus den
/// Providers an, Uninstall gibt es frei. Aufgerufen von der Shell des Moduls.</remarks>
unit Atlas.IDE.Editor.Wheel.Composition;

interface

uses
  Atlas.IDE.Editor.Wheel.Hosting.Editor;

type
  /// <summary>Zusammensetzung des Features.</summary>
  TAtlasWheelComposition = record
  private class var
    FWheel: TAtlasIdeWheel;
  public
    /// <summary>Mausrad im Editor anmelden.</summary>
    class procedure Install; static;
    /// <summary>Abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Editor.Wheel.Providers.Rules;

{ TAtlasWheelComposition }

class procedure TAtlasWheelComposition.Install;
begin
  if FWheel = nil then
  begin
    FWheel := TAtlasIdeWheel.Create(TAtlasWheelRules.New);
  end;
end;

class procedure TAtlasWheelComposition.Uninstall;
begin
  FreeAndNil(FWheel);
end;

end.
