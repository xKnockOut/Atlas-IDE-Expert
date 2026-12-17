/// <summary>Hörer auf bewertete Builds des Benutzers: reicht die Meldungen jedes Builds an das Fenster „Veraltete
/// Aufrufe“ weiter.</summary>
/// <remarks>
/// Hörer auf bewertete Builds des Benutzers (#568): erfüllt IAtlasBuildVerdictListener (Atlas.Plugin.Build.Contract)
/// und reicht die Meldungen jedes Builds weiter, damit das Fenster „Veraltete Aufrufe“ W1000, W1001 und W1006 des
/// letzten Builds kennt. Die Shell meldet ihn über den Scope des Moduls an und löst ihn wieder (Regel 4).</remarks>
unit Atlas.IDE.Build.DeprecatedUsages.Adapters.Listener;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.DeprecatedUsages.Contract;

type
  TAtlasDeprecatedBuildListener = class(TInterfacedObject, IAtlasBuildVerdictListener)
  private
    FSink: TAtlasDeprecatedRemember;
  public
    /// <summary>Merkt, wohin die Meldungen eines Builds gehen.</summary>
    constructor Create(const ASink: TAtlasDeprecatedRemember);
    /// <inheritdoc/>
    procedure BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict);
  end;

implementation

{ TAtlasDeprecatedBuildListener }

constructor TAtlasDeprecatedBuildListener.Create(const ASink: TAtlasDeprecatedRemember);
begin
  inherited Create;
  FSink := ASink;
end;

procedure TAtlasDeprecatedBuildListener.BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict);
begin
  if Assigned(FSink) then
  begin
    FSink(AMessages, AProject);
  end;
end;

end.
