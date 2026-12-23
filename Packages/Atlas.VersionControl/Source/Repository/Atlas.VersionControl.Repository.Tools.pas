/// <summary>Findet git und svn auf dem Rechner und startet sie über IAtlasVcsRunner mit Arbeitsverzeichnis und
/// Zeitlimit.</summary>
/// <remarks>
/// Findet git und svn auf dem Rechner (#571) und startet sie über
/// IAtlasVcsRunner. Gesucht wird in PATH und in den üblichen
/// Installationsordnern (Git für Windows, TortoiseSVN mit
/// Kommandozeilenwerkzeugen, SlikSVN, CollabNet, VisualSVN); das Ergebnis
/// merkt sich Find für die Sitzung. Fehlt das Programm, liefert jeder Aufruf
/// Outcome ToolMissing.
/// Ein eigener Pfad aus vcs.git.path bzw. vcs.svn.path (#1285, Configure) gilt
/// vor PATH und den bekannten Ordnern; fehlt die Datei dort, gilt das Programm
/// als fehlend, ohne ersatzweise woanders zu suchen (Source ConfiguredMissing).
/// Where nennt außer dem Pfad auch den Fundort für die Optionsseite.
/// TAtlasVcsCommand bündelt Programm, Arbeitsverzeichnis und Zeitlimit einer
/// Umsetzung; die Ausgabe des Programms geht nie ins Protokoll (Pfade).
/// TAtlasVcsCancellation sagt den Prozessläufern beider Systeme, ob ein Aufruf
/// abzubrechen ist.</remarks>
unit Atlas.VersionControl.Repository.Tools;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.VersionControl.Repository.Contract;

