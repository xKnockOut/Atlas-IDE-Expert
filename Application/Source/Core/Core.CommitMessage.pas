/// <summary>Vorschlag einer Commit-Nachricht aus den Änderungen seit dem letzten Commit (#2587).</summary>
/// <remarks>
/// Host-Rolle Core: Vorschlag einer Commit-Nachricht (#2587) für suggest_commit_message. Holt die nicht
/// übertragenen Änderungen über TVcsChanges (Git oder SVN nach vcs.provider): bei Git Index, Arbeitsverzeichnis und
/// neue Dateien gegenüber HEAD, bei SVN gegenüber BASE samt unversionierter Dateien. Je geänderter Datei liest es
/// den Text auf der Platte und den Stand davor (git show bzw. svn cat); den Text baut
/// Atlas.Common.CommitMessage.Text, für Git und SVN gleich. Gelöschte Dateien zählen nicht.</remarks>
unit Core.CommitMessage;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.CommitMessage.Symbols,
  Core.VersionControlChanges;

type
  /// <summary>Vorschlag einer Commit-Nachricht über git bzw. svn.</summary>
  TCoreCommitMessage = class
  public const
    /// <summary>Verglichener Stand bei Git; SVN vergleicht ohne eigene Basis immer mit BASE.</summary>
    cHeadRef = 'HEAD';
  public
    /// <summary>Geänderte Dateien aus AChanges (nach Load), die für die Nachricht zählen, mit dem Text auf der
    /// Platte und dem Stand davor; unlesbare Dateien fehlen.</summary>
    class function Files(AChanges: TVcsChanges): TArray<TCommitFile>; static;
    /// <summary>Nachricht mit dem Titel ATitle zu allen nicht übertragenen Änderungen der Arbeitskopie zu
    /// AWorkingDir; EVcsChanges ohne Arbeitskopie.</summary>
    class function Suggest(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir, ATitle: string): string; static;
  end;

implementation

uses
  Atlas.Common.CommitMessage.Text,
  Core.Bootstrap;

{ TCoreCommitMessage }

class function TCoreCommitMessage.Files(AChanges: TVcsChanges): TArray<TCommitFile>;
var
  mFile, mNew, mOld: string;
begin
  Result := nil;
  for mFile in AChanges.Files do
  begin
    // Andere Dateien (Doku, Ressourcen) trügen nichts bei: nicht lesen.
    if not TCommitMessage.Concerns(mFile) or not TCoreBootstrap.ReadSourceText(mFile, mNew) then
    begin
      Continue;
    end;
    if AChanges.BaseText(mFile, mOld) then
    begin
      Result := Result + [TCommitFile.Changed(mFile, mOld, mNew)];
    end
    else
    begin
      Result := Result + [TCommitFile.Added(mFile, mNew)];
    end;
  end;
end;

class function TCoreCommitMessage.Suggest(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AWorkingDir, ATitle: string): string;
var
  mChanges: TVcsChanges;
begin
  mChanges := TVcsChanges.Detect(AAccess, AWorkingDir, ASettings.VcsProvider, ASettings.VcsGitPath,
    ASettings.VcsSvnPath, ASettings.VcsTimeoutSeconds);
  try
    // Wie die Tests beim Speichern (#1775): gegenüber dem letzten Commit, nicht Übertragenes und neue Dateien
    // eingeschlossen; die geänderten Zeilen bestimmt TCommitSymbols aus beiden Ständen.
    mChanges.Load(cHeadRef, True, True, True, False);
    Result := TCommitMessage.Build(ATitle, Files(mChanges));
  finally
    mChanges.Free;
  end;
end;

end.
