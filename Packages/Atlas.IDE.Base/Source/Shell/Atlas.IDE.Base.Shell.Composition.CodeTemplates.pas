/// <summary>Teil „CodeTemplates“ der Kompositionswurzel: Skript-Engine „atlas“ der Code-Vorlagen (#2656).</summary>
/// <remarks>
/// Skript-Engine „atlas“ der Code-Vorlagen (#2656) als Teil „CodeTemplates“ der Feature-Tabelle: meldet die Engine
/// einmal bei der IDE an und gibt ihr den Anbieter von IAtlasCodeTemplateScripts aus der Registry (Modul Editor).
/// Abbau: Die Engine vergisst den Anbieter; die IDE behält sie, kennt aber kein Abmelden.</remarks>
unit Atlas.IDE.Base.Shell.Composition.CodeTemplates;

interface

/// <summary>Skript-Engine bei der IDE anmelden; die Skripte kommen aus der Registry.</summary>
procedure StartCodeTemplates;
/// <summary>Anbieter der Skripte vergessen; die Engine bleibt bei der IDE angemeldet.</summary>
procedure StopCodeTemplates;
/// <summary>Ist die Skript-Engine angemeldet?</summary>
function CodeTemplatesStarted: Boolean;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeTemplates,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.CodeTemplates.Hosting.Engine;

/// <summary>Erster laufender Anbieter; nil ohne.</summary>
function ActiveScripts: IAtlasCodeTemplateScripts;
var
  mItem: IInterface;
begin
  Result := nil;
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasCodeTemplateScripts) do
  begin
    if (Result = nil) and Supports(mItem, IAtlasCodeTemplateScripts, Result) then
    begin
      Break;
    end;
  end;
end;

procedure StartCodeTemplates;
begin
  TAtlasIdeCodeTemplateEngine.Start(ActiveScripts);
end;

procedure StopCodeTemplates;
begin
  TAtlasIdeCodeTemplateEngine.Stop;
end;

function CodeTemplatesStarted: Boolean;
begin
  Result := TAtlasIdeCodeTemplateEngine.Started;
end;

end.
