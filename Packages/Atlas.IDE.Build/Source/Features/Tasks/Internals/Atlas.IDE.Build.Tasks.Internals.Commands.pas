/// <summary>Befehlszeile einer Projektaufgabe ohne Betriebssystem: Programm finden, Umgebung zusammenführen,
/// Befehlszeile bauen.</summary>
/// <remarks>
/// Befehlszeile einer Projektaufgabe (#900), ohne Betriebssystem prüfbar:
/// - FindProgram: mit Pfad gegen den Arbeitsordner, sonst im Arbeitsordner und
///   in PATH, jeweils auch mit den Endungen aus PATHEXT. Ohne Treffer ''.
/// - MergeEnvironment: Umgebung des Plugins, darüber env der Aufgabe (Namen
///   ohne Groß-/Kleinschreibung).
/// - UnwrapShell: „cmd /c Batchdatei …“ wird zur Batchdatei selbst, damit es
///   nur einen Weg zu cmd.exe gibt (#4364). Freie Befehlszeilen („cmd /c dir“,
///   Verkettung, Umleitung, %NAME%) bleiben: Dort ist die Deutung durch cmd
///   gewollt, aber nur für Zeichen, die in der atlas.json stehen.
/// - TryBuildCommandLine nach den Regeln von CommandLineToArgvW; .bat und .cmd
///   laufen über cmd.exe /d /v:off /s /c und haben eigene Regeln
///   (TTextCommandLine.TryJoinForCmd). Argumente enthalten eingesetzte Datei-
///   und Ordnernamen, denen niemand zugestimmt hat: Lässt sich eins nicht
///   schützen, startet die Aufgabe nicht.
/// Den Prozess selbst startet Atlas.IDE.Build.Tasks.Providers.Process.</remarks>
unit Atlas.IDE.Build.Tasks.Internals.Commands;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Internals.Matchers;

type
  /// <summary>Pfad des Programms zu ACommand oder '' (FindProgram mit der Umgebung der Aufgabe).</summary>
  TAtlasTaskFindProgram = reference to function(const ACommand: string): string;

  /// <summary>Ergebnis von TryBuildCommandLine.</summary>
  TAtlasTaskCommandLine = record
    /// <summary>Befehlszeile für CreateProcess; '' nach einer Ablehnung.</summary>
    Text: string;
    /// <summary>Wort, das sich nicht an cmd.exe übergeben lässt; sonst ''.</summary>
    Refused: string;
    /// <summary>Text beginnt mit cmd.exe: Zu starten ist der Kommandoprozessor, nicht das Programm.</summary>
    ThroughShell: Boolean;
  end;

  TAtlasTaskCommands = class
  public
    /// <summary>Pfad des Programms ACommand oder ''. APath und APathExt wie die Umgebungsvariablen PATH und
    /// PATHEXT (durch ; getrennt).</summary>
    class function FindProgram(const ACommand, ACwd, APath, APathExt: string;
      const AExists: TAtlasTaskFileExists): string; static;
    /// <summary>ACurrent („NAME=Wert“) mit ANames/AValues überschrieben bzw. ergänzt.</summary>
    class function MergeEnvironment(const ACurrent, ANames, AValues: TArray<string>): TArray<string>; static;
    /// <summary>Ist AProgram cmd.exe und ruft mit /c (davor höchstens /d und /s) eine vorhandene Batchdatei auf, wird
    /// sie zu AProgram, und AArgs behält nur ihre Argumente; sonst bleibt beides unverändert, auch wenn AWritten (die
    /// Argumente wie in der atlas.json) Zeichen für cmd.exe enthält.</summary>
    class procedure UnwrapShell(const AFind: TAtlasTaskFindProgram; const AWritten: TArray<string>;
      var AProgram: string; var AArgs: TArray<string>); static;
    /// <summary>Befehlszeile für AProgram, eine Batchdatei über cmd.exe. False, wenn sich ein Wort nicht an cmd.exe
    /// übergeben lässt (ALine.Refused); bei cmd.exe selbst ein Wort, in das eine Variable Zeichen für cmd.exe
    /// eingesetzt hat (Vergleich mit AWritten, den Argumenten wie in der atlas.json).</summary>
    class function TryBuildCommandLine(const AProgram: string; const AArgs, AWritten: TArray<string>;
      out ALine: TAtlasTaskCommandLine): Boolean; static;
    /// <summary>True für .bat und .cmd.</summary>
    class function IsBatch(const AProgram: string): Boolean; static;
  end;

implementation

uses
  Atlas.Text.CommandLine;

