unit Atlas.Tests.VcsChangesFake;

// Testhilfe: geänderte Dateien und Zeilen ohne git oder svn. Merkt sich, wie Load gerufen wurde, und liefert die im
// Test gesetzten Dateien, Zeilen und Basistexte; mit ASvn = True verhält sie sich wie SVN (Basis BASE, kein Abzweig).

interface

uses
  Atlas.Common.CommitMessage.Progress,
  Atlas.Common.History.ChangedFiles,
  Core.VersionControlChanges;

type
  TVcsChangesFake = class(TVcsChanges)
  private
    FSvn: Boolean;
    FBaseFiles: TArray<string>;
    FBaseTexts: TArray<string>;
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
    /// <summary>Gibt es noch keinen Commit (WorkingRef)?</summary>
    Unborn: Boolean;
    /// <summary>Zweige, die es gibt ("origin/main", "main"); die Suche nimmt den ersten aus den gefragten.</summary>
    Branches: TArray<string>;
    /// <summary>Scheitert git bzw. svn beim Lesen der Basistexte (BaseTexts)?</summary>
    Unreadable: Boolean;
    /// <summary>Änderungen wie von Git (ASvn = False) bzw. SVN.</summary>
    constructor Create(ASvn: Boolean);
    /// <summary>Setzt Wurzel, geänderte Dateien (volle Pfade) und geänderte Zeilen.</summary>
    procedure SetChanges(const ARepoRoot: string; const AFiles: TArray<string>; const ALines: TArray<TChangedLines>);
    /// <summary>Nimmt die Änderung AKind an AFileName (voller Pfad) auf; AOldFileName nur bei Moved (#2585).
    /// </summary>
    procedure AddFile(AKind: TChangedFileKind; const AFileName: string; const AOldFileName: string = '');
    /// <summary>Text von AFileName im verglichenen Stand (BaseText).</summary>
    procedure AddBase(const AFileName, AText: string);
    /// <inheritdoc/>
    procedure Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted, AWithLines: Boolean);
      override;
    /// <inheritdoc/>
    function Name: string; override;
    /// <inheritdoc/>
    function HeadRef: string; override;
    /// <inheritdoc/>
    function WorkingRef: string; override;
    /// <inheritdoc/>
    function HasMergeBase: Boolean; override;
    /// <inheritdoc/>
    function BaseIsHead: Boolean; override;
    /// <inheritdoc/>
    function ExistingBranch(const ANames: TArray<string>): string; override;
    /// <inheritdoc/>
    function RefBefore(ADays: Integer; ANow: TDateTime): string; override;
    /// <inheritdoc/>
    function BaseText(const AFileName: string; out AText: string): Boolean; override;
    /// <inheritdoc/>
    function BaseTexts(const AFileNames: TArray<string>; const AStep: TCommitStep = nil): TArray<TVcsBaseText>;
      override;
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

procedure TVcsChangesFake.AddFile(AKind: TChangedFileKind; const AFileName, AOldFileName: string);
begin
  FItems := FItems + [TChangedFile.Create(AFileName, AKind)];
  FItems[High(FItems)].OldPath := AOldFileName;
  if AKind <> TChangedFileKind.Removed then
  begin
    FFiles := FFiles + [AFileName];
  end;
end;

procedure TVcsChangesFake.AddBase(const AFileName, AText: string);
begin
  FBaseFiles := FBaseFiles + [AFileName];
  FBaseTexts := FBaseTexts + [AText];
end;

function TVcsChangesFake.BaseText(const AFileName: string; out AText: string): Boolean;
var
  mIndex: Integer;
begin
  AText := '';
  for mIndex := 0 to High(FBaseFiles) do
  begin
    if SameFileName(FBaseFiles[mIndex], AFileName) then
    begin
      AText := FBaseTexts[mIndex];
      Exit(True);
    end;
  end;
  Result := False;
end;

function TVcsChangesFake.BaseTexts(const AFileNames: TArray<string>;
  const AStep: TCommitStep): TArray<TVcsBaseText>;
var
  mIndex: Integer;
begin
  if Unreadable then
  begin
    raise EVcsChanges.Create('Zeitlimit');
  end;
  Result := nil;
  SetLength(Result, Length(AFileNames));
  for mIndex := 0 to High(AFileNames) do
  begin
    Result[mIndex].Found := BaseText(AFileNames[mIndex], Result[mIndex].Text);
  end;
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

function TVcsChangesFake.WorkingRef: string;
begin
  Result := HeadRef;
  if Unborn then
  begin
    Result := TGitChanges.cEmptyTree;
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

function TVcsChangesFake.ExistingBranch(const ANames: TArray<string>): string;
var
  mName, mBranch: string;
begin
  Result := '';
  for mName in ANames do
  begin
    for mBranch in Branches do
    begin
      if (Result = '') and ((mBranch = mName) or (mBranch = 'origin/' + mName)) then
      begin
        Result := mBranch;
      end;
    end;
  end;
end;

function TVcsChangesFake.RefBefore(ADays: Integer; ANow: TDateTime): string;
begin
  BeforeDays := ADays;
  BeforeNow := ANow;
  Result := 'vor' + IntToStr(ADays);
end;

end.
