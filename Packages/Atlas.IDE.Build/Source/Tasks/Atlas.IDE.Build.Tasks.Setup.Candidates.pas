/// <summary>Projektaufgaben einrichten, Teil ohne VCL: Kandidaten aus Skripten und Schritten der CI suchen und
/// ableiten.</summary>
/// <remarks>
/// Projektaufgaben einrichten (#2298), Teil ohne VCL: Kandidaten für Projektaufgaben suchen und ableiten.
/// - Skripte (*.ps1, *.cmd, *.bat, *.py) in Tools/, Scripts/, Build/ und in der Wurzel des Projekt- bzw.
///   Gruppenordners.
/// - Schritte der CI (.github/workflows/*.yml, *.yaml, .gitlab-ci.yml), die eins dieser Skripte oder einen Compiler
///   (dcc*, msbuild) aufrufen; Argumente und Name kommen aus dem Schritt. Befehle mit secrets., sudo, apt und alles,
///   was weder ein vorhandenes Skript noch ein Compiler ist (reine Linux-Befehle), fallen weg.
/// Je Kandidat: Name (Dateiname ohne Endung bzw. Name des CI-Schritts), Befehl und Argumente (pwsh, python3, eine
/// Batchdatei als Befehl selbst), Gruppe (Check-*, Test-*, Build-* → check, test, build, sonst other) und Muster
/// (pwsh für PowerShell, dcc bzw. msbuild, wenn der Befehl einen Compiler ruft, sonst generic). Die Dateien liest
/// TAtlasTaskSetupFiles (in den Tests gefälscht).</remarks>
unit Atlas.IDE.Build.Tasks.Setup.Candidates;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Setup.Contract;

type
  /// <summary>Fundort mit Anzahl der Kandidaten („Tools/“, 15).</summary>
  TAtlasTaskLocation = record
    Name: string;
    Count: Integer;
  end;

  TAtlasTaskLocations = TArray<TAtlasTaskLocation>;

  TAtlasTaskCandidateSearch = class
  public const
    /// <summary>Ordner mit Skripten im Projekt- bzw. Gruppenordner; '' ist die Wurzel.</summary>
    cScriptFolders: array[0..3] of string = ('Tools', 'Scripts', 'Build', '');
    cScriptMasks: array[0..3] of string = ('*.ps1', '*.cmd', '*.bat', '*.py');
    cWorkflowFolder = '.github/workflows';
    cGitLabFile = '.gitlab-ci.yml';
  public
    /// <summary>Kandidaten im Ordner ARoot; ACwd ist der Arbeitsordner, der in die Aufgabe kommt ('' =
    /// Projektordner, sonst z. B. ${groupDir}).</summary>
    class function Find(const ARoot, ACwd: string; const AFiles: TAtlasTaskSetupFiles): TAtlasTaskCandidates; static;
    /// <summary>Gruppe nach dem Namen: Check-*, Test-*, Build-* (auch mit _ oder Leerzeichen); sonst other.</summary>
    class function GroupOf(const AName: string): TAtlasTaskGroup; static;
    /// <summary>Fundorte mit Anzahl in der Reihenfolge ihres ersten Auftretens.</summary>
    class function Locations(const ACandidates: TAtlasTaskCandidates): TAtlasTaskLocations; static;
    /// <summary>Vorab angehakt: Prüfungen, Tests und Builds, außer mit Hinweis auf Pflichtparameter.</summary>
    class function SelectedByDefault(const ACandidate: TAtlasTaskCandidate): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.StrUtils,
  Atlas.IDE.Build.Tasks.Setup.Workflows;

type
  /// <summary>Ein Aufruf aus der CI, ausgewertet.</summary>
  TCiCall = record
    /// <summary>Skript relativ zur Wurzel (mit /); '' bei einem Compiler.</summary>
    ScriptFile: string;
    /// <summary>Compiler (dcc64, msbuild) bei ScriptFile = ''.</summary>
    Compiler: string;
    Args: TArray<string>;
    Dropped: Boolean;
    StepName: string;
    Workflow: string;
  end;

