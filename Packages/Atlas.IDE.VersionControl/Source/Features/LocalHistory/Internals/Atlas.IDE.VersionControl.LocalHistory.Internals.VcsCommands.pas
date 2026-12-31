/// <summary>Befehle der Versionsverwaltung, vor denen der lokale Verlauf eine Marke setzt.</summary>
/// <remarks>
/// #4005: Erkannt wird der Unterbefehl hinter den globalen Optionen von git und svn. Es zählen nur Befehle, die Atlas
/// aufruft und die Dateien der Arbeitskopie ändern (pull, checkout, merge, stash; update, switch, merge). Lesende
/// Unterbefehle (stash list), Proben (--dry-run) und der Abbruch eines Merges gehören nicht dazu: Vor dem Merge steht
/// schon eine Marke. svn checkout legt einen neuen Ordner an und berührt den offenen nicht.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Internals.VcsCommands;

interface

type
  /// <summary>Erkennt Befehle, die Dateien der Arbeitskopie ändern.</summary>
  TAtlasLocalHistoryVcsCommands = class
  public
    /// <summary>Name des Befehls für die Marke („git pull“), wenn AExecutable mit AArguments Dateien der Arbeitskopie
    /// ändert, sonst ''.</summary>
    class function NameOf(const AExecutable: string; const AArguments: TArray<string>): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  cGit = 'git';
  cSvn = 'svn';
  /// <summary>Unterbefehle, die Dateien der Arbeitskopie ändern.</summary>
  cGitChanging: array[0..3] of string = ('pull', 'checkout', 'merge', 'stash');
  cSvnChanging: array[0..2] of string = ('update', 'switch', 'merge');
  /// <summary>Globale Optionen, deren Wert als eigenes Argument folgt.</summary>
  cGitValues: array[0..5] of string = ('-c', '-C', '--git-dir', '--work-tree', '--namespace', '--exec-path');
  cSvnValues: array[0..3] of string = ('--username', '--password', '--config-dir', '--config-option');
  /// <summary>Argumente hinter dem Unterbefehl, mit denen er keine Dateien ändert oder nur zurücknimmt.</summary>
  cHarmless: array[0..5] of string = ('list', 'show', 'drop', 'clear', '--abort', '--dry-run');

/// <summary>Name des Programms AExecutable ohne Ordner und Endung, klein geschrieben. ExtractFileName trennt unter
/// Linux nicht an „\“.</summary>
function ProgramOf(const AExecutable: string): string;
begin
  Result := AExecutable.Replace('\', '/').ToLowerInvariant;
  Result := Result.Substring(Result.LastIndexOf('/') + 1);
  if Result.EndsWith('.exe') then
  begin
    Result := Result.Substring(0, Result.Length - Length('.exe'));
  end;
end;

/// <summary>Stelle des Unterbefehls in AArguments hinter den globalen Optionen; ihre Länge, wenn keiner da ist.
/// AValues: Optionen, deren Wert als eigenes Argument folgt.</summary>
function CommandIndex(const AArguments: TArray<string>; const AValues: array of string): Integer;
begin
  Result := 0;
  while (Result < Length(AArguments)) and AArguments[Result].StartsWith('-') do
  begin
    if MatchStr(AArguments[Result], AValues) then
    begin
      Inc(Result);
    end;
    Inc(Result);
  end;
end;

/// <summary>Unterbefehl aus AArguments, wenn er in AChanging steht und kein Argument dahinter ihn harmlos macht; sonst
/// ''.</summary>
function ChangingCommand(const AArguments: TArray<string>; const AValues, AChanging: array of string): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := CommandIndex(AArguments, AValues);
  if (mIndex >= Length(AArguments)) or not MatchStr(AArguments[mIndex], AChanging) then
  begin
    Exit;
  end;
  Result := AArguments[mIndex];
  if (mIndex + 1 < Length(AArguments)) and MatchStr(AArguments[mIndex + 1], cHarmless) then
  begin
    Result := '';
  end;
end;

{ TAtlasLocalHistoryVcsCommands }

class function TAtlasLocalHistoryVcsCommands.NameOf(const AExecutable: string;
  const AArguments: TArray<string>): string;
var
  mProgram, mCommand: string;
begin
  mProgram := ProgramOf(AExecutable);
  mCommand := '';
  if mProgram = cGit then
  begin
    mCommand := ChangingCommand(AArguments, cGitValues, cGitChanging);
  end
  else if mProgram = cSvn then
  begin
    mCommand := ChangingCommand(AArguments, cSvnValues, cSvnChanging);
  end;
  Result := '';
  if mCommand <> '' then
  begin
    Result := mProgram + ' ' + mCommand;
  end;
end;

end.
