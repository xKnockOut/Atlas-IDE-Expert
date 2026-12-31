/// <summary>Befehle des Stichproben-Profilers: Start, Status und Stopp.</summary>
/// <remarks>
/// Internals-Rolle Shell: Befehle des Stichproben-Profilers (#2057) atlas.server.profilerStart, …Status und …Stop.
/// Gemessen wird im Server, weil er unter Windows ein 64-Bit-Prozess ist (Prober aus Framework.Server); die Läufe liegen
/// im Cache unter profiles, wo auch get_profile sie liest. Logik in Lsp.Profiler. Den gemessenen Prozess
/// meldet der Teil an die Statusdatei (AtlasMonitor warnt dann vor dem Beenden); StopRun hält den Lauf beim Ende des
/// Servers an.</remarks>
unit Shell.Composition.Profiler;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Lsp.Adapters.Commands,
  Lsp.Profiler,
  Shell.Composition.Refactorings.Services;

type
  TShellProfiler = class(TShellRefactoringPart)
  private
    FProfiler: TLspProfiler;
  public
    /// <summary>Profiler-Befehle mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellRefactoringServices);
    destructor Destroy; override;
    procedure Register(ACommands: TLspCommands); override;
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>; override;
    /// <summary>Laufenden Lauf anhalten und schreiben (Ende des Servers); ein Fehler beim Schreiben landet im Log.
    /// </summary>
    procedure StopRun;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Diagnostics.ServerActivity,
  Atlas.Common.Profiling.Contract,
  Atlas.Text.Profile,
  Shell.Composition.Platform;

{ TShellProfiler }

constructor TShellProfiler.Create(const AServices: TShellRefactoringServices);
begin
  inherited Create(AServices);
  FProfiler := TLspProfiler.Create(
    function: IAtlasProfileSampler
    begin
      Result := TShellPlatformAdapters.ProfileSampler;
    end, TAtlasProfileStore.Folder(TIndexCacheDirectory.DefaultRoot));
  FProfiler.OnProcessChange :=
    procedure(AProcessId: Cardinal)
    begin
      TServerActivity.Shared.SetProfiledProcess(AProcessId);
    end;
end;

destructor TShellProfiler.Destroy;
begin
  FreeAndNil(FProfiler);
  inherited;
end;

procedure TShellProfiler.Register(ACommands: TLspCommands);
begin
  FProfiler.Register(ACommands);
end;

procedure TShellProfiler.StopRun;
begin
  try
    FProfiler.StopRun;
  except
    // Der Prober ist schon angehalten; nur die Datei des Laufs fehlt. Das Ende des Servers geht weiter.
    on E: Exception do
      Log('Profiler: Lauf beim Beenden nicht geschrieben (' + E.ClassName + ')'); // german-ok: Diagnoseprotokoll
  end;
end;

function TShellProfiler.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
begin
  Result := nil;
end;

end.
