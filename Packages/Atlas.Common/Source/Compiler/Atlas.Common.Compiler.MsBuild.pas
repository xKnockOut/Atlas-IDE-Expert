/// <summary>Bau eines Projekts mit MSBuild und dem Kommandozeilen-Compiler (#2303): Dateien des Aufrufs und Meldungen
/// aus dem Protokoll.</summary>
/// <remarks>
/// - Aufruf: build.cmd lädt die Umgebung der Installation (rsvars.bat) und ruft MSBuild mit der Antwortdatei
///   build.rsp. Beide liegen in einem eigenen Ordner, und cmd bekommt nur ihren festen Namen: So muss kein Pfad durch
///   die Anführungszeichen-Regeln von cmd.
/// - Protokoll: MSBuild schreibt es selbst in UTF-8 (build.log), denn seine Konsolenausgabe ersetzt Zeichen, die der
///   Codepage der Konsole fehlen. chcp ist kein Ausweg: MSBuild liest damit auch die Ausgabe von dcc.
/// - Neuere Delphi-Versionen nennen die Meldungsnummer doppelt ("error E2003: E2003 …"), ältere setzen den
///   Schweregrad ohne Doppelpunkt vor die Nummer ("hint: H2164 …"); beides ergibt dieselbe Meldung.
/// - Eine Meldung an einer .targets-Datei gehört zum Projekt: Dort steht nur, welche Aufgabe den Compiler rief.
/// - Rein, ohne Dateizugriff: Der Ablauf (Core.BackgroundBuild, im Updater Atlas.Windows.Updates.Adapters.Builder)
///   legt die Dateien an und liest das Protokoll.
/// </remarks>
unit Atlas.Common.Compiler.MsBuild;

interface

uses
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Process.Contract;

type
  /// <summary>Ein Projekt, das MSBuild bauen soll.</summary>
  TMsBuildCall = record
    /// <summary>Voller Pfad der .dproj; der Name genügt, wenn der Lauf in ihrem Ordner stattfindet.</summary>
    ProjectFile: string;
    /// <summary>Konfiguration; leer: die eingestellte des Projekts.</summary>
    Config: string;
    /// <summary>Plattform; leer: die eingestellte des Projekts.</summary>
    Platform: string;
    /// <summary>Alles neu übersetzen (Ziel Build) statt nur Geändertes (Make).</summary>
    Rebuild: Boolean;
  end;

  /// <summary>Dateien, Aufruf und Auswertung eines Laufs von MSBuild.</summary>
  TMsBuild = class
  public const
    /// <summary>Batch, die der Aufruf startet.</summary>
    cScriptName = 'build.cmd';
    /// <summary>Antwortdatei mit den Schaltern von MSBuild; in UTF-8 mit BOM zu speichern.</summary>
    cResponseName = 'build.rsp';
    /// <summary>Protokoll des Laufs, UTF-8.</summary>
    cLogName = 'build.log';
  public
    /// <summary>Text von cScriptName, nur ASCII: cmd liest eine Batch in der Codepage der Konsole.</summary>
    class function Script: string; static;
    /// <summary>Text von cResponseName.</summary>
    class function ResponseFile(const ACall: TMsBuildCall): string; static;
    /// <summary>Aufruf der Batch in AFolder mit dem Kommandoprozessor AShell (cmd.exe) für die Delphi-Installation
    /// unter ABdsRoot.</summary>
    class function Request(const AFolder, AShell, ABdsRoot: string): TProcessRequest; static;
    /// <summary>Meldungen des Protokolls ALog; Dateien relativ zum Projekt AProjectFile, jede Meldung einmal.
    /// Meldungen von MSBuild selbst (MSBnnnn, ohne Nummer) nur, soweit kein Fehler eines Werkzeugs sie erklärt.
    /// </summary>
    class function Messages(const ALog: TArray<string>; const AProjectFile: string): TArray<TCompilerMessage>;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  Atlas.Common.Compiler.OutputParser,
  Atlas.Common.Projects.Paths;

const
  /// <summary>Zeilenende der Dateien für cmd und MSBuild.</summary>
  cBreak = #13#10;
  /// <summary>Projekt, das MSBuild an jede Meldung hängt: " [C:\P\App.dproj]".</summary>
  cProjectSuffix = '\s*\[[^\[\]]*\.(\w*proj|targets)\]$';
  /// <summary>Meldung von MSBuild selbst oder eines anderen Werkzeugs (rc.exe): Herkunft mit oder ohne Fundstelle,
  /// Schweregrad, Nummer (MSBnnnn, RCnnnn) oder keine (C++), Text.</summary>
  cToolMessage = '^(\S.*?)(\((\d+)[\d,]*\))?\s*:\s*(?:fatal\s+)?(error|warning)\s*([A-Z]{2,}\d+)?\s*:\s*(.+)$';
  /// <summary>Anfang der Nummern von MSBuild.</summary>
  cToolCode = 'MSB';
  /// <summary>Datei mit den Aufgaben von MSBuild, keine Quelle des Projekts.</summary>
  cTargetsFile = '\.(targets|props)$';

