/// <summary>Zustand der IDE für KI-Assistenten (MCP-Werkzeug get_ide_context): schreibt bei jedem Wechsel
/// ide-context-&lt;pid&gt;.json.</summary>
/// <remarks>
/// Zustand der IDE für KI-Assistenten (#2050, MCP-Werkzeug get_ide_context): Bei jedem Takt der Shell (cTickMs) liest
/// das Modul über ARead, wo der Entwickler gerade ist (Datei, Cursor, Methode aus dem vorhandenen Gliederungsstand,
/// Auswahl, aktives Projekt, Reiter; liest die Shell aus der IDE), ergänzt den letzten Build und schreibt den Stand
/// nach %LOCALAPPDATA%\Atlas\ide-context-&lt;pid&gt;.json, sobald ein neuer Stand cQuietMs ruht (TAtlasContextPace).
/// Tippen in derselben Methode schreibt nicht. Den letzten Build meldet das Modul über BuildRemembered
/// (IAtlasBuildVerdictListener). Beim Beenden löscht es die Datei; Reste abgestürzter Prozesse räumt Base beim Start
/// weg. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Assistants.Access.Internals.ContextExport;

interface

uses
  System.SysUtils,
  Atlas.Text.IdeContext.Contract,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.Messages,
  Atlas.Plugin.Build.Verdict,
  Atlas.IDE.Assistants.Access.Contract.Parts,
  Atlas.IDE.Assistants.Access.Internals.ContextState;

type
  TAtlasIdeContextExport = class(TInterfacedObject, IAtlasAccessContext)
  public const
    cTickMs = 250;
  private
    FRead: TAtlasIdeContextRead;
    FFileName: string;
    FPace: TAtlasContextPace;
    FBuild: TIdeContextBuild;
    FWritten: Boolean;
    /// <summary>Aktuellen Stand der IDE lesen, mit Prozessnummer und letztem Build ergänzt.</summary>
    function Collect: TIdeContext;
    /// <summary>Stand mit Zeitpunkt atomar in die Datei schreiben; scheitert das, steht der Grund im Protokoll und der
    /// nächste Wechsel versucht es erneut.</summary>
    procedure WriteState(var AContext: TIdeContext);
  public
    /// <summary>ARead liest den Stand der IDE (setzt die Shell).</summary>
    constructor Create(const ARead: TAtlasIdeContextRead);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Tick;
    /// <inheritdoc/>
    function TickMs: Cardinal;
    /// <inheritdoc/>
    procedure BuildRemembered(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict);
  end;

implementation

uses
  Atlas.Text.IdeContext,
  Winapi.Windows,
  System.IOUtils,
  System.DateUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Assistants.Access.Internals.Texts,
  Atlas.Text.AppData;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

{ TAtlasIdeContextExport }

constructor TAtlasIdeContextExport.Create(const ARead: TAtlasIdeContextRead);
begin
  inherited Create;
  FRead := ARead;
  FFileName := TIdeContexts.FileName(TPath.Combine(TAppData.Local, 'Atlas'),
    GetCurrentProcessId);
end;

destructor TAtlasIdeContextExport.Destroy;
begin
  // Nur wenn dieser Lauf geschrieben hat; die Datei eines abgestürzten Vorgängers mit derselben Nummer räumt Base
  // beim Start weg. Liegengeblieben übergeht der Server sie (Prozess beendet).
  if FWritten then
  begin
    TAtlasDataFile.RemoveQuietly(FFileName);
  end;
  inherited Destroy;
end;

procedure TAtlasIdeContextExport.BuildRemembered(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict);
begin
  if not AProject.Background then
  begin
    FBuild := TAtlasAssistantContext.Build(AMessages, AProject, AVerdict, NowUtc);
  end;
end;

function TAtlasIdeContextExport.Collect: TIdeContext;
begin
  Result := FRead();
  Result.Pid := GetCurrentProcessId;
  Result.Build := FBuild;
end;

procedure TAtlasIdeContextExport.WriteState(var AContext: TIdeContext);
begin
  AContext.AtUtc := NowUtc;
  try
    // Atomar: Der Server liest jederzeit und sähe sonst womöglich einen halben Stand.
    TAtlasDataFile.Write(FFileName, TIdeContexts.ToJson(AContext));
    FWritten := True;
  except
    // Beim nächsten Wechsel erneut versuchen; der Grund steht einmal im Protokoll.
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.ContextKind), E);
  end;
end;

procedure TAtlasIdeContextExport.Tick;
var
  mContext: TIdeContext;
begin
  mContext := Collect;
  if FPace.Due(TIdeContexts.ChangeKey(mContext), GetTickCount64) then
  begin
    WriteState(mContext);
  end;
end;

function TAtlasIdeContextExport.TickMs: Cardinal;
begin
  Result := cTickMs;
end;

end.
