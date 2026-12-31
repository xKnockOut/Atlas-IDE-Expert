/// <summary>Adapter für Updates (#1519): baut Packages mit MSBuild der eigenen Delphi-Installation.</summary>
/// <remarks>
/// Framework-Feature "Updates" (#1519), Adapter: Packages mit MSBuild der
/// eigenen Delphi-Installation bauen.
/// - Voraussetzung: rsvars.bat und der Kommandozeilen-Compiler (dcc32.exe für
///   Win32, dcc64.exe für Win64) im bin-Ordner. Die Starter-Edition hat keinen
///   Kommandozeilen-Compiler; dann scheitert CanBuild mit Grund.
/// - Batch und Antwortdatei kommen aus TMsBuild und liegen neben dem Projekt,
///   das der Arbeitsordner des Laufs ist. Die Antwortdatei nennt es nur mit
///   Namen: Der Quelltext liegt unter dem Benutzerprofil, und dessen Pfad darf
///   Umlaute, % und &amp; enthalten, ohne dass cmd oder MSBuild ihn liest (#4371).
/// - Die Ausgabe von MSBuild steht im Protokoll (UTF-8) und geht nach dem Lauf
///   Zeile für Zeile an den Aufrufer.</remarks>
unit Atlas.Windows.Updates.Adapters.Builder;

interface

uses
  System.SysUtils,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Updates.Contract;

type
  TUpdateWindowsBuilder = class(TInterfacedObject, IUpdateBuilder)
  private
    FRegistry: IUpdateRegistry;
    FRunner: ICompilerProcess;
  public
    /// <summary>ARunner startet cmd.exe mit Pipe (TProcessRunner, vom Host erzeugt).</summary>
    constructor Create(const ARegistry: IUpdateRegistry; const ARunner: ICompilerProcess);
    /// <inheritdoc/>
    function CanBuild(const ABdsVersion, APlatform: string; out AReason: string): Boolean;
    /// <inheritdoc/>
    function Build(const ABdsVersion, APlatform, AProject: string; const AOnLine: TUpdateLog): Integer;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Common.Compiler.MsBuild,
  Atlas.Common.Documents.AtomicFile;

function CompilerOf(const APlatform: string): string;
begin
  if SameText(APlatform, 'Win64') then
  begin
    Result := 'dcc64.exe';
  end
  else
  begin
    Result := 'dcc32.exe';
  end;
end;

function LineEvent(const AOnLine: TUpdateLog): TCompilerLineEvent;
begin
  // Eigene Routine: Delphi 12 weist gleich aufgebaute Methodenreferenzen nicht einander zu.
  Result :=
    procedure(const ALine: string)
    begin
      AOnLine(ALine);
    end;
end;

{ TUpdateWindowsBuilder }

constructor TUpdateWindowsBuilder.Create(const ARegistry: IUpdateRegistry; const ARunner: ICompilerProcess);
begin
  inherited Create;
  FRegistry := ARegistry;
  FRunner := ARunner;
end;

function TUpdateWindowsBuilder.CanBuild(const ABdsVersion, APlatform: string; out AReason: string): Boolean;
var
  mBin: string;
begin
  AReason := '';
  mBin := FRegistry.RootDir(ABdsVersion);
  if mBin = '' then
  begin
    AReason := CompilerOf(APlatform);
    Exit(False);
  end;
  mBin := IncludeTrailingPathDelimiter(mBin) + 'bin\';
  if not FileExists(mBin + 'rsvars.bat') or not FileExists(mBin + CompilerOf(APlatform)) then
  begin
    AReason := CompilerOf(APlatform);
    Exit(False);
  end;
  Result := True;
end;

/// <summary>Schreibt Batch und Antwortdatei für AProject nach AFolder und löscht das Protokoll eines früheren Laufs.
/// </summary>
procedure WriteBuildFiles(const AFolder, AProject, APlatform: string);
var
  mCall: TMsBuildCall;
  mLog: string;
begin
  mCall.ProjectFile := ExtractFileName(AProject);
  mCall.Config := 'Release';
  mCall.Platform := APlatform;
  mCall.Rebuild := True;
  TAtomicFile.WriteText(TPath.Combine(AFolder, TMsBuild.cScriptName), TMsBuild.Script, TEncoding.ASCII);
  TAtomicFile.WriteText(TPath.Combine(AFolder, TMsBuild.cResponseName), TMsBuild.ResponseFile(mCall), TEncoding.UTF8);
  mLog := TPath.Combine(AFolder, TMsBuild.cLogName);
  if TFile.Exists(mLog) then
  begin
    TFile.Delete(mLog);
  end;
end;

/// <summary>Gibt die Zeilen des Protokolls in AFolder an AOnLine; ohne Protokoll keine.</summary>
procedure PassLog(const AFolder: string; const AOnLine: TUpdateLog);
var
  mLog, mLine: string;
begin
  mLog := TPath.Combine(AFolder, TMsBuild.cLogName);
  if TFile.Exists(mLog) then
  begin
    for mLine in TFile.ReadAllLines(mLog, TEncoding.UTF8) do
    begin
      AOnLine(mLine);
    end;
  end;
end;

function TUpdateWindowsBuilder.Build(const ABdsVersion, APlatform, AProject: string;
  const AOnLine: TUpdateLog): Integer;
var
  mFolder: string;
begin
  mFolder := ExtractFileDir(AProject);
  WriteBuildFiles(mFolder, AProject, APlatform);
  Result := FRunner.Run(TMsBuild.Request(mFolder, GetEnvironmentVariable('ComSpec'), FRegistry.RootDir(ABdsVersion)),
    LineEvent(AOnLine));
  PassLog(mFolder, AOnLine);
end;

end.