type
  TAtlasVcsPathExists = reference to function(const APath: string): Boolean;

  TAtlasVcsTools = class
  private class var
    FLock: TCriticalSection;
    FFound: array[TAtlasVcsKind] of TAtlasVcsToolLocation;
    FSearched: array[TAtlasVcsKind] of Boolean;
    FConfigured: array[TAtlasVcsKind] of string;
  public
    /// <summary>Legt die Sperre für die gemerkten Fundorte an.</summary>
    class constructor Create;
    /// <summary>Gibt die Sperre frei.</summary>
    class destructor Destroy;
    /// <summary>Programmname ohne Endung: "git" bzw. "svn"; '' für None.</summary>
    class function ProgramName(AKind: TAtlasVcsKind): string; static;
    /// <summary>Ordner, in denen das Programm außerhalb von PATH üblicherweise liegt, unter AProgramDirs
    /// (z. B. %ProgramFiles%).</summary>
    class function KnownDirs(AKind: TAtlasVcsKind; const AProgramDirs: TArray<string>): TArray<string>; static;
    /// <summary>Erster Treffer für AName (mit .exe unter Windows) in APath (durch ";" bzw. ":" getrennt), dann
    /// in AExtraDirs; '' ohne Treffer.</summary>
    class function Locate(const AName, APath: string; const AExtraDirs: TArray<string>;
      const AExists: TAtlasVcsPathExists): string; static;
    /// <summary>Fundort für AName (#1285): ein gesetzter eigener Pfad AConfigured gilt allein (fehlt die Datei,
    /// Source ConfiguredMissing ohne Suche anderswo); sonst erster Treffer in APath, dann in AExtraDirs.</summary>
    class function Resolve(const AName, AConfigured, APath: string; const AExtraDirs: TArray<string>;
      const AExists: TAtlasVcsPathExists): TAtlasVcsToolLocation; static;
    /// <summary>Eigener Pfad aus vcs.git.path bzw. vcs.svn.path ('' = automatisch suchen). Ändert er sich, vergisst
    /// Find das gemerkte Ergebnis dieser Art; so gilt ein neuer Pfad ohne Neustart.</summary>
    class procedure Configure(AKind: TAtlasVcsKind; const APath: string); static;
    /// <summary>Gesetzter eigener Pfad; '' ohne.</summary>
    class function Configured(AKind: TAtlasVcsKind): string; static;
    /// <summary>Fundort für den eigenen Pfad AConfigured ('' = automatisch suchen) auf diesem Rechner, ohne sich
    /// etwas zu merken (Optionsseite, noch nicht gespeicherter Pfad).</summary>
    class function Probe(AKind: TAtlasVcsKind; const AConfigured: string): TAtlasVcsToolLocation; static;
    /// <summary>git bzw. svn auf diesem Rechner mit Fundort. Merkt sich das Ergebnis.</summary>
    class function Where(AKind: TAtlasVcsKind): TAtlasVcsToolLocation; static;
    /// <summary>git bzw. svn auf diesem Rechner; '' wenn nicht installiert. Merkt sich das Ergebnis.</summary>
    class function Find(AKind: TAtlasVcsKind): string; static;
    /// <summary>Vergessen, was Find gefunden hat (Tests, nach Installation); eigene Pfade bleiben.</summary>
    class procedure Forget; static;
    /// <summary>Für Tests: Ergebnis von Find vorgeben ('' = nicht installiert).</summary>
    class procedure Preset(AKind: TAtlasVcsKind; const AExecutable: string); static;
    /// <summary>Für Tests: gemerkten Fundort setzen, etwa den vorher mit Where geholten nach Preset oder Configure
    /// wiederherstellen. Anders als Forget legt der nächste Aufruf von Find dann nichts neu an.</summary>
    class procedure Remember(AKind: TAtlasVcsKind; const ALocation: TAtlasVcsToolLocation); static;
  end;

  /// <summary>Ein Programm (git oder svn) mit Arbeitsverzeichnis und Zeitlimit.</summary>
  TAtlasVcsCommand = class
  private
    FRunner: IAtlasVcsRunner;
    FExecutable: string;
    FWorkingDir: string;
    FTimeoutMs: Cardinal;
    /// <summary>Startet das Programm mit AArguments; False ohne Programm.</summary>
    function Start(const AArguments: TArray<string>; out AAnswer: TAtlasVcsRunResult): Boolean;
  public
    /// <summary>Vorgabe für das Zeitlimit eines Aufrufs.</summary>
    const cDefaultTimeoutMs = 15000;
    /// <summary>Programm AExecutable ('' = nicht installiert) mit Arbeitsverzeichnis AWorkingDir und Zeitlimit
    /// ATimeoutMs, gestartet über ARunner.</summary>
    constructor Create(const ARunner: IAtlasVcsRunner; const AExecutable, AWorkingDir: string;
      ATimeoutMs: Cardinal);
    /// <summary>Startet das Programm und liefert die ganze Antwort samt Exit-Code und stderr; ToolMissing ohne
    /// Programm.</summary>
    function Answer(const AArguments: TArray<string>): TAtlasVcsRunResult;
    /// <summary>Startet das Programm; Outcome Failed bei Exit-Code ungleich 0, ToolMissing ohne Programm.</summary>
    function Run(const AArguments: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
    /// <summary>Kann der Prozessläufer dem Programm eine Eingabe mitgeben (IAtlasVcsInputRunner)?</summary>
    function TakesInput: Boolean;
    /// <summary>Wie Run; das Programm liest AInput von stdin. Failed ohne TakesInput.</summary>
    function RunWithInput(const AArguments: TArray<string>; const AInput: TBytes;
      out AOutput: TBytes): TAtlasVcsOutcome;
    /// <summary>Wie Run für einen Aufruf, der mit dem Server spricht (fetch, pull, push, svn update): LoginNeeded,
    /// wenn die Anmeldung fehlt (#1287; AKind wählt die Fehlerkennungen von git bzw. svn).</summary>
    function RunRemote(AKind: TAtlasVcsKind; const AArguments: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
    /// <summary>Wie RunRemote für "svn cat": Ok mit AFound False, wenn es die Datei in dieser Revision nicht
    /// gibt.</summary>
    function RunSvnCat(const AArguments: TArray<string>; out AOutput: TBytes; out AFound: Boolean): TAtlasVcsOutcome;
    /// <summary>Vollständiger Pfad des Programms; '' = nicht installiert.</summary>
    property Executable: string read FExecutable;
    /// <summary>Arbeitsverzeichnis jedes Aufrufs.</summary>
    property WorkingDir: string read FWorkingDir;
    /// <summary>Zeitlimit eines Aufrufs in Millisekunden.</summary>
    property TimeoutMs: Cardinal read FTimeoutMs write FTimeoutMs;
  end;

  /// <summary>Abbruch eines Aufrufs von git bzw. svn, gleich für die Prozessläufer unter Windows und Linux.</summary>
  TAtlasVcsCancellation = class
  public
    /// <summary>Wurde der eigene Thread beendet (TThread.Terminate), oder meldet ACancelled einen Abbruch?
    /// ACancelled = nil: kein zusätzlicher Abbruch. Zwischen Block und Unblock immer False.</summary>
    class function Requested(const ACancelled: TFunc<Boolean>): Boolean; static;
    /// <summary>Ab hier bricht im eigenen Thread nichts mehr ab, bis Unblock; für kurze Folgen, die eine halb fertige
    /// Arbeitskopie zurücksetzen. Zeitlimits gelten weiter. Schachtelbar.</summary>
    class procedure Block; static;
    /// <summary>Hebt ein Block auf.</summary>
    class procedure Unblock; static;
  end;

implementation

uses
  System.Classes,
  Atlas.VersionControl.Repository.ServerAccess,
  Atlas.Text.AppData;

const
  // Ordner unter den Programmordnern, in denen Git und die üblichen SVN-Clients ihre Programme ablegen.
  cGitDirs: array[0..1] of string = ('Git\cmd', 'Git\bin');
  cSvnDirs: array[0..3] of string = ('TortoiseSVN\bin', 'SlikSvn\bin', 'CollabNet\Subversion Client',
    'VisualSVN Server\bin');

/// <summary>AParts unter ADir, Trenner wie das System.</summary>
function DirsUnder(const ADir: string; const AParts: array of string): TArray<string>;
var
  mPart: string;
begin
  Result := nil;
  for mPart in AParts do
  begin
    Result := Result + [IncludeTrailingPathDelimiter(ADir) + StringReplace(mPart, '\', PathDelim, [rfReplaceAll])];
  end;
end;

threadvar
  /// <summary>So viele Block des Threads sind offen.</summary>
  GBlocked: Integer;

{ TAtlasVcsCancellation }

class procedure TAtlasVcsCancellation.Block;
begin
  Inc(GBlocked);
end;

class procedure TAtlasVcsCancellation.Unblock;
begin
  Dec(GBlocked);
end;

class function TAtlasVcsCancellation.Requested(const ACancelled: TFunc<Boolean>): Boolean;
begin
  if GBlocked > 0 then
  begin
    Exit(False);
  end;
  // CheckTerminated wirft im Hauptthread und in fremden Threads; dort gibt es nichts abzubrechen.
  Result := not TThread.CurrentThread.ExternalThread and TThread.CheckTerminated;
  if not Result and Assigned(ACancelled) then
  begin
    Result := ACancelled();
  end;
end;

{ TAtlasVcsTools }

class constructor TAtlasVcsTools.Create;
begin
  FLock := TCriticalSection.Create;
end;

class destructor TAtlasVcsTools.Destroy;
begin
  FreeAndNil(FLock);
end;

class function TAtlasVcsTools.ProgramName(AKind: TAtlasVcsKind): string;
begin
  case AKind of
    TAtlasVcsKind.Git:
      Result := 'git';
    TAtlasVcsKind.Svn:
      Result := 'svn';
  else
    Result := '';
  end;
end;

class function TAtlasVcsTools.KnownDirs(AKind: TAtlasVcsKind; const AProgramDirs: TArray<string>): TArray<string>;
var
  mDir: string;
begin
  Result := nil;
  for mDir in AProgramDirs do
  begin
    if Trim(mDir) = '' then
    begin
      Continue;
    end;
    case AKind of
      TAtlasVcsKind.Git:
        Result := Result + DirsUnder(mDir, cGitDirs);
      TAtlasVcsKind.Svn:
        Result := Result + DirsUnder(mDir, cSvnDirs);
    else
      // Übrige Werte bewusst ohne Wirkung.
    end;
  end;
end;

class function TAtlasVcsTools.Locate(const AName, APath: string; const AExtraDirs: TArray<string>;
  const AExists: TAtlasVcsPathExists): string;
var
  mFileName, mDir, mCandidate: string;
begin
  mFileName := AName;
  if PathDelim = '\' then
  begin
    mFileName := mFileName + '.exe';
  end;
  for mDir in APath.Split([PathSep]) + AExtraDirs do
  begin
    mCandidate := Trim(mDir).Trim(['"']);
    if mCandidate = '' then
    begin
      Continue;
    end;
    mCandidate := IncludeTrailingPathDelimiter(mCandidate) + mFileName;
    if AExists(mCandidate) then
    begin
      Exit(mCandidate);
    end;
  end;
  Result := '';
end;

class function TAtlasVcsTools.Resolve(const AName, AConfigured, APath: string; const AExtraDirs: TArray<string>;
  const AExists: TAtlasVcsPathExists): TAtlasVcsToolLocation;
var
  mConfigured: string;
begin
  Result := TAtlasVcsToolLocation.Empty;
  mConfigured := Trim(AConfigured).Trim(['"']);
  Result.Configured := mConfigured;
  if mConfigured <> '' then
  begin
    // Ein eigener Pfad gilt allein: Wer ihn setzt, will genau dieses Programm (Ursache sichtbar, kein Ersatz).
    if AExists(mConfigured) then
    begin
      Result.Executable := mConfigured;
      Result.Source := TAtlasVcsToolSource.Configured;
    end
    else
    begin
      Result.Source := TAtlasVcsToolSource.ConfiguredMissing;
    end;
    Exit;
  end;
  Result.Executable := Locate(AName, APath, nil, AExists);
  if Result.Executable <> '' then
  begin
    Result.Source := TAtlasVcsToolSource.Path;
    Exit;
  end;
  Result.Executable := Locate(AName, '', AExtraDirs, AExists);
  if Result.Executable <> '' then
  begin
    Result.Source := TAtlasVcsToolSource.KnownDir;
  end;
end;

class procedure TAtlasVcsTools.Configure(AKind: TAtlasVcsKind; const APath: string);
var
  mPath: string;
begin
  if AKind = TAtlasVcsKind.None then
  begin
    Exit;
  end;
  mPath := Trim(APath);
  FLock.Enter;
  try
    if FConfigured[AKind] = mPath then
    begin
      Exit;
    end;
    FConfigured[AKind] := mPath;
    FFound[AKind] := TAtlasVcsToolLocation.Empty;
    FSearched[AKind] := False;
  finally
    FLock.Leave;
  end;
end;

class function TAtlasVcsTools.Configured(AKind: TAtlasVcsKind): string;
begin
  FLock.Enter;
  try
    Result := FConfigured[AKind];
  finally
    FLock.Leave;
  end;
end;

class function TAtlasVcsTools.Probe(AKind: TAtlasVcsKind; const AConfigured: string): TAtlasVcsToolLocation;
var
  mProgramDirs: TArray<string>;
begin
  if AKind = TAtlasVcsKind.None then
  begin
    Exit(TAtlasVcsToolLocation.Empty);
  end;
  mProgramDirs := [GetEnvironmentVariable('ProgramW6432'), GetEnvironmentVariable('ProgramFiles'),
    GetEnvironmentVariable('ProgramFiles(x86)'), TAppData.Local + PathDelim + 'Programs'];
  Result := Resolve(ProgramName(AKind), AConfigured, GetEnvironmentVariable('PATH'), KnownDirs(AKind, mProgramDirs),
    function(const APath: string): Boolean
    begin
      Result := FileExists(APath);
    end);
end;

class function TAtlasVcsTools.Where(AKind: TAtlasVcsKind): TAtlasVcsToolLocation;
var
  mConfigured: string;
begin
  if AKind = TAtlasVcsKind.None then
  begin
    Exit(TAtlasVcsToolLocation.Empty);
  end;
  FLock.Enter;
  try
    if FSearched[AKind] then
    begin
      Exit(FFound[AKind]);
    end;
    mConfigured := FConfigured[AKind];
  finally
    FLock.Leave;
  end;
  Result := Probe(AKind, mConfigured);
  FLock.Enter;
  try
    // Wurde der Pfad inzwischen geändert, gilt das Ergebnis nicht mehr als gemerkt.
    if FConfigured[AKind] = mConfigured then
    begin
      FFound[AKind] := Result;
      FSearched[AKind] := True;
    end;
  finally
    FLock.Leave;
  end;
end;

class function TAtlasVcsTools.Find(AKind: TAtlasVcsKind): string;
begin
  Result := Where(AKind).Executable;
end;

class procedure TAtlasVcsTools.Forget;
var
  mKind: TAtlasVcsKind;
begin
  FLock.Enter;
  try
    for mKind := Low(TAtlasVcsKind) to High(TAtlasVcsKind) do
    begin
      FFound[mKind] := TAtlasVcsToolLocation.Empty;
      FSearched[mKind] := False;
    end;
  finally
    FLock.Leave;
  end;
end;

class procedure TAtlasVcsTools.Preset(AKind: TAtlasVcsKind; const AExecutable: string);
begin
  FLock.Enter;
  try
    FFound[AKind] := TAtlasVcsToolLocation.Empty;
    FFound[AKind].Executable := AExecutable;
    if AExecutable <> '' then
    begin
      FFound[AKind].Source := TAtlasVcsToolSource.Path;
    end;
    FSearched[AKind] := True;
  finally
    FLock.Leave;
  end;
end;

class procedure TAtlasVcsTools.Remember(AKind: TAtlasVcsKind; const ALocation: TAtlasVcsToolLocation);
begin
  FLock.Enter;
  try
    FFound[AKind] := ALocation;
    FSearched[AKind] := True;
  finally
    FLock.Leave;
  end;
end;

{ TAtlasVcsCommand }

constructor TAtlasVcsCommand.Create(const ARunner: IAtlasVcsRunner; const AExecutable, AWorkingDir: string;
  ATimeoutMs: Cardinal);
begin
  inherited Create;
  FRunner := ARunner;
  FExecutable := AExecutable;
  FWorkingDir := AWorkingDir;
  FTimeoutMs := ATimeoutMs;
end;

function TAtlasVcsCommand.Start(const AArguments: TArray<string>; out AAnswer: TAtlasVcsRunResult): Boolean;
begin
  AAnswer := Default(TAtlasVcsRunResult);
  Result := (FExecutable <> '') and (FRunner <> nil);
  if Result then
  begin
    AAnswer := FRunner.Run(FExecutable, AArguments, FWorkingDir, FTimeoutMs);
  end;
end;

function TAtlasVcsCommand.Answer(const AArguments: TArray<string>): TAtlasVcsRunResult;
begin
  if not Start(AArguments, Result) then
  begin
    Result.Outcome := TAtlasVcsOutcome.ToolMissing;
  end;
end;

/// <summary>Ergebnis zur Antwort AAnswer: Failed bei Exit-Code ungleich 0; mit Ok steht die Ausgabe in AOutput.
/// </summary>
function OutcomeOf(const AAnswer: TAtlasVcsRunResult; out AOutput: TBytes): TAtlasVcsOutcome;
begin
  AOutput := nil;
  Result := AAnswer.Outcome;
  if (Result = TAtlasVcsOutcome.Ok) and (AAnswer.ExitCode <> 0) then
  begin
    Result := TAtlasVcsOutcome.Failed;
  end;
  if Result = TAtlasVcsOutcome.Ok then
  begin
    AOutput := AAnswer.Output;
  end;
end;

function TAtlasVcsCommand.Run(const AArguments: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
var
  mAnswer: TAtlasVcsRunResult;
begin
  AOutput := nil;
  if not Start(AArguments, mAnswer) then
  begin
    Exit(TAtlasVcsOutcome.ToolMissing);
  end;
  Result := OutcomeOf(mAnswer, AOutput);
end;

function TAtlasVcsCommand.TakesInput: Boolean;
begin
  Result := Supports(FRunner, IAtlasVcsInputRunner);
end;

function TAtlasVcsCommand.RunWithInput(const AArguments: TArray<string>; const AInput: TBytes;
  out AOutput: TBytes): TAtlasVcsOutcome;
var
  mRunner: IAtlasVcsInputRunner;
begin
  AOutput := nil;
  if FExecutable = '' then
  begin
    Exit(TAtlasVcsOutcome.ToolMissing);
  end;
  Result := TAtlasVcsOutcome.Failed;
  if Supports(FRunner, IAtlasVcsInputRunner, mRunner) then
  begin
    Result := OutcomeOf(mRunner.RunWithInput(FExecutable, AArguments, AInput, FWorkingDir, FTimeoutMs), AOutput);
  end;
end;

function TAtlasVcsCommand.RunRemote(AKind: TAtlasVcsKind; const AArguments: TArray<string>;
  out AOutput: TBytes): TAtlasVcsOutcome;
var
  mAnswer: TAtlasVcsRunResult;
begin
  AOutput := nil;
  if not Start(AArguments, mAnswer) then
  begin
    Exit(TAtlasVcsOutcome.ToolMissing);
  end;
  Result := TAtlasVcsServerAccess.OutcomeOf(AKind, mAnswer);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    AOutput := mAnswer.Output;
  end;
end;

function TAtlasVcsCommand.RunSvnCat(const AArguments: TArray<string>; out AOutput: TBytes;
  out AFound: Boolean): TAtlasVcsOutcome;
var
  mAnswer: TAtlasVcsRunResult;
begin
  AOutput := nil;
  AFound := False;
  if not Start(AArguments, mAnswer) then
  begin
    Exit(TAtlasVcsOutcome.ToolMissing);
  end;
  Result := TAtlasVcsServerAccess.OutcomeOf(TAtlasVcsKind.Svn, mAnswer);
  AFound := Result = TAtlasVcsOutcome.Ok;
  if AFound then
  begin
    AOutput := mAnswer.Output;
  end
  else if (Result = TAtlasVcsOutcome.Failed) and TAtlasVcsServerAccess.SvnPathMissing(mAnswer) then
  begin
    Result := TAtlasVcsOutcome.Ok;
  end;
end;

end.
