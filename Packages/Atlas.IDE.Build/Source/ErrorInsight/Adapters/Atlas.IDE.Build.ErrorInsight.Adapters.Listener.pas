unit Atlas.IDE.Build.ErrorInsight.Adapters.Listener;

// Hörer auf beendete Compilerläufe (#567): erfüllt IAtlasCompileFinishedListener (Atlas.Plugin.Build.Contract) und
// reicht jeden Lauf, auch die Hintergrundprüfung, mit dem Ergebnis des Compilers an den Vergleich mit der Error
// Insight. Die Shell meldet ihn über den Scope des Moduls an und löst ihn wieder (Regel 4).

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.ErrorInsight.Contract;

type
  TAtlasInsightFinishedListener = class(TInterfacedObject, IAtlasCompileFinishedListener)
  private
    FSink: TAtlasInsightFinishedSink;
  public
    constructor Create(const ASink: TAtlasInsightFinishedSink);
    procedure CompileFinished(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean);
  end;

implementation

{ TAtlasInsightFinishedListener }

constructor TAtlasInsightFinishedListener.Create(const ASink: TAtlasInsightFinishedSink);
begin
  inherited Create;
  FSink := ASink;
end;

procedure TAtlasInsightFinishedListener.CompileFinished(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded: Boolean);
begin
  if Assigned(FSink) then
  begin
    FSink(AMessages, AProject, ASucceeded);
  end;
end;

end.
