unit Atlas.Tests.VcsChangesFake;

// Testhilfe: geänderte Dateien und Zeilen ohne git oder svn. Merkt sich, wie Load gerufen wurde, und liefert die im Test
// gesetzten Dateien und Zeilen; mit ASvn = True verhält sie sich wie SVN (Basis BASE, kein Abzweig).

interface

uses
  Atlas.Common.History.ChangedFiles,
  Core.VersionControlChanges;

type
  TVcsChangesFake = class(TVcsChanges)
  private
    FSvn: Boolean;
  public
    LoadedRef: string;
    LoadedMergeBase: Boolean;
    LoadedDefaultBase: Boolean;
    LoadedUncommitted: Boolean;
    LoadedLines: Boolean;
    BeforeDays: Integer;
    BeforeNow: TDateTime;
    /// <summary>Antwort von BaseIsHead.</summary>
    AtHead: Boolean;
    /// <summary>Änderungen wie von Git (ASvn = False) bzw. SVN.</summary>
    constructor Create(ASvn: Boolean);
    /// <summary>Setzt Wurzel, geänderte Dateien (volle Pfade) und geänderte Zeilen.</summary>
    procedure SetChanges(const ARepoRoot: string; const AFiles: TArray<string>; const ALines: TArray<TChangedLines>);
    /// <inheritdoc/>
    procedure Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted, AWithLines: Boolean);
      override;
    /// <inheritdoc/>
    function Name: string; override;
    /// <inheritdoc/>
    function HeadRef: string; override;
    /// <inheritdoc/>
    function HasMergeBase: Boolean; override;
    /// <inheritdoc/>
    function BaseIsHead: Boolean; override;
    /// <inheritdoc/>
    function RefBefore(ADays: Integer; ANow: TDateTime): string; override;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

/// <summary>Zugriff ohne git und svn: Load der Testhilfe startet nichts.</summary>
function NoAccess: TCoreVcsAccess;
begin
  Result := Default(TCoreVcsAccess);
  Result.Open :=
    function(const AWorkingCopy: TAtlasVcsWorkingCopy; const ARunner: IAtlasVcsRunner; const AExecutable: string;
      ATimeoutMs: Cardinal): IAtlasVersionControl
    begin
      Result := nil;
    end;
end;

constructor TVcsChangesFake.Create(ASvn: Boolean);
begin
  inherited Create(NoAccess, '', Default(TAtlasVcsWorkingCopy), '', 0);
  FSvn := ASvn;
end;

procedure TVcsChangesFake.SetChanges(const ARepoRoot: string; const AFiles: TArray<string>;
  const ALines: TArray<TChangedLines>);
begin
  FRepoRoot := ARepoRoot;
  FFiles := AFiles;
  FLines := ALines;
end;

procedure TVcsChangesFake.Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted,
  AWithLines: Boolean);
begin
  LoadedRef := ARef;
  LoadedMergeBase := AMergeBase;
  LoadedDefaultBase := ADefaultBase;
  LoadedUncommitted := AIncludeUncommitted;
  LoadedLines := AWithLines;
end;

function TVcsChangesFake.Name: string;
begin
  Result := 'Git';
  if FSvn then
  begin
    Result := 'SVN';
  end;
end;

function TVcsChangesFake.HeadRef: string;
begin
  Result := 'HEAD';
  if FSvn then
  begin
    Result := 'BASE';
  end;
end;

function TVcsChangesFake.HasMergeBase: Boolean;
begin
  Result := not FSvn;
end;

function TVcsChangesFake.BaseIsHead: Boolean;
begin
  Result := AtHead;
end;

function TVcsChangesFake.RefBefore(ADays: Integer; ANow: TDateTime): string;
begin
  BeforeDays := ADays;
  BeforeNow := ANow;
  Result := 'vor' + IntToStr(ADays);
end;

end.
