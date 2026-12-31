/// <summary>AtlasServer.exe als Kommandozeilenprogramm für die Module.</summary>
/// <remarks>
/// IAtlasServerProgram (Atlas.IDE.Base.Foundation.ServerTools): Pfad und Aufruf kennt das Hosting der Einstellungen
/// (Seite „Atlas.Server“); die Shell reicht sie als TAtlasServerProgramHooks herein. Erzeugt nur die
/// Kompositionswurzel (Atlas.IDE.Base.Shell.Composition.SettingsContracts).</remarks>
unit Atlas.IDE.Base.Adapters.ServerProgram;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.ServerTools;

type
  /// <summary>AArguments ausführen; '' bei Erfolg, sonst die Meldung.</summary>
  TAtlasServerProgramRunFunc = reference to function(const AArguments: string; out AOutput: string): string;

  /// <summary>Pfad und Aufruf des Programms; alle Felder sind gesetzt.</summary>
  TAtlasServerProgramHooks = record
    /// <summary>Pfad nach den Einstellungen; '' vor dem Laden.</summary>
    Path: TFunc<string>;
    Run: TAtlasServerProgramRunFunc;
  end;

  TAtlasIdeServerProgram = class(TInterfacedObject, IAtlasServerProgram)
  private
    FHooks: TAtlasServerProgramHooks;
  public
    /// <summary>Umsetzung über die Aufrufe AHooks.</summary>
    constructor Create(const AHooks: TAtlasServerProgramHooks);
    /// <inheritdoc/>
    function Path: string;
    /// <inheritdoc/>
    function Run(const AArguments: string; out AOutput: string): string;
  end;

implementation

{ TAtlasIdeServerProgram }

constructor TAtlasIdeServerProgram.Create(const AHooks: TAtlasServerProgramHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

function TAtlasIdeServerProgram.Path: string;
begin
  Result := FHooks.Path();
end;

function TAtlasIdeServerProgram.Run(const AArguments: string; out AOutput: string): string;
begin
  Result := FHooks.Run(AArguments, AOutput);
end;

end.
