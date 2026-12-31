/// <summary>Zum Test im Editor springen: Datei und Zeile über den Namen suchen und dorthin gehen.</summary>
/// <remarks>
/// Zum Test im Editor springen (Fenster „Langsamste Tests“, „Vergleichen“, Suche nach dem Verursacher): Datei und Zeile
/// des Tests über den Namen suchen (Atlas.IDE.Tests.Testing.Internals.Debugger, LocateByName) und dorthin gehen. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.TestNavigation;

interface

uses
  Atlas.IDE.Tests.Testing.Internals.Runner;

type
  TAtlasIdeTestNavigation = class
  public
    /// <summary>Springt zum Test AFullName (Unit.Fixture.Methode[.Fall]) im Testprojekt AProject. False ohne
    /// Fundstelle.</summary>
    class function GoToTest(const AProject, AFullName: string): Boolean; static;
    /// <summary>Wie GoToTest; ohne Fundstelle meldet ATests, dass der Test nicht gefunden wurde.</summary>
    class procedure Open(ATests: TAtlasIdeTests; const AProject, AFullName: string); static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Plugin.Localization.Strings,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Tests.Testing.Internals.Debugger,
  Atlas.IDE.Tests.Testing.Internals.Texts;

{ TAtlasIdeTestNavigation }

class function TAtlasIdeTestNavigation.GoToTest(const AProject, AFullName: string): Boolean;
var
  mFileName: string;
  mLine: Integer;
begin
  Result := TAtlasIdeTestDebugger.LocateByName(AProject, AFullName, mFileName, mLine);
  if Result then
  begin
    // LocateByName zählt ab 1, der Editor ab 0.
    TAtlasIdeNavigation.GoToLocation(mFileName, Max(mLine - 1, 0), 0);
  end;
end;

class procedure TAtlasIdeTestNavigation.Open(ATests: TAtlasIdeTests; const AProject, AFullName: string);
begin
  if not GoToTest(AProject, AFullName) then
  begin
    ATests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsSlowestNotFound, [AFullName]));
  end;
end;

end.
