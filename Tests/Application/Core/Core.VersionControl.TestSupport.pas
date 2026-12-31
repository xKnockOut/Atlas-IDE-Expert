unit Core.VersionControl.TestSupport;

// Gemeinsame Hilfen der Tests mit echtem git bzw. svn (Adapters.VersionControl.Hotspots.Tests, Adapters.VersionControl.SymbolHistory.Tests,
// Core.Linter.AffectedTests.Tests, Core.Linter.Changes.Tests): Befehl ausführen, git-Repository anlegen und
// temporären Ordner samt schreibgeschützter Dateien wieder entfernen, nach Linter-Läufen auch deren gemerkte Daten.
// Mit ATLAS_TESTS_REQUIRE_SVN=1 (Prüfung auf GitHub) scheitern Tests mit svn, wenn es fehlt, statt leer zu bestehen.

interface

uses
  Atlas.VersionControl.Repository.Contract;

/// <summary>Führt AExecutable mit AArguments in AWorkingDir aus und liefert die Ausgabe ohne Leerraum am Rand;
/// Exception bei Fehler oder Exit-Code ungleich 0.</summary>
function Exec(const ARunner: IAtlasVcsRunner; const AExecutable: string; const AArguments: TArray<string>;
  const AWorkingDir: string): string;
/// <summary>Legt in AFolder ein Git-Repository für den Benutzer AUser an (ohne CRLF-Umwandlung und Signatur).
/// </summary>
procedure InitGit(const ARunner: IAtlasVcsRunner; const AGit, AFolder, AUser: string);
/// <summary>svnadmin neben ASvn; '' ohne ASvn oder ohne die Datei. Ist ATLAS_TESTS_REQUIRE_SVN gesetzt, dann
/// stattdessen eine Exception, damit ein Test ohne svn nicht als bestanden zählt.</summary>
function SvnAdminOf(const ASvn: string): string;
/// <summary>Legt die SVN-Ablage ARepository mit trunk an und checkt trunk nach AWorkingCopy aus; svn läuft in
/// AFolder.</summary>
procedure CreateSvnWorkingCopy(const ARunner: IAtlasVcsRunner; const ASvn, AFolder, ARepository,
  AWorkingCopy: string);
/// <summary>Löscht AFolder samt Inhalt; Fehler beim Löschen werden übergangen.</summary>
procedure RemoveFolder(const AFolder: string);
/// <summary>Lenkt %APPDATA% nach AFolder um und liefert den bisherigen Wert für das Zurücksetzen: Die globale
/// settings.json des Benutzers darf den Linter im Test nicht beeinflussen. Nur unter Windows, sonst ohne Wirkung und
/// ''.</summary>
function RedirectAppData(const AFolder: string): string;
/// <summary>Räumt nach Linter-Läufen in AFolder auf: den Ordner, die Ausgabedatei AOutput daneben und die gemerkten
/// Ordnerdaten (Kodierungsvorgaben, Unit-Listen, bedingte Symbole), deren Saldo der Leckmonitor misst.</summary>
procedure RemoveLinterRun(const AFolder, AOutput: string);
/// <summary>TearDown einer Testklasse mit umgelenktem %APPDATA% (RedirectAppData nach AFolder + '-appdata'): setzt es
/// auf AAppData zurück, räumt wie RemoveLinterRun auf und leert alle drei Felder, damit der Leckmonitor sie nicht
/// zählt.</summary>
procedure EndLinterRun(var AFolder, AOutput, AAppData: string);

implementation

uses
  System.SysUtils,
  System.IOUtils,
  {$IFDEF MSWINDOWS}
  Winapi.Windows,
  Atlas.Text.AppData,
  {$ENDIF}
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Projects.ConditionalSymbols,
  Core.Workspace.Listings;

const
  cRequireSvn = 'ATLAS_TESTS_REQUIRE_SVN';

function Exec(const ARunner: IAtlasVcsRunner; const AExecutable: string; const AArguments: TArray<string>;
  const AWorkingDir: string): string;
var
  mAnswer: TAtlasVcsRunResult;