type
  /// <summary>Eine gelesene Zeile des Protokolls.</summary>
  TMsBuildLine = record
    /// <summary>Meldung der Zeile.</summary>
    Item: TCompilerMessage;
    /// <summary>Sie kommt von MSBuild, nicht vom Compiler.</summary>
    FromTool: Boolean;
  end;

  /// <summary>Liest die Zeilen eines Protokolls; die Muster gelten für alle.</summary>
  TMsBuildLogReader = record
  private
    /// <summary>Projektdatei des Laufs.</summary>
    FProject: string;
    /// <summary>Ihr Ordner; relative Dateinamen gelten von dort.</summary>
    FFolder: string;
    /// <summary>„[Projekt]“ am Ende einer Meldung, wenn sie ein anderes Projekt nennt.</summary>
    FSuffix: TRegEx;
    /// <summary>Meldung von MSBuild oder einem anderen Werkzeug.</summary>
    FTool: TRegEx;
    /// <summary>Meldung aus einer .targets-Datei.</summary>
    FTargets: TRegEx;
    /// <summary>ALine ohne das Projekt am Ende.</summary>
    function WithoutProject(const ALine: string): string;
    /// <summary>Meldung von MSBuild oder einem anderen Werkzeug als dem Compiler.</summary>
    function ReadTool(const AText: string; out ALineRead: TMsBuildLine): Boolean;
    /// <summary>Meldung des Compilers.</summary>
    function ReadCompiler(const AText: string; out AItem: TCompilerMessage): Boolean;
  public
    /// <summary>Leser für das Protokoll des Projekts AProject.</summary>
    class function Create(const AProject: string): TMsBuildLogReader; static;
    /// <summary>Eine Zeile; False ohne Meldung.</summary>
    function Read(const ALine: string; out ALineRead: TMsBuildLine): Boolean;
  end;

/// <summary>AText in Anführungszeichen, wie MSBuild sie in einer Antwortdatei liest.</summary>
function Quoted(const AText: string): string;
begin
  Result := '"' + AText + '"';
end;

/// <summary>Schalter "/p:AName=AValue" als Zeile; leer ohne Wert.</summary>
function PropertyLine(const AName, AValue: string): string;
begin
  Result := '';
  if AValue <> '' then
  begin
    Result := Quoted('/p:' + AName + '=' + AValue) + cBreak;
  end;
end;

/// <summary>AText ohne die Nummer ACode am Anfang, die neuere Versionen wiederholen.</summary>
function WithoutCode(const AText, ACode: string): string;
begin
  Result := AText;
  if (ACode <> '') and AText.StartsWith(ACode + ' ') then
  begin
    Result := Trim(Copy(AText, Length(ACode) + 1, MaxInt));
  end;
end;

{ TMsBuildLogReader }

class function TMsBuildLogReader.Create(const AProject: string): TMsBuildLogReader;
begin
  Result := Default(TMsBuildLogReader);
  Result.FProject := AProject;
  Result.FFolder := TProjectPaths.DirectoryOf(AProject);
  Result.FSuffix := TRegEx.Create(cProjectSuffix, [roIgnoreCase]);
  Result.FTool := TRegEx.Create(cToolMessage, [roIgnoreCase]);
  Result.FTargets := TRegEx.Create(cTargetsFile, [roIgnoreCase]);
end;

function TMsBuildLogReader.WithoutProject(const ALine: string): string;
var
  mSuffix: string;
begin
  Result := Trim(ALine);
  // Der bekannte Name zuerst: Im Pfad dürfen selbst eckige Klammern stehen.
  mSuffix := ' [' + FProject + ']';
  if EndsText(mSuffix, Result) then
  begin
    Result := TrimRight(Copy(Result, 1, Length(Result) - Length(mSuffix)));
  end
  else
  begin
    Result := FSuffix.Replace(Result, '');
  end;
end;

function TMsBuildLogReader.ReadTool(const AText: string; out ALineRead: TMsBuildLine): Boolean;
var
  mMatch: TMatch;
  mLine: Integer;
  mFile: string;