const
  cCompilers: array[0..9] of string = ('dcc32', 'dcc64', 'dccosx', 'dccosx64', 'dccosxarm64', 'dcclinux64',
    'dcciosarm64', 'dccaarm', 'dccios32', 'msbuild');
  cScriptExtensions: array[0..3] of string = ('.ps1', '.cmd', '.bat', '.py');
  cExeSuffix = '.exe';
  /// <summary>Das Skript steht in den ersten Wörtern des Aufrufs (nach einem Interpreter und seinen Schaltern).
  /// </summary>
  cMaxScriptWordIndex = 3;
  /// <summary>Ausdruck der Workflows: ${{ … }}.</summary>
  cExpressionOpen = '${{';
  cExpressionClose = '}}';

function JoinFolder(const ARoot, ARelative: string): string;
begin
  Result := IncludeTrailingPathDelimiter(ARoot) + StringReplace(ARelative, '/', PathDelim, [rfReplaceAll]);
end;

function IsScriptWord(const AWord: string): Boolean;
var
  mExtension: string;
begin
  Result := False;
  for mExtension in cScriptExtensions do
  begin
    if EndsText(mExtension, AWord) then
    begin
      Result := True;
    end;
  end;
end;

/// <summary>Ist APath kein fester relativer Pfad: leer, absolut, mit Laufwerk, nach oben oder mit Variable?</summary>
function IsUnfixedPath(const APath: string): Boolean;
begin
  Result := (APath = '') or CharInSet(APath[1], ['/', '$', '%']) or (Pos(':', APath) > 0) or (Pos('..', APath) > 0);
  Result := Result or (Pos('{', APath) > 0) or (Pos('$', APath) > 0);
end;