function HasPathPart(const ACommand: string): Boolean;
begin
  Result := (Pos('\', ACommand) > 0) or (Pos('/', ACommand) > 0) or ((Length(ACommand) >= 2) and
    (ACommand[2] = ':'));
end;

function JoinPath(const AFolder, AName: string): string;
var
  mFolder: string;
begin
  mFolder := AFolder;
  while (mFolder <> '') and CharInSet(mFolder[Length(mFolder)], ['\', '/']) do
  begin
    SetLength(mFolder, Length(mFolder) - 1);
  end;
  Result := mFolder + '\' + AName;
  // Unter Linux (Tests unter FPC) gilt / als Trenner.
  if PathDelim <> '\' then
  begin
    Result := StringReplace(Result, '\', PathDelim, [rfReplaceAll]);
  end;
end;

/// <summary>Endungen aus PATHEXT (klein); ohne Angabe .com, .exe, .bat, .cmd.</summary>
function ProgramExtensions(const APathExt: string): TArray<string>;
var
  mExtension: string;
begin
  Result := nil;
  for mExtension in APathExt.Split([';']) do
  begin
    if Trim(mExtension) <> '' then
    begin
      Result := Result + [AnsiLowerCase(Trim(mExtension))];
    end;
  end;
  if Length(Result) = 0 then
  begin
    Result := TArray<string>.Create('.com', '.exe', '.bat', '.cmd');
  end;
end;

/// <summary>Arbeitsordner (falls angegeben) und die Ordner aus PATH ohne Anführungszeichen.</summary>
function ProgramFolders(const ACwd, APath: string): TArray<string>;
var
  mFolder: string;
begin
  Result := nil;
  if ACwd <> '' then
  begin
    Result := Result + [ACwd];
  end;
  for mFolder in APath.Split([';']) do
  begin
    if Trim(mFolder) <> '' then
    begin
      Result := Result + [Trim(StringReplace(mFolder, '"', '', [rfReplaceAll]))];
    end;
  end;
end;

/// <summary>ACandidate mit eigener Endung, sonst mit einer der Endungen AExtensions; '' ohne Treffer.</summary>
function ProbeProgram(const ACandidate: string; const AExtensions: TArray<string>;
  const AExists: TAtlasTaskFileExists): string;
var
  mExt: string;
begin
  // Mit eigener Endung zuerst so, wie sie dasteht.
  if (ExtractFileExt(ACandidate) <> '') and AExists(ACandidate) then
  begin
    Exit(ACandidate);
  end;
  for mExt in AExtensions do
  begin
    if AExists(ACandidate + mExt) then
    begin
      Exit(ACandidate + mExt);
    end;
  end;
  Result := '';
end;

/// <summary>Ist AProgram der Kommandoprozessor?</summary>
function IsShell(const AProgram: string): Boolean;
begin
  Result := SameText(Copy(AProgram, LastDelimiter('\/', AProgram) + 1, MaxInt), 'cmd.exe');
end;

/// <summary>Index des Worts nach /c, wenn davor nur /d und /s stehen; sonst -1.</summary>
function ShellCommandIndex(const AArgs: TArray<string>): Integer;
var
  mIndex: Integer;
begin
  mIndex := 0;
  while (mIndex <= High(AArgs)) and (SameText(AArgs[mIndex], '/d') or SameText(AArgs[mIndex], '/s')) do
  begin
    Inc(mIndex);
  end;
  Result := -1;
  if (mIndex < High(AArgs)) and SameText(AArgs[mIndex], '/c') then
  begin
    Result := mIndex + 1;
  end;
end;

/// <summary>Zahl der Zeichen in AWord, die cmd.exe deutet: Verkettung, Umleitung, ^, %, " und Steuerzeichen.</summary>
function ShellCharCount(const AWord: string): Integer;
var
  mChar: Char;
begin
  Result := 0;
  for mChar in AWord do
  begin
    if (mChar < ' ') or CharInSet(mChar, ['&', '|', '<', '>', '^', '%', '"']) then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Enthält ein Wort ein Zeichen, das cmd.exe deutet?</summary>
function HasShellChars(const AWords: TArray<string>): Boolean;
var
  mWord: string;
begin
  Result := False;
  for mWord in AWords do
  begin
    Result := Result or (ShellCharCount(mWord) > 0);
  end;
end;

/// <summary>Erstes Wort aus AArgs, das mehr Zeichen für cmd.exe enthält als in AWritten steht: Sie kommen aus einer
/// eingesetzten Variablen. '' ohne; auch wenn AWritten fehlt (keine Variablen eingesetzt).</summary>
function InsertedShellWord(const AArgs, AWritten: TArray<string>): string;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AArgs) do
  begin
    if (mIndex <= High(AWritten)) and (ShellCharCount(AArgs[mIndex]) > ShellCharCount(AWritten[mIndex])) then
    begin
      Exit(AArgs[mIndex]);
    end;
  end;
  Result := '';
end;

{ TAtlasTaskCommands }

class function TAtlasTaskCommands.FindProgram(const ACommand, ACwd, APath, APathExt: string;
  const AExists: TAtlasTaskFileExists): string;
var
  mExtensions: TArray<string>;
  mFolder, mBase: string;
begin
  Result := '';
  if Trim(ACommand) = '' then
  begin
    Exit;
  end;
  mExtensions := ProgramExtensions(APathExt);
  if HasPathPart(ACommand) then
  begin
    mBase := ACommand;
    if not ((Length(mBase) >= 2) and (mBase[2] = ':')) and not CharInSet(mBase[1], ['\', '/']) and (ACwd <> '') then
    begin
      mBase := JoinPath(ACwd, mBase);
    end;
    Exit(ProbeProgram(mBase, mExtensions, AExists));
  end;
  for mFolder in ProgramFolders(ACwd, APath) do
  begin
    Result := ProbeProgram(JoinPath(mFolder, ACommand), mExtensions, AExists);
    if Result <> '' then
    begin
      Exit;
    end;
  end;
end;

class function TAtlasTaskCommands.MergeEnvironment(const ACurrent, ANames, AValues: TArray<string>): TArray<string>;
var
  mIndex, mItem, mSplit: Integer;
  mFound: Boolean;
begin
  Result := Copy(ACurrent);
  for mIndex := 0 to High(ANames) do
  begin
    if (Trim(ANames[mIndex]) = '') or (mIndex > High(AValues)) then
    begin
      Continue;
    end;
    mFound := False;
    for mItem := 0 to High(Result) do
    begin
      // Einträge wie „=C:=C:\“ beginnen mit „=“ und gehören zum Prozess.
      mSplit := Pos('=', Copy(Result[mItem], 2, MaxInt)) + 1;
      if (mSplit > 1) and SameText(Copy(Result[mItem], 1, mSplit - 1), ANames[mIndex]) then
      begin
        Result[mItem] := ANames[mIndex] + '=' + AValues[mIndex];
        mFound := True;
        Break;
      end;
    end;
    if not mFound then
    begin
      Result := Result + [ANames[mIndex] + '=' + AValues[mIndex]];
    end;
  end;
end;

class procedure TAtlasTaskCommands.UnwrapShell(const AFind: TAtlasTaskFindProgram; const AWritten: TArray<string>;
  var AProgram: string; var AArgs: TArray<string>);
var
  mIndex: Integer;
  mScript: string;
begin
  mIndex := ShellCommandIndex(AArgs);
  if (mIndex < 0) or not IsShell(AProgram) or not IsBatch(AArgs[mIndex]) or HasShellChars(AWritten) then
  begin
    Exit;
  end;
  // Auf der Platte nachsehen: „call a.cmd“ in einem Wort endet auch auf .cmd, ist aber keine Datei.
  mScript := AFind(AArgs[mIndex]);
  if mScript <> '' then
  begin
    AProgram := mScript;
    AArgs := Copy(AArgs, mIndex + 1, MaxInt);
  end;
end;

class function TAtlasTaskCommands.TryBuildCommandLine(const AProgram: string; const AArgs, AWritten: TArray<string>;
  out ALine: TAtlasTaskCommandLine): Boolean;
const
  // /s: cmd nimmt nur die äußeren Anführungszeichen weg, der Rest bleibt wie geschrieben.
  // /v:off: keine verzögerte Ersetzung (!NAME!), auch wenn die Registry sie einschaltet.
  cBatchShell = 'cmd.exe /d /v:off /s /c "%s"';
begin
  ALine := Default(TAtlasTaskCommandLine);
  ALine.ThroughShell := IsBatch(AProgram);
  if not ALine.ThroughShell then
  begin
    if IsShell(AProgram) then
    begin
      ALine.Refused := InsertedShellWord(AArgs, AWritten);
    end;
    if ALine.Refused = '' then
    begin
      ALine.Text := TTextCommandLine.Join(AProgram, AArgs);
    end;
    Exit(ALine.Refused = '');
  end;
  Result := TTextCommandLine.TryJoinForCmd(AProgram, AArgs, ALine.Text, ALine.Refused);
  if Result then
  begin
    ALine.Text := Format(cBatchShell, [ALine.Text]);
  end;
end;

class function TAtlasTaskCommands.IsBatch(const AProgram: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AProgram), '.bat') or SameText(ExtractFileExt(AProgram), '.cmd');
end;

end.
