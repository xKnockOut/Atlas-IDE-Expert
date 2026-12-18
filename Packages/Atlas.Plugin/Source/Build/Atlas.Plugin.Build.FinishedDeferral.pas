/// <summary>Verschiebt die Senke für das Ende eines Compilerlaufs auf die Zeit nach dem Lauf.</summary>
/// <remarks>
/// Verschiebt eine Senke für das Ende eines Compilerlaufs (#566) auf nach dem Lauf: Der Hörer wird noch im Ereignis der
/// IDE gerufen, und ein Dialog oder ein neuer Build mittendrin stört den Compiler (#2959). Wrap gibt eine Senke
/// zurück, die Meldungen, Projekt und Ergebnis kopiert und die eigentliche Senke über TAtlasMainThread einreiht.
/// </remarks>
unit Atlas.Plugin.Build.FinishedDeferral;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Diagnostics.Contract;

type
  TAtlasCompileFinishedDeferral = class
  public
    /// <summary>Senke, die ATarget im Hauptthread nach dem Ereignis ruft; AFeature zählt Ausnahmen.</summary>
    class function Wrap(AFeature: TAtlasFeature; const ATarget: TAtlasCompileFinishedSink): TAtlasCompileFinishedSink;
      static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.MainThread;

{ TAtlasCompileFinishedDeferral }

class function TAtlasCompileFinishedDeferral.Wrap(AFeature: TAtlasFeature;
  const ATarget: TAtlasCompileFinishedSink): TAtlasCompileFinishedSink;
begin
  Result :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean)
    var
      mMessages: TArray<TAtlasCompilerMessage>;
      mProject: TAtlasCompileProject;
      mSucceeded: Boolean;
    begin
      mMessages := AMessages;
      mProject := AProject;
      mSucceeded := ASucceeded;
      TAtlasMainThread.ForceQueue(AFeature,
        procedure
        begin
          ATarget(mMessages, mProject, mSucceeded);
        end);
    end;
end;

end.