begin
  ALineRead := Default(TMsBuildLine);
  mMatch := FTool.Match(AText);
  Result := mMatch.Success;
  if Result then
  begin
    ALineRead.Item.FileName := FProject;
    ALineRead.Item.Line := -1;
    ALineRead.Item.Column := -1;
    ALineRead.Item.Severity := TCompilerSeverity.Warning;
    if SameText(mMatch.Groups[4].Value, 'error') then
    begin
      ALineRead.Item.Severity := TCompilerSeverity.Error;
    end;
    ALineRead.Item.Code := UpperCase(mMatch.Groups[5].Value);
    ALineRead.Item.Text := Trim(mMatch.Groups[6].Value);
    mFile := Trim(mMatch.Groups[1].Value);
    mLine := StrToIntDef(mMatch.Groups[3].Value, 0);
    // Ohne Nummer melden auch die C++-Compiler; nur sie nennen dabei eine Quelle mit Zeile.
    ALineRead.FromTool := ALineRead.Item.Code.StartsWith(cToolCode) or
      (ALineRead.Item.Code = '') and ((mLine = 0) or FTargets.IsMatch(mFile));
    if not ALineRead.FromTool and (mLine > 0) then
    begin
      ALineRead.Item.FileName := TProjectPaths.Combine(FFolder, mFile);
      ALineRead.Item.Line := mLine - 1;
    end;
  end;
end;

function TMsBuildLogReader.ReadCompiler(const AText: string; out AItem: TCompilerMessage): Boolean;
begin
  Result := TCompilerOutputParser.ParseLine(AText, FFolder, AItem);
  if Result then
  begin
    AItem.Text := WithoutCode(AItem.Text, AItem.Code);
    // Das Projekt behandelt Warnungen als Fehler: Der Bau scheitert daran, also zählt sie als Fehler.
    if (AItem.Severity < TCompilerSeverity.Error) and AText.Contains(': error ' + AItem.Code) then
    begin
      AItem.Severity := TCompilerSeverity.Error;
    end;
    if FTargets.IsMatch(AItem.FileName) then
    begin
      AItem.FileName := FProject;
      AItem.Line := -1;
      AItem.Column := -1;
    end;
  end;
end;

function TMsBuildLogReader.Read(const ALine: string; out ALineRead: TMsBuildLine): Boolean;
var
  mText: string;
begin
  mText := WithoutProject(ALine);
  Result := ReadTool(mText, ALineRead) or ReadCompiler(mText, ALineRead.Item);
end;

{ TMsBuild }

class function TMsBuild.Script: string;
begin
  Result := '@echo off' + cBreak + 'call %1' + cBreak + 'msbuild @' + cResponseName + cBreak +
    'exit /b %ERRORLEVEL%' + cBreak;
end;

class function TMsBuild.ResponseFile(const ACall: TMsBuildCall): string;
var
  mTarget: string;
begin
  mTarget := 'Make';
  if ACall.Rebuild then
  begin
    mTarget := 'Build';
  end;
  Result := Quoted(ACall.ProjectFile) + cBreak + '/t:' + mTarget + cBreak + PropertyLine('Config', ACall.Config) +
    PropertyLine('Platform', ACall.Platform) + '/nologo' + cBreak + '/noconsolelogger' + cBreak +
    '/nodeReuse:false' + cBreak + '/maxcpucount:1' + cBreak + '/fl' + cBreak +
    Quoted('/flp:LogFile=' + cLogName + ';Verbosity=minimal;Encoding=UTF-8;NoSummary') + cBreak;
end;

class function TMsBuild.Request(const AFolder, AShell, ABdsRoot: string): TProcessRequest;
var
  mRoot: string;
begin
  mRoot := ABdsRoot;
  if not mRoot.EndsWith('\') then
  begin
    mRoot := mRoot + '\';
  end;
  Result := Default(TProcessRequest);
  Result.Executable := AShell;
  // Als Argument kommt der Pfad auch mit Umlauten an.
  Result.Arguments := ['/d', '/c', '.\' + cScriptName, mRoot + 'bin\rsvars.bat'];
  Result.WorkingDir := AFolder;
  Result.ConsoleOutput := True;
  Result.WholeTree := True;
  Result.LowPriority := True;
end;

class function TMsBuild.Messages(const ALog: TArray<string>; const AProjectFile: string): TArray<TCompilerMessage>;
var
  mReader: TMsBuildLogReader;
  mLine: string;
  mRead: TMsBuildLine;
  mLines: TArray<TMsBuildLine>;
  mFound: TArray<TCompilerMessage>;
  mCompilerFailed: Boolean;
begin
  mReader := TMsBuildLogReader.Create(AProjectFile);
  mLines := nil;
  mCompilerFailed := False;
  for mLine in ALog do
  begin
    if mReader.Read(mLine, mRead) then
    begin
      mLines := mLines + [mRead];
      mCompilerFailed := mCompilerFailed or
        (not mRead.FromTool and (mRead.Item.Severity >= TCompilerSeverity.Error));
    end;
  end;
  mFound := nil;
  for mRead in mLines do
  begin
    // "dcc32.exe exited with code 1" sagt neben dem Fehler des Compilers nichts Neues.
    if not (mRead.FromTool and mCompilerFailed and (mRead.Item.Severity = TCompilerSeverity.Error)) then
    begin
      mFound := mFound + [mRead.Item];
    end;
  end;
  Result := TCompilerOutputParser.Distinct(mFound);
end;

end.
