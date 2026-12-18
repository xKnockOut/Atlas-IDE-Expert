/// <summary>Version der Bibliotheken der Stückliste über git (ISbomRepository).</summary>
/// <remarks>
/// Host-Adapter für die Version der Bibliotheken der Stückliste (#3614): ISbomRepository über git. Das
/// Platform-Feature Sbom kennt nur den Contract; hier laufen die Aufrufe von git (über den Prozessläufer der
/// Versionsverwaltung, mit eigenem Zeitlimit). Erzeugt nur in Shell.* und in Tests.
///
/// Eine Bibliothek zählt nur, wenn ihr Ordner selbst die Wurzel einer Arbeitskopie ist: Liegt sie als Ordner
/// in einem anderen Repository (mitgelieferter Quelltext im eigenen Projekt), wäre dessen Stand falsch. Nicht
/// lesbare Arbeitskopien, fehlendes git und Zeitüberschreitung ergeben "keine Version", nie eine Ausnahme.</remarks>
unit Adapters.Sbom.Repository;

interface

uses
  System.SysUtils,
  Atlas.Common.Sbom.Contract,
  Atlas.VersionControl.Repository.Contract;

type
  TSbomGitRepository = class(TInterfacedObject, ISbomRepository)
  private
    FRunner: IAtlasVcsRunner;
    FGit: string;
    FTimeoutMs: Cardinal;
    /// <summary>Führt git mit AArguments im Ordner AFolder aus; True mit der ersten Zeile der Ausgabe in AText bei
    /// Exit-Code 0.</summary>
    function Run(const AFolder: string; const AArguments: array of string; out AText: string): Boolean;
  public
    /// <summary>AGit: vollständiger Pfad von git; '' = keine Version aus Git. ATimeoutSeconds je Aufruf.</summary>
    constructor Create(const ARunner: IAtlasVcsRunner; const AGit: string; ATimeoutSeconds: Integer);
    /// <summary>Neuer Zugriff als Interface (ohne Leck bei direkter Übergabe). AConfiguredGit ist vcs.git.path;
    /// '' = git aus PATH und bekannten Ordnern.</summary>
    class function New(const ARunner: IAtlasVcsRunner; const AConfiguredGit: string;
      ATimeoutSeconds: Integer): ISbomRepository; static;
    /// <inheritdoc/>
    function StateOf(const AFolder: string; out AState: TSbomRepositoryState): Boolean;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Tools;

const
  cFirstLine = #10;

/// <summary>Pfad ohne Unterschied in Schreibweise, Trennern und letztem Trenner.</summary>
function SamePath(const ALeft, ARight: string): Boolean;
  function Key(const APath: string): string;
  begin
    Result := LowerCase(Trim(APath)).Replace('\', '/');
    while Result.EndsWith('/') do
    begin
      Delete(Result, Length(Result), 1);
    end;
  end;
begin
  Result := Key(ALeft) = Key(ARight);
end;

function FirstLineOf(const AText: string): string;
var
  mEnd: Integer;
begin
  mEnd := Pos(cFirstLine, AText);
  if mEnd = 0 then
  begin
    mEnd := Length(AText) + 1;
  end;
  Result := Trim(Copy(AText, 1, mEnd - 1));
end;

{ TSbomGitRepository }

constructor TSbomGitRepository.Create(const ARunner: IAtlasVcsRunner; const AGit: string; ATimeoutSeconds: Integer);
begin
  inherited Create;
  FRunner := ARunner;
  FGit := AGit;
  FTimeoutMs := Cardinal(ATimeoutSeconds) * 1000;
end;

class function TSbomGitRepository.New(const ARunner: IAtlasVcsRunner; const AConfiguredGit: string;
  ATimeoutSeconds: Integer): ISbomRepository;
var
  mLocation: TAtlasVcsToolLocation;
begin
  if AConfiguredGit = '' then
  begin
    mLocation := TAtlasVcsTools.Where(TAtlasVcsKind.Git);
  end
  else
  begin
    mLocation := TAtlasVcsTools.Probe(TAtlasVcsKind.Git, AConfiguredGit);
  end;
  if mLocation.Source = TAtlasVcsToolSource.ConfiguredMissing then
  begin
    Result := TSbomGitRepository.Create(ARunner, '', ATimeoutSeconds);
  end
  else
  begin
    Result := TSbomGitRepository.Create(ARunner, mLocation.Executable, ATimeoutSeconds);
  end;
end;

function TSbomGitRepository.Run(const AFolder: string; const AArguments: array of string;
  out AText: string): Boolean;
var
  mResult: TAtlasVcsRunResult;
  mArguments: TArray<string>;
  mArgument: string;
begin
  AText := '';
  mArguments := nil;
  for mArgument in AArguments do
  begin
    mArguments := mArguments + [mArgument];
  end;
  mResult := FRunner.Run(FGit, mArguments, AFolder, FTimeoutMs);
  Result := (mResult.Outcome = TAtlasVcsOutcome.Ok) and (mResult.ExitCode = 0);
  if Result then
  begin
    AText := FirstLineOf(TEncoding.UTF8.GetString(mResult.Output));
  end;
end;

function TSbomGitRepository.StateOf(const AFolder: string; out AState: TSbomRepositoryState): Boolean;
var
  mTop, mText: string;
begin
  AState := Default(TSbomRepositoryState);
  Result := False;
  if (FGit = '') or (FRunner = nil) then
  begin
    Exit;
  end;
  // Nur die Wurzel einer eigenen Arbeitskopie: --show-toplevel nennt sie mit "/" auch unter Windows.
  if not Run(AFolder, ['rev-parse', '--show-toplevel'], mTop) or not SamePath(mTop, AFolder) then
  begin
    Exit;
  end;
  if Run(AFolder, ['rev-parse', 'HEAD'], mText) then
  begin
    AState.Commit := mText;
  end;
  if Run(AFolder, ['describe', '--tags', '--exact-match'], mText) then
  begin
    AState.Tag := mText;
  end;
  Result := (AState.Commit <> '') or (AState.Tag <> '');
end;

end.