/// <summary>Skriptpfad der CI als relativer Pfad mit /; '' bei Variablen, absoluten Pfaden und Pfaden nach oben.
/// </summary>
function RelativeScript(const AWord: string): string;
begin
  Result := StringReplace(Trim(AWord), '\', '/', [rfReplaceAll]);
  while StartsStr('./', Result) do
  begin
    Delete(Result, 1, Length('./'));
  end;
  if IsUnfixedPath(Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Programm ohne Pfad und ohne .exe, klein.</summary>
function ProgramOf(const AWord: string): string;
begin
  Result := LowerCase(AWord);
  Result := Copy(Result, LastDelimiter('/\', Result) + 1, MaxInt);
  if EndsStr(cExeSuffix, Result) then
  begin
    SetLength(Result, Length(Result) - Length(cExeSuffix));
  end;
end;

function IsCompiler(const AProgram: string): Boolean;
var
  mCompiler: string;
begin
  Result := False;
  for mCompiler in cCompilers do
  begin
    if AProgram = mCompiler then
    begin
      Result := True;
    end;
  end;
end;

/// <summary>Enthält das Wort eine Variable der CI (${{ … }}, $GITHUB_…, $env:…, %…%)?</summary>
function HasCiVariable(const AWord: string): Boolean;
begin
  Result := (Pos('${{', AWord) > 0) or (Pos('$', AWord) > 0) or ((Pos('%', AWord) > 0) and
    (Pos('%', AWord) < LastDelimiter('%', AWord)));
end;

/// <summary>Argumente ab APos ohne die, die eine Variable der CI enthalten (samt vorangehender Option); ADropped
/// meldet, dass etwas wegfiel.</summary>
function CleanArgs(const AWords: TArray<string>; AFrom: Integer; out ADropped: Boolean): TArray<string>;
var
  mIndex: Integer;
  mList: TList<string>;
begin
  ADropped := False;
  mList := TList<string>.Create;
  try
    for mIndex := AFrom to High(AWords) do
    begin
      if HasCiVariable(AWords[mIndex]) then
      begin
        ADropped := True;
        // Der Wert gehört zu der Option davor („-Base origin/${{ … }}“): beides weg.
        if (mList.Count > 0) and StartsStr('-', mList[mList.Count - 1]) and not StartsStr('-', AWords[mIndex]) then
        begin
          mList.Delete(mList.Count - 1);
        end;
      end
      else
      begin
        mList.Add(AWords[mIndex]);
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

/// <summary>Ausdrücke ${{ … }} ohne Leerzeichen, damit sie ein Wort bleiben.</summary>
function CollapseExpressions(const ALine: string): string;
var
  mIndex: Integer;
  mDepth: Integer;
begin
  Result := '';
  mDepth := 0;
  mIndex := 1;
  while mIndex <= Length(ALine) do
  begin
    if Copy(ALine, mIndex, Length(cExpressionOpen)) = cExpressionOpen then
    begin
      mDepth := 1;
    end
    else if (mDepth > 0) and (Copy(ALine, mIndex, Length(cExpressionClose)) = cExpressionClose) then
    begin
      mDepth := 0;
    end;
    if (mDepth = 0) or not CharInSet(ALine[mIndex], [' ', #9]) then
    begin
      Result := Result + ALine[mIndex];
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Aufruf aus einer Befehlszeile der CI; False, wenn sie weder ein Skript noch einen Compiler ruft.
/// </summary>
function ParseCall(const ALine: string; out ACall: TCiCall): Boolean;
var
  mWords: TArray<string>;
  mIndex: Integer;
begin
  ACall := Default(TCiCall);
  Result := False;
  if TAtlasTaskWorkflows.Unusable(ALine) then
  begin
    Exit;
  end;
  mWords := TAtlasTaskWorkflows.Words(CollapseExpressions(ALine));
  if Length(mWords) = 0 then
  begin
    Exit;
  end;
  for mIndex := 0 to High(mWords) do
  begin
    if (ACall.ScriptFile = '') and IsScriptWord(mWords[mIndex]) and (mIndex <= cMaxScriptWordIndex) then
    begin
      ACall.ScriptFile := RelativeScript(mWords[mIndex]);
      if ACall.ScriptFile <> '' then
      begin
        ACall.Args := CleanArgs(mWords, mIndex + 1, ACall.Dropped);
        Result := True;
      end;
    end;
  end;
  if not Result and IsCompiler(ProgramOf(mWords[0])) then
  begin
    ACall.Compiler := ProgramOf(mWords[0]);
    ACall.Args := CleanArgs(mWords, 1, ACall.Dropped);
    Result := True;
  end;
end;

/// <summary>Aufrufe aus allen Workflow-Dateien der Wurzel.</summary>
function CiCalls(const ARoot: string; const AFiles: TAtlasTaskSetupFiles): TArray<TCiCall>;
var
  mList: TList<TCiCall>;

  procedure Read(const ARelative: string);
  var
    mText: string;
    mCommand: TAtlasCiCommand;
    mCall: TCiCall;
  begin
    if not AFiles.ReadText(JoinFolder(ARoot, ARelative), mText) then
    begin
      Exit;
    end;
    for mCommand in TAtlasTaskWorkflows.Commands(mText) do
    begin
      if ParseCall(mCommand.Line, mCall) then
      begin
        mCall.StepName := mCommand.StepName;
        mCall.Workflow := ARelative;
        mList.Add(mCall);
      end;
    end;
  end;

var
  mName: string;
  mMask: string;
begin
  mList := TList<TCiCall>.Create;
  try
    for mMask in TArray<string>.Create('*.yml', '*.yaml') do
    begin
      for mName in AFiles.ListFiles(JoinFolder(ARoot, TAtlasTaskCandidateSearch.cWorkflowFolder), mMask) do
      begin
        Read(TAtlasTaskCandidateSearch.cWorkflowFolder + '/' + mName);
      end;
    end;
    Read(TAtlasTaskCandidateSearch.cGitLabFile);
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

function ContainsCompilerWord(const AText, AWord: string): Boolean;
begin
  Result := Pos(AWord, LowerCase(AText)) > 0;
end;

/// <summary>Muster nach dem Inhalt eines Skripts, das kein PowerShell ist: ruft es einen Compiler?</summary>
function MatcherByContent(const AText: string): TAtlasTaskMatcherKind;
var
  mCompiler: string;
begin
  Result := TAtlasTaskMatcherKind.Generic;
  for mCompiler in cCompilers do
  begin
    if (Result = TAtlasTaskMatcherKind.Generic) and ContainsCompilerWord(AText, mCompiler) then
    begin
      if mCompiler = 'msbuild' then
      begin
        Result := TAtlasTaskMatcherKind.MsBuild;
      end
      else
      begin
        Result := TAtlasTaskMatcherKind.Dcc;
      end;
    end;
  end;
end;

/// <summary>Verlangt das PowerShell-Skript Parameter (Mandatory)?</summary>
function HasMandatory(const AText: string): Boolean;
begin
  Result := ContainsCompilerWord(AText, '[parameter(') and ContainsCompilerWord(AText, 'mandatory');
end;

/// <summary>Befehl und Argumente für das Skript ARelative (mit /) mit den Argumenten AArgs.</summary>
procedure CommandFor(const ARelative: string; const AArgs: TArray<string>; out ACommand: string;
  out AAll: TArray<string>);
begin
  if EndsText('.py', ARelative) then
  begin
    ACommand := 'python3';
    AAll := TArray<string>.Create(ARelative) + AArgs;
  end
  else if EndsText('.ps1', ARelative) then
  begin
    ACommand := 'pwsh';
    AAll := TArray<string>.Create(ARelative) + AArgs;
  end
  else
  begin
    // Die Batchdatei selbst als Befehl: Den Weg über cmd.exe nimmt der Start der Aufgabe (#4364).
    ACommand := StringReplace(ARelative, '/', '\', [rfReplaceAll]);
    AAll := Copy(AArgs);
  end;
end;

/// <summary>Kandidat für ein Skript der Wurzel (ohne CI).</summary>
function ScriptCandidate(const ARoot, ACwd, AFolder, AFile: string; const AFiles: TAtlasTaskSetupFiles):
  TAtlasTaskCandidate;
var
  mRelative: string;
  mText: string;
begin
  Result := Default(TAtlasTaskCandidate);
  mRelative := AFile;
  Result.Location := '';
  if AFolder <> '' then
  begin
    mRelative := AFolder + '/' + AFile;
    Result.Location := AFolder + '/';
  end;
  Result.Name := ChangeFileExt(AFile, '');
  Result.Cwd := ACwd;
  Result.Source := TAtlasTaskCandidateSource.Script;
  Result.Group := TAtlasTaskCandidateSearch.GroupOf(Result.Name);
  CommandFor(mRelative, nil, Result.Command, Result.Args);
  if not AFiles.ReadText(JoinFolder(ARoot, mRelative), mText) then
  begin
    mText := '';
  end;
  if EndsText('.ps1', AFile) then
  begin
    Result.Matcher := TAtlasTaskMatcherKind.Pwsh;
    if HasMandatory(mText) then
    begin
      Result.Hint := TAtlasTaskCandidateHint.MandatoryParameters;
    end;
  end
  else
  begin
    Result.Matcher := MatcherByContent(mText);
  end;
end;

/// <summary>Zahl der Wörter vor den eigenen Argumenten: 1 für das Skript eines Interpreters (pwsh, python3), 0 bei
/// einer Batchdatei, die selbst der Befehl ist.</summary>
function LeadingArgCount(const ACandidate: TAtlasTaskCandidate): Integer;
begin
  Result := Ord(not IsScriptWord(ACandidate.Command));
end;

/// <summary>Relativer Pfad des Skripts eines Kandidaten (mit /).</summary>
function ScriptPathOf(const ACandidate: TAtlasTaskCandidate): string;
var
  mPath: string;
begin
  mPath := ACandidate.Command;
  if LeadingArgCount(ACandidate) > 0 then
  begin
    mPath := ACandidate.Args[0];
  end;
  Result := StringReplace(mPath, '\', '/', [rfReplaceAll]);
end;

/// <summary>Argumente der CI übernehmen: ein Skript mit Pflichtparametern bekommt sie hier.</summary>
procedure TakeCiArgs(var ACandidate: TAtlasTaskCandidate; const ACall: TCiCall);
var
  mCommand: string;
  mAll: TArray<string>;
begin
  CommandFor(ScriptPathOf(ACandidate), ACall.Args, mCommand, mAll);
  ACandidate.Args := mAll;
  ACandidate.Hint := TAtlasTaskCandidateHint.None;
  if ACall.Dropped then
  begin
    ACandidate.Hint := TAtlasTaskCandidateHint.ArgumentsDropped;
  end;
end;

/// <summary>Kandidat nur aus der CI: Skript, das es in einem anderen Ordner gibt, oder Compileraufruf.</summary>
function CiCandidate(const ACall: TCiCall; const ACwd: string; const AFiles: TAtlasTaskSetupFiles;
  const ARoot: string): TAtlasTaskCandidate;
var
  mText: string;
begin
  Result := Default(TAtlasTaskCandidate);
  Result.Cwd := ACwd;
  Result.Source := TAtlasTaskCandidateSource.Workflow;
  Result.Location := ACall.Workflow;
  if ACall.ScriptFile <> '' then
  begin
    Result.Name := ChangeFileExt(ExtractFileName(StringReplace(ACall.ScriptFile, '/', PathDelim, [rfReplaceAll])), '');
    CommandFor(ACall.ScriptFile, ACall.Args, Result.Command, Result.Args);
    Result.Matcher := TAtlasTaskMatcherKind.Generic;
    if EndsText('.ps1', ACall.ScriptFile) then
    begin
      Result.Matcher := TAtlasTaskMatcherKind.Pwsh;
    end
    else if AFiles.ReadText(JoinFolder(ARoot, ACall.ScriptFile), mText) then
    begin
      Result.Matcher := MatcherByContent(mText);
    end;
  end
  else
  begin
    Result.Name := ACall.StepName;
    if Result.Name = '' then
    begin
      Result.Name := ACall.Compiler;
    end;
    Result.Command := ACall.Compiler;
    Result.Args := ACall.Args;
    Result.Matcher := TAtlasTaskMatcherKind.Dcc;
    if ACall.Compiler = 'msbuild' then
    begin
      Result.Matcher := TAtlasTaskMatcherKind.MsBuild;
    end;
  end;
  Result.Group := TAtlasTaskCandidateSearch.GroupOf(Result.Name);
  if ACall.Compiler <> '' then
  begin
    Result.Group := TAtlasTaskGroup.Build;
  end;
  if ACall.Dropped then
  begin
    Result.Hint := TAtlasTaskCandidateHint.ArgumentsDropped;
  end;
end;

/// <summary>Skripte der Ordner cScriptFolders (nur Namen, nach Namen sortiert).</summary>
function ScriptCandidates(const ARoot, ACwd: string; const AFiles: TAtlasTaskSetupFiles): TArray<TAtlasTaskCandidate>;
var
  mList: TList<TAtlasTaskCandidate>;
  mFolder: string;
  mMask: string;
  mNames: TList<string>;
  mName: string;
begin
  mList := TList<TAtlasTaskCandidate>.Create;
  mNames := TList<string>.Create;
  try
    for mFolder in TAtlasTaskCandidateSearch.cScriptFolders do
    begin
      mNames.Clear;
      for mMask in TAtlasTaskCandidateSearch.cScriptMasks do
      begin
        mNames.AddRange(AFiles.ListFiles(JoinFolder(ARoot, mFolder), mMask));
      end;
      mNames.Sort(TComparer<string>.Construct(
        function(const ALeft, ARight: string): Integer
        begin
          Result := CompareText(ALeft, ARight);
        end));
      for mName in mNames do
      begin
        mList.Add(ScriptCandidate(ARoot, ACwd, mFolder, mName, AFiles));
      end;
    end;
    Result := mList.ToArray;
  finally
    mNames.Free;
    mList.Free;
  end;
end;

/// <summary>Index des Kandidaten, dessen Skript ARelative ist; -1 ohne.</summary>
function IndexOfScript(const ACandidates: TList<TAtlasTaskCandidate>; const ARelative: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to ACandidates.Count - 1 do
  begin
    if (ACandidates[mIndex].Source = TAtlasTaskCandidateSource.Script) and
      SameText(ScriptPathOf(ACandidates[mIndex]), ARelative) then
    begin
      Result := mIndex;
      Break;
    end;
  end;
end;

function IndexOfName(const ACandidates: TList<TAtlasTaskCandidate>; const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to ACandidates.Count - 1 do
  begin
    if SameText(ACandidates[mIndex].Name, AName) then
    begin
      Result := mIndex;
      Break;
    end;
  end;
end;

/// <summary>Gleiche Namen unterscheiden: Fundort bzw. laufende Nummer in Klammern.</summary>
procedure MakeNamesUnique(const ACandidates: TList<TAtlasTaskCandidate>);
var
  mIndex: Integer;
  mCandidate: TAtlasTaskCandidate;
  mNumber: Integer;
  mBase: string;
  mFirst: Integer;
begin
  for mIndex := 0 to ACandidates.Count - 1 do
  begin
    mCandidate := ACandidates[mIndex];
    mBase := mCandidate.Name;
    mNumber := 1;
    // Frühere Namen sind schon eindeutig: Steht der Name weiter vorn, bekommt er eine Nummer.
    mFirst := IndexOfName(ACandidates, mCandidate.Name);
    while (mFirst >= 0) and (mFirst < mIndex) do
    begin
      Inc(mNumber);
      mCandidate.Name := Format('%s (%d)', [mBase, mNumber]);
      mFirst := IndexOfName(ACandidates, mCandidate.Name);
    end;
    ACandidates[mIndex] := mCandidate;
  end;
end;

{ TAtlasTaskCandidateSearch }

class function TAtlasTaskCandidateSearch.Find(const ARoot, ACwd: string; const AFiles: TAtlasTaskSetupFiles):
  TAtlasTaskCandidates;
var
  mList: TList<TAtlasTaskCandidate>;
  mCall: TCiCall;
  mCandidate: TAtlasTaskCandidate;
  mIndex: Integer;
begin
  mList := TList<TAtlasTaskCandidate>.Create;
  try
    mList.AddRange(ScriptCandidates(ARoot, ACwd, AFiles));
    for mCall in CiCalls(ARoot, AFiles) do
    begin
      mIndex := -1;
      if mCall.ScriptFile <> '' then
      begin
        mIndex := IndexOfScript(mList, mCall.ScriptFile);
      end;
      if mIndex >= 0 then
      begin
        // Dasselbe Skript: die Argumente der CI gelten (das erste Vorkommen zählt).
        if (mList[mIndex].Hint <> TAtlasTaskCandidateHint.ArgumentsDropped) and (Length(mCall.Args) > 0) and
          (Length(mList[mIndex].Args) = LeadingArgCount(mList[mIndex])) then
        begin
          mCandidate := mList[mIndex];
          TakeCiArgs(mCandidate, mCall);
          mList[mIndex] := mCandidate;
        end;
      end
      else if (mCall.ScriptFile = '') or AFiles.FileExists(JoinFolder(ARoot, mCall.ScriptFile)) then
      begin
        mCandidate := CiCandidate(mCall, ACwd, AFiles, ARoot);
        mList.Add(mCandidate);
      end;
    end;
    MakeNamesUnique(mList);
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

class function TAtlasTaskCandidateSearch.GroupOf(const AName: string): TAtlasTaskGroup;

  function HasGroupPrefix(const APrefix: string): Boolean;
  begin
    Result := StartsText(APrefix, AName) and ((Length(AName) = Length(APrefix)) or
      CharInSet(AName[Length(APrefix) + 1], ['-', '_', ' ']));
  end;

begin
  Result := TAtlasTaskGroup.Other;
  if HasGroupPrefix('Check') then
  begin
    Result := TAtlasTaskGroup.Check;
  end
  else if HasGroupPrefix('Test') then
  begin
    Result := TAtlasTaskGroup.Test;
  end
  else if HasGroupPrefix('Build') then
  begin
    Result := TAtlasTaskGroup.Build;
  end;
end;

/// <summary>Index des Fundorts AName (Groß-/Kleinschreibung egal) in AList; -1 ohne.</summary>
function LocationIndex(AList: TList<TAtlasTaskLocation>; const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to AList.Count - 1 do
  begin
    if SameText(AList[mIndex].Name, AName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

class function TAtlasTaskCandidateSearch.Locations(const ACandidates: TAtlasTaskCandidates): TAtlasTaskLocations;
var
  mCandidate: TAtlasTaskCandidate;
  mList: TList<TAtlasTaskLocation>;
  mItem: TAtlasTaskLocation;
  mIndex: Integer;
begin
  mList := TList<TAtlasTaskLocation>.Create;
  try
    for mCandidate in ACandidates do
    begin
      mItem.Name := mCandidate.Location;
      if mItem.Name = '' then
      begin
        mItem.Name := './';
      end;
      mIndex := LocationIndex(mList, mItem.Name);
      if mIndex < 0 then
      begin
        mItem.Count := 1;
        mList.Add(mItem);
      end
      else
      begin
        mItem := mList[mIndex];
        Inc(mItem.Count);
        mList[mIndex] := mItem;
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

class function TAtlasTaskCandidateSearch.SelectedByDefault(const ACandidate: TAtlasTaskCandidate): Boolean;
begin
  Result := (ACandidate.Group <> TAtlasTaskGroup.Other) and
    (ACandidate.Hint <> TAtlasTaskCandidateHint.MandatoryParameters);
end;

end.