begin
  mAnswer := ARunner.Run(AExecutable, AArguments, AWorkingDir, 60000);
  if (mAnswer.Outcome <> TAtlasVcsOutcome.Ok) or (mAnswer.ExitCode <> 0) then
  begin
    raise Exception.CreateFmt('%s %s: Exit-Code %d', [ExtractFileName(AExecutable), string.Join(' ', AArguments),
      mAnswer.ExitCode]);
  end;
  Result := Trim(TEncoding.UTF8.GetString(mAnswer.Output));
end;

procedure InitGit(const ARunner: IAtlasVcsRunner; const AGit, AFolder, AUser: string);
begin
  Exec(ARunner, AGit, ['init', '-q'], AFolder);
  Exec(ARunner, AGit, ['config', 'user.name', AUser], AFolder);
  Exec(ARunner, AGit, ['config', 'user.email', 'test@example.org'], AFolder);
  Exec(ARunner, AGit, ['config', 'core.autocrlf', 'false'], AFolder);
  Exec(ARunner, AGit, ['config', 'commit.gpgsign', 'false'], AFolder);
end;

function SvnAdminOf(const ASvn: string): string;
begin
  Result := '';
  if ASvn <> '' then
  begin
    Result := TPath.Combine(ExtractFilePath(ASvn), 'svnadmin' + ExtractFileExt(ASvn));
    if not TFile.Exists(Result) then
    begin
      Result := '';
    end;
  end;
  // Eindeutig: Winapi.Windows kennt GetEnvironmentVariable auch.
  if (Result = '') and (System.SysUtils.GetEnvironmentVariable(cRequireSvn) <> '') then
  begin
    raise Exception.CreateFmt('svn oder svnadmin fehlt, %s verlangt beides', [cRequireSvn]);
  end;
end;

procedure CreateSvnWorkingCopy(const ARunner: IAtlasVcsRunner; const ASvn, AFolder, ARepository,
  AWorkingCopy: string);
var
  mUrl: string;
begin
  Exec(ARunner, SvnAdminOf(ASvn), ['create', ARepository], AFolder);
  mUrl := 'file:///' + StringReplace(ARepository, '\', '/', [rfReplaceAll]);
  if mUrl.StartsWith('file:////') then
  begin
    mUrl := 'file://' + Copy(mUrl, 9, MaxInt);
  end;
  Exec(ARunner, ASvn, ['mkdir', '-q', '-m', 'Ablage', mUrl + '/trunk', '--non-interactive', '--username', 'atlas'],
    AFolder);
  Exec(ARunner, ASvn, ['checkout', '-q', mUrl + '/trunk', AWorkingCopy, '--non-interactive'], AFolder);
end;

procedure RemoveFolder(const AFolder: string);
{$IFDEF MSWINDOWS}
var
  mFileName: string;
{$ENDIF}
begin
  if not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  {$IFDEF MSWINDOWS}
  // git und svn legen schreibgeschützte Dateien an.
  for mFileName in TDirectory.GetFiles(AFolder, '*', TSearchOption.soAllDirectories) do
  begin
    {$WARN SYMBOL_PLATFORM OFF}
    TFile.SetAttributes(mFileName, [TFileAttribute.faNormal]);
    {$WARN SYMBOL_PLATFORM ON}
  end;
  {$ENDIF}
  try
    TDirectory.Delete(AFolder, True);
  except
    on EInOutError do
      ;
    on EOSError do
      ;
  end;
end;

function RedirectAppData(const AFolder: string): string;
begin
  {$IFDEF MSWINDOWS}
  Result := TAppData.Roaming;
  Winapi.Windows.SetEnvironmentVariable('APPDATA', PChar(AFolder));
  {$ELSE}
  Result := '';
  {$ENDIF}
end;

procedure RemoveLinterRun(const AFolder, AOutput: string);
begin
  RemoveFolder(AFolder);
  if TFile.Exists(AOutput) then
  begin
    TFile.Delete(AOutput);
  end;
  TFileEncodingDefaults.Clear;
  TSharedUnitListings.Clear;
  TProjectConditionals.Forget;
end;

procedure EndLinterRun(var AFolder, AOutput, AAppData: string);
begin
  RedirectAppData(AAppData);
  RemoveLinterRun(AFolder, AOutput);
  RemoveFolder(AFolder + '-appdata');
  AFolder := '';
  AOutput := '';
  AAppData := '';
end;

end.
