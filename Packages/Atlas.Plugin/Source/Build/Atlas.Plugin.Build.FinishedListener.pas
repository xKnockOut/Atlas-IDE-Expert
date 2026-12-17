/// <summary>Hörer auf beendete Compilerläufe, der jeden Lauf an eine Senke weiterreicht.</summary>
/// <remarks>
/// Hörer auf beendete Compilerläufe aus einer Senke (#566, vorher je Feature einzeln in #567): erfüllt
/// IAtlasCompileFinishedListener (Atlas.Plugin.Build.Contract) und reicht jeden Lauf, auch die Hintergrundprüfung, mit
/// dem Ergebnis des Compilers an die Senke. Die Shell meldet ihn über den Scope des Moduls an und löst ihn wieder
/// (Regel 4). Ohne VCL und OTA.
/// </remarks>
unit Atlas.Plugin.Build.FinishedListener;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract;

type
  TAtlasCompileFinishedForwarder = class(TInterfacedObject, IAtlasCompileFinishedListener)
  private
    FSink: TAtlasCompileFinishedSink;
  public
    /// <summary>Hörer, der an ASink weiterreicht.</summary>
    constructor Create(const ASink: TAtlasCompileFinishedSink);
    /// <inheritdoc/>
    procedure CompileFinished(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean);
  end;

implementation

{ TAtlasCompileFinishedForwarder }

constructor TAtlasCompileFinishedForwarder.Create(const ASink: TAtlasCompileFinishedSink);
begin
  inherited Create;
  FSink := ASink;
end;

procedure TAtlasCompileFinishedForwarder.CompileFinished(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded: Boolean);
begin
  if Assigned(FSink) then
  begin
    FSink(AMessages, AProject, ASucceeded);
  end;
end;

end.
