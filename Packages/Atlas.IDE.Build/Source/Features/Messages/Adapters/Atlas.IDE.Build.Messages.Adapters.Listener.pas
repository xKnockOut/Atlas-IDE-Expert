/// <summary>Hörer auf bewertete Builds des Benutzers: reicht jeden Build mit seinen Meldungen an den Verlauf der
/// Compilermeldungen.</summary>
/// <remarks>
/// Hörer auf bewertete Builds des Benutzers (#518): erfüllt IAtlasBuildVerdictListener (Atlas.Plugin.Build.Contract)
/// und reicht jeden Build mit seinen Meldungen an den Verlauf der Compilermeldungen. Die Shell meldet ihn über den
/// Scope des Moduls an und löst ihn wieder, wenn das Fenster nicht mehr gebraucht wird (Regel 4).</remarks>
unit Atlas.IDE.Build.Messages.Adapters.Listener;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Messages.Contract;

type
  TAtlasBuildMessagesListener = class(TInterfacedObject, IAtlasBuildVerdictListener)
  private
    FSink: TAtlasBuildMessagesSink;
  public
    /// <summary>Merkt, wohin die Meldungen eines Builds gehen.</summary>
    constructor Create(const ASink: TAtlasBuildMessagesSink);
    /// <inheritdoc/>
    procedure BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict);
  end;

implementation

{ TAtlasBuildMessagesListener }

constructor TAtlasBuildMessagesListener.Create(const ASink: TAtlasBuildMessagesSink);
begin
  inherited Create;
  FSink := ASink;
end;

procedure TAtlasBuildMessagesListener.BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict);
begin
  if Assigned(FSink) then
  begin
    FSink(AMessages, AProject, AVerdict);
  end;
end;

end.
