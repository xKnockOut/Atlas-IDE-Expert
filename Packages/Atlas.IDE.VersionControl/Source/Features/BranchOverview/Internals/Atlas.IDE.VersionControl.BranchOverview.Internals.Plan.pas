/// <summary>Entscheidungen der Branch-Übersicht (#2586): Lesen, Reihenfolge, Hauptbranch, Filter, Auswahl und Auftrag
/// zum Löschen, Umschalten und Ausführen der Schritte.</summary>
/// <remarks>Reine Funktionen über den Daten; nur Read, Measure, Switch, Run und Delete sprechen mit der
/// Versionsverwaltung.</remarks>
unit Atlas.IDE.VersionControl.BranchOverview.Internals.Plan;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.IDE.VersionControl.BranchOverview.Contract;

type
  /// <summary>Rechnung hinter IAtlasBranchOverviewPlan; die Einzelheiten stehen dort.</summary>
  TAtlasBranchOverviewPlan = class
  public
    /// <summary>Liest die Branches ohne Abstände.</summary>
    class function Read(const AVcs: IAtlasVersionControl; const AOptions: TAtlasVcsSvnBranchOptions;
      const AConfigured, ABase: string): TAtlasBranchOverviewData; static;
    /// <summary>Misst den Branch AIndex gegen die Basis.</summary>
    class function Measure(const AVcs: IAtlasVersionControl; const AOptions: TAtlasVcsSvnBranchOptions;
      const AData: TAtlasBranchOverviewData; AIndex: Integer): TAtlasVcsBranchStatus; static;
    /// <summary>Schaltet auf ABranch um.</summary>
    class function Switch(const AVcs: IAtlasVersionControl; const AOptions: TAtlasVcsSvnBranchOptions;
      const ABranch: TAtlasVcsBranchStatus): TAtlasVcsOutcome; static;
    /// <summary>Reihenfolge der Anzeige: aktueller Branch, lokale, entfernte, je nach dem letzten Commit, der neueste
    /// zuerst.</summary>
    class function Arranged(const ABranches: TArray<TAtlasVcsBranchStatus>): TArray<TAtlasVcsBranchStatus>; static;
    /// <summary>Hauptbranch unter ABranches: AConfigured (Projekt), sonst der übliche Name; Git nimmt ersatzweise den
    /// entfernten Branch gleichen Namens. Ohne AConfigured und ohne üblichen Namen der Standardbranch des Servers.
    /// '' ohne Treffer; SVN immer ein Pfad.</summary>
    class function MainOf(AKind: TAtlasVcsKind; const AConfigured: string;
      const ABranches: TArray<TAtlasVcsBranchStatus>): string; static;
    /// <summary>Auswahl „Basis“.</summary>
    class function Bases(const AData: TAtlasBranchOverviewData): TArray<string>; static;
    /// <summary>Gezeigte Branches nach Filter und Suche.</summary>
    class function Shown(const AData: TAtlasBranchOverviewData; AFilter: TAtlasBranchFilter;
      const ASearch: string): TArray<Integer>; static;
    /// <summary>Rolle jedes Branchs.</summary>
    class function Roles(const AData: TAtlasBranchOverviewData): TArray<TAtlasBranchRole>; static;
    /// <summary>Zahlen der Statuszeile.</summary>
    class function Counts(const AData: TAtlasBranchOverviewData): TAtlasBranchCounts; static;
    /// <summary>Sperre des Branchs AIndex bei gesetzten Haken.</summary>
    class function Block(const AData: TAtlasBranchOverviewData; AIndex: Integer): TAtlasVcsCleanupBlock; static;
    /// <summary>Alle löschbaren Branches ohne die langlebigen.</summary>
    class function Merged(const AData: TAtlasBranchOverviewData): TArray<Integer>; static;
    /// <summary>Löschbare aus der Auswahl samt den entfernten gleichen Namens.</summary>
    class function Selected(const AData: TAtlasBranchOverviewData;
      const ASelected: TArray<Integer>): TArray<Integer>; static;
    /// <summary>Wie viele erst ein Haken löscht.</summary>
    class function Choice(const AData: TAtlasBranchOverviewData;
      const AIndexes: TArray<Integer>): TAtlasBranchDeleteChoice; static;
    /// <summary>Auftrag für TAtlasVcsBranchCleanup.</summary>
    class function Request(const AData: TAtlasBranchOverviewData; const AIndexes: TArray<Integer>;
      const AOptions: TAtlasBranchDeleteOptions): TAtlasVcsCleanupRequest; static;
    /// <summary>Lässt sich auf den Branch AIndex umschalten?</summary>
    class function CanSwitch(const AData: TAtlasBranchOverviewData; AIndex: Integer): Boolean; static;
    /// <summary>Abschnitt der Wiederherstellungsliste.</summary>
    class function RestoreText(const ARequest: TAtlasVcsCleanupRequest; const ARoot: string;
      AWhen: TDateTime): string; static;
    /// <summary>Führt die Schritte nacheinander aus.</summary>
    class function Run(const ABranching: IAtlasVcsBranching;
      const ASteps: TArray<TAtlasVcsBranchStep>): TAtlasBranchDeleteRun; static;
    /// <summary>Liest den Stand neu und löscht, was sich nicht geändert hat.</summary>
    class function Delete(const AVcs: IAtlasVersionControl; const AOptions: TAtlasVcsSvnBranchOptions;
      const ARequest: TAtlasVcsCleanupRequest; const ASave: TAtlasBranchRestoreSave): TAtlasBranchDeleteRun; static;
  end;

implementation

uses
  System.StrUtils,
  System.SysUtils,
  Atlas.VersionControl.Repository.BranchCleanup,
  Atlas.VersionControl.Repository.BranchNames,
  Atlas.VersionControl.Repository.WorkingCopies;

const
  /// <summary>Ergebnisse, nach denen auch jeder weitere Schritt scheitern würde.</summary>
  cStops = [TAtlasVcsOutcome.LoginNeeded, TAtlasVcsOutcome.ToolMissing, TAtlasVcsOutcome.TimedOut,
    TAtlasVcsOutcome.Cancelled];
  /// <summary>Übliche Namen langlebiger Branches; „Gemergte löschen“ lässt sie stehen, auch wenn der Hauptbranch
  /// des Projekts anders heißt.</summary>
  cLongLived: array [0 .. 3] of string = ('main', 'master', 'develop', 'trunk');
  /// <summary>Üblicher Name des Servers, von dem geklont wurde.</summary>
  cOrigin = 'origin';

/// <summary>Rang der Anzeige: aktueller Branch, lokale, entfernte. SVN kennt nur Branches auf dem Server.</summary>
function RankOf(const ABranch: TAtlasVcsBranchStatus): Integer;
begin
  Result := 1;
  if ABranch.Current then
  begin
    Result := 0;
  end
  else if ABranch.Remote then
  begin
    Result := 2;
  end;
end;

/// <summary>Steht ALeft vor ARight? Der neueste zuerst, bei gleicher Zeit nach Name.</summary>
function Before(const ALeft, ARight: TAtlasVcsBranchStatus): Boolean;
begin
  if RankOf(ALeft) <> RankOf(ARight) then
  begin
    Result := RankOf(ALeft) < RankOf(ARight);
  end
  else if ALeft.TipDate <> ARight.TipDate then
  begin
    Result := ALeft.TipDate > ARight.TipDate;
  end
  else
  begin
    Result := CompareText(ALeft.Name, ARight.Name) < 0;
  end;
end;

/// <summary>Ist ABranch auf Dauer angelegt: nach seinem Namen oder als Standardbranch des Servers?</summary>
function IsLongLived(const ABranch: TAtlasVcsBranchStatus): Boolean;
begin
  Result := ABranch.ServerDefault or (IndexText(ABranch.LocalName, cLongLived) >= 0);
end;

/// <summary>Letztes Stück des Pfads APath ("branches/release-2" gibt "release-2").</summary>
function LastSegment(const APath: string): string;
begin
  Result := APath;
  while Pos('/', Result) > 0 do
  begin
    Delete(Result, 1, Pos('/', Result));
  end;
end;

/// <summary>Name von ABranch in der Auswahl „Basis“: Git wie in der Liste, SVN als Pfad mit "^/".</summary>
function BaseNameOf(const AData: TAtlasBranchOverviewData; const ABranch: TAtlasVcsBranchStatus): string;
begin
  Result := ABranch.Name;
  if AData.Kind = TAtlasVcsKind.Svn then
  begin
    Result := '^/' + AData.SvnFolder + '/' + ABranch.Name;
  end;
end;

/// <summary>Enthält ATexts den Text AText?</summary>
function HasText(const ATexts: TArray<string>; const AText: string): Boolean;
var
  mText: string;
begin
  for mText in ATexts do
  begin
    if mText = AText then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Auftrag ohne Branches; so sind Hauptbranch und Basis geschützt.</summary>
function EmptyRequest(const AData: TAtlasBranchOverviewData; const AOptions: TAtlasBranchDeleteOptions)
  : TAtlasVcsCleanupRequest;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasVcsCleanupRequest);
  Result.Kind := AData.Kind;
  Result.Main := AData.Main;
  Result.Base := AData.Base;
  Result.IncludeRemote := AOptions.IncludeRemote;
  Result.ConfirmEquivalent := AOptions.Force;
  Result.SvnFolder := AData.SvnFolder;
  Result.Message := AOptions.Message;
  if AData.Kind = TAtlasVcsKind.Svn then
  begin
    Result.Main := LastSegment(AData.Main);
    Exit;
  end;
  for mIndex := 0 to High(AData.Branches) do
  begin
    if AData.Branches[mIndex].Name = AData.Main then
    begin
      Result.Main := AData.Branches[mIndex].LocalName;
    end;
    if AData.Branches[mIndex].Name = AData.Base then
    begin
      Result.BaseLocal := AData.Branches[mIndex].LocalName;
    end;
  end;
end;

/// <summary>Voller Ref des Branchs AName ("main", "origin/main") aus ABranches; AName ohne Treffer.</summary>
function RefNamed(const ABranches: TArray<TAtlasVcsBranchStatus>; const AName: string): string;
var
  mBranch: TAtlasVcsBranchStatus;
begin
  for mBranch in ABranches do
  begin
    if mBranch.Name = AName then
    begin
      Exit(TAtlasVcsBranchCleanup.RefOf(mBranch));
    end;
  end;
  Result := AName;
end;

/// <summary>Basis von AData für MeasureBranch: Git als voller Ref, SVN als Pfad.</summary>
function BaseArgument(const AData: TAtlasBranchOverviewData): string;
begin
  Result := AData.Base;
  if AData.Kind = TAtlasVcsKind.Git then
  begin
    Result := RefNamed(AData.Branches, AData.Base);
  end;
end;

/// <summary>Liest die Branches am Ort AFolder; SVN mit den Ordnern der Externals, die auf einem stehen.</summary>
function ListedBranches(const AVcs: IAtlasVersionControl; const AOverview: IAtlasVcsBranchOverview;
  const AOptions: TAtlasVcsSvnBranchOptions; const AFolder: string;
  out ABranches: TArray<TAtlasVcsBranchStatus>): TAtlasVcsOutcome;
begin
  Result := AOverview.ListBranches(AOptions, ABranches);
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    ABranches := nil;
  end
  else if AVcs.Kind = TAtlasVcsKind.Svn then
  begin
    TAtlasVcsWorkingCopies.MarkBranches(ABranches, AFolder, TAtlasVcsWorkingCopies.Collect(AVcs).Rows);
  end;
end;

/// <summary>Basen, gegen die ABranch vor dem Löschen gemessen wird; in einer muss er enthalten sein. Für einen
/// entfernten Branch die Basis auf jedem Remote, zuerst auf demselben: Der lokale Hauptbranch kann Commits enthalten,
/// die kein Server hat. Ohne Basis auf einem Server leer.</summary>
function DeleteBases(const AFresh: TArray<TAtlasVcsBranchStatus>; const ARequest: TAtlasVcsCleanupRequest;
  const ABranch: TAtlasVcsBranchStatus): TArray<string>;
var
  mBranch: TAtlasVcsBranchStatus;
begin
  Result := nil;
  if (ARequest.Kind <> TAtlasVcsKind.Git) or not ABranch.Remote then
  begin
    Result := [RefNamed(AFresh, ARequest.Base)];
    Exit;
  end;
  for mBranch in AFresh do
  begin
    if not mBranch.Remote or not SameText(mBranch.LocalName, ARequest.BaseLocal) then
    begin
      Continue;
    end;
    if mBranch.RemoteName = ABranch.RemoteName then
    begin
      Result := TArray<string>.Create(TAtlasVcsBranchCleanup.RefOf(mBranch)) + Result;
    end
    else
    begin
      Result := Result + [TAtlasVcsBranchCleanup.RefOf(mBranch)];
    end;
  end;
end;

/// <summary>Misst ABranch gegen jede Basis aus ABases, bis er in einer enthalten ist, und behält den besten Stand;
/// ohne Basis Unknown.</summary>
procedure MeasureNow(const AOverview: IAtlasVcsBranchOverview; const AOptions: TAtlasVcsSvnBranchOptions;
  const ABases: TArray<string>; var ABranch: TAtlasVcsBranchStatus);
var
  mBase: string;
  mTry: TAtlasVcsBranchStatus;
begin
  ABranch.State := TAtlasVcsBranchMergeState.Unknown;
  for mBase in ABases do
  begin
    mTry := ABranch;
    AOverview.MeasureBranch(mBase, AOptions, mTry);
    if (ABranch.State = TAtlasVcsBranchMergeState.Unknown) or
      (mTry.State in [TAtlasVcsBranchMergeState.Contained, TAtlasVcsBranchMergeState.Equivalent]) then
    begin
      ABranch := mTry;
    end;
    if ABranch.State = TAtlasVcsBranchMergeState.Contained then
    begin
      Break;
    end;
  end;
end;

/// <summary>Stand des Branchs ABranch aus AFresh (gleicher Name, lokal bzw. entfernt); False, wenn es ihn nicht mehr
/// gibt oder seine Spitze eine andere ist.</summary>
function SameTip(const AFresh: TArray<TAtlasVcsBranchStatus>; const ABranch: TAtlasVcsBranchStatus;
  out AFound: TAtlasVcsBranchStatus): Boolean;
var
  mBranch: TAtlasVcsBranchStatus;
begin
  AFound := Default(TAtlasVcsBranchStatus);
  Result := False;
  for mBranch in AFresh do
  begin
    if (mBranch.Name = ABranch.Name) and (mBranch.Remote = ABranch.Remote) then
    begin
      AFound := mBranch;
      Result := mBranch.Tip = ABranch.Tip;
    end;
  end;
end;

/// <summary>Auftrag mit den Branches aus ARequest, die nach dem Stand AFresh und neuem Messen noch löschbar sind;
/// AChanged nennt die übrigen.</summary>
function Rechecked(const AOverview: IAtlasVcsBranchOverview; const AOptions: TAtlasVcsSvnBranchOptions;
  const ARequest: TAtlasVcsCleanupRequest; const AFresh: TArray<TAtlasVcsBranchStatus>;
  out AChanged: TArray<string>): TAtlasVcsCleanupRequest;
var
  mBranch, mFound: TAtlasVcsBranchStatus;
  mSame: Boolean;
begin
  AChanged := nil;
  Result := ARequest;
  Result.Branches := nil;
  for mBranch in ARequest.Branches do
  begin
    if TAtlasVcsBranchCleanup.Block(mBranch, ARequest) <> TAtlasVcsCleanupBlock.None then
    begin
      // Ohne den passenden Haken stand er auch nicht in der Vorschau.
      Continue;
    end;
    mSame := SameTip(AFresh, mBranch, mFound);
    if mSame then
    begin
      MeasureNow(AOverview, AOptions, DeleteBases(AFresh, ARequest, mFound), mFound);
    end;
    if mSame and (TAtlasVcsBranchCleanup.Block(mFound, ARequest) = TAtlasVcsCleanupBlock.None) then
    begin
      Result.Branches := Result.Branches + [mFound];
    end
    else
    begin
      AChanged := AChanged + [mBranch.Name];
    end;
  end;
end;

/// <summary>Alle Haken gesetzt.</summary>
function FullOptions: TAtlasBranchDeleteOptions;
begin
  Result := Default(TAtlasBranchDeleteOptions);
  Result.IncludeRemote := True;
  Result.Force := True;
end;

/// <summary>Trifft ASearch (Kleinbuchstaben) Name, Autor oder Issue des Branchs AIndex?</summary>
function Matches(const AData: TAtlasBranchOverviewData; AIndex: Integer; const ASearch: string): Boolean;
var
  mText: string;
begin
  mText := AData.Branches[AIndex].Name + #10 + AData.Branches[AIndex].Author + #10 + AData.IssueOf(AIndex).Key + #10 +
    AData.IssueOf(AIndex).Title;
  Result := (ASearch = '') or (Pos(ASearch, AnsiLowerCase(mText)) > 0);
end;

/// <summary>Rolle von ABranch; ARequest ist der Auftrag mit allen Haken (einmal je Durchlauf gebaut).</summary>
function RoleWith(const ABranch: TAtlasVcsBranchStatus; const ARequest: TAtlasVcsCleanupRequest): TAtlasBranchRole;
var
  mBranch: TAtlasVcsBranchStatus;
  mRequest: TAtlasVcsCleanupRequest;
begin
  Result := TAtlasBranchRole.Branch;
  mBranch := ABranch;
  // Sonst meldet Block für den Branch der Arbeitskopie Current statt Main.
  mBranch.Current := False;
  if TAtlasVcsBranchCleanup.Block(mBranch, ARequest) <> TAtlasVcsCleanupBlock.Main then
  begin
    Exit;
  end;
  mRequest := ARequest;
  mRequest.Base := '';
  mRequest.BaseLocal := '';
  Result := TAtlasBranchRole.Base;
  if TAtlasVcsBranchCleanup.Block(mBranch, mRequest) = TAtlasVcsCleanupBlock.Main then
  begin
    Result := TAtlasBranchRole.Main;
  end;
end;

/// <summary>Gilt ABranch als gemergt? Hauptbranch und Basis nicht.</summary>
function IsMerged(const ABranch: TAtlasVcsBranchStatus; const ARequest: TAtlasVcsCleanupRequest): Boolean;
begin
  Result := (ABranch.State in [TAtlasVcsBranchMergeState.Contained, TAtlasVcsBranchMergeState.Equivalent]) and
    (RoleWith(ABranch, ARequest) = TAtlasBranchRole.Branch);
end;

/// <summary>Branches, die mit allen Haken löschbar sind, auch unbenutzte.</summary>
function DeletableOf(const AData: TAtlasBranchOverviewData): TArray<Integer>;
var
  mIndex: Integer;
  mRequest: TAtlasVcsCleanupRequest;
begin
  Result := nil;
  mRequest := EmptyRequest(AData, FullOptions);
  for mIndex := 0 to High(AData.Branches) do
  begin
    if TAtlasVcsBranchCleanup.Block(AData.Branches[mIndex], mRequest) = TAtlasVcsCleanupBlock.None then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

/// <summary>Löscht AStep auf dem Server den Branch eines lokalen, dessen Löschen in AFailed gescheitert ist?</summary>
function RemoteOfFailed(const AStep: TAtlasVcsBranchStep; const AFailed: TArray<TAtlasVcsBranchStep>): Boolean;
var
  mFailed: TAtlasVcsBranchStep;
begin
  Result := False;
  if (Length(AStep.Arguments) = 0) or (AStep.Arguments[0] <> 'push') then
  begin
    Exit;
  end;
  for mFailed in AFailed do
  begin
    Result := Result or ((mFailed.Arguments[0] = 'branch') and
      (AStep.Arguments[High(AStep.Arguments)] = 'refs/heads/' + mFailed.Arguments[High(mFailed.Arguments)]));
  end;
end;

/// <summary>Branch AName in ABranches, sonst der erste entfernte dieses Namens; '' ohne.</summary>
function Named(const ABranches: TArray<TAtlasVcsBranchStatus>; const AName: string): string;
var
  mBranch: TAtlasVcsBranchStatus;
begin
  Result := '';
  for mBranch in ABranches do
  begin
    if mBranch.Name = AName then
    begin
      Exit(AName);
    end;
    if (Result = '') and mBranch.Remote and (mBranch.LocalName = AName) then
    begin
      Result := mBranch.Name;
    end;
  end;
end;

/// <summary>Standardbranch des Servers in ABranches, zuerst der von origin: der lokale gleichen Namens, sonst der
/// entfernte; '' ohne.</summary>
function ServerMain(const ABranches: TArray<TAtlasVcsBranchStatus>): string;
var
  mBranch: TAtlasVcsBranchStatus;
  mLocalName: string;
begin
  Result := '';
  mLocalName := '';
  for mBranch in ABranches do
  begin
    if mBranch.Remote and mBranch.ServerDefault and ((Result = '') or (mBranch.RemoteName = cOrigin)) then
    begin
      Result := mBranch.Name;
      mLocalName := mBranch.LocalName;
    end;
  end;
  for mBranch in ABranches do
  begin
    if not mBranch.Remote and (mBranch.LocalName = mLocalName) then
    begin
      Result := mBranch.Name;
    end;
  end;
end;

{ TAtlasBranchOverviewPlan }

class function TAtlasBranchOverviewPlan.Read(const AVcs: IAtlasVersionControl;
  const AOptions: TAtlasVcsSvnBranchOptions; const AConfigured, ABase: string): TAtlasBranchOverviewData;
var
  mOverview: IAtlasVcsBranchOverview;
begin
  Result := Default(TAtlasBranchOverviewData);
  Result.Outcome := TAtlasVcsOutcome.NoWorkingCopy;
  if not Supports(AVcs, IAtlasVcsBranchOverview, mOverview) then
  begin
    Exit;
  end;
  Result.Kind := AVcs.Kind;
  Result.Root := AVcs.WorkingCopy.Root;
  Result.Outcome := mOverview.BranchesFolder(AOptions, Result.SvnFolder);
  if Result.Outcome = TAtlasVcsOutcome.Ok then
  begin
    Result.Outcome := ListedBranches(AVcs, mOverview, AOptions, Result.SvnFolder, Result.Branches);
  end;
  if Result.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  Result.Branches := Arranged(Result.Branches);
  Result.Main := MainOf(Result.Kind, AConfigured, Result.Branches);
  Result.Base := Result.Main;
  if HasText(Bases(Result), ABase) then
  begin
    Result.Base := ABase;
  end;
end;

class function TAtlasBranchOverviewPlan.Measure(const AVcs: IAtlasVersionControl;
  const AOptions: TAtlasVcsSvnBranchOptions; const AData: TAtlasBranchOverviewData;
  AIndex: Integer): TAtlasVcsBranchStatus;
var
  mOverview: IAtlasVcsBranchOverview;
begin
  Result := AData.Branches[AIndex];
  Result.Ahead := -1;
  Result.Behind := -1;
  Result.State := TAtlasVcsBranchMergeState.Unknown;
  if Supports(AVcs, IAtlasVcsBranchOverview, mOverview) then
  begin
    mOverview.MeasureBranch(BaseArgument(AData), AOptions, Result);
  end;
end;

class function TAtlasBranchOverviewPlan.Switch(const AVcs: IAtlasVersionControl;
  const AOptions: TAtlasVcsSvnBranchOptions; const ABranch: TAtlasVcsBranchStatus): TAtlasVcsOutcome;
var
  mBranching: IAtlasVcsBranching;
  mLocal: Boolean;
begin
  Result := TAtlasVcsOutcome.NoWorkingCopy;
  if not Supports(AVcs, IAtlasVcsBranching, mBranching) then
  begin
    Exit;
  end;
  mLocal := True;
  Result := TAtlasVcsOutcome.Ok;
  if (AVcs.Kind = TAtlasVcsKind.Git) and ABranch.Remote then
  begin
    Result := mBranching.BranchExists(ABranch.LocalName, mLocal);
  end;
  if (Result = TAtlasVcsOutcome.Ok) and mLocal then
  begin
    Result := mBranching.SwitchBranch(ABranch.LocalName, AOptions);
  end
  else if Result = TAtlasVcsOutcome.Ok then
  begin
    // Der Name allein ist mehrdeutig, sobald ihn zwei Remotes haben. Auschecken kann lange dauern.
    Result := mBranching.RunStep(TAtlasVcsBranchStep.Make(['checkout', '--quiet', '--track', '-b', ABranch.LocalName,
      TAtlasVcsBranchCleanup.RefOf(ABranch), '--'], False, False, True));
  end;
end;

class function TAtlasBranchOverviewPlan.Arranged(const ABranches: TArray<TAtlasVcsBranchStatus>)
  : TArray<TAtlasVcsBranchStatus>;
var
  mIndex, mPlace: Integer;
  mBranch: TAtlasVcsBranchStatus;
begin
  Result := Copy(ABranches);
  for mIndex := 1 to High(Result) do
  begin
    mBranch := Result[mIndex];
    mPlace := mIndex;
    while (mPlace > 0) and Before(mBranch, Result[mPlace - 1]) do
    begin
      Result[mPlace] := Result[mPlace - 1];
      Dec(mPlace);
    end;
    Result[mPlace] := mBranch;
  end;
end;

class function TAtlasBranchOverviewPlan.MainOf(AKind: TAtlasVcsKind; const AConfigured: string;
  const ABranches: TArray<TAtlasVcsBranchStatus>): string;
var
  mBase: string;
begin
  Result := '';
  for mBase in TAtlasVcsBranchNames.Bases(AKind = TAtlasVcsKind.Svn, '', AConfigured) do
  begin
    if AKind = TAtlasVcsKind.Svn then
    begin
      Exit(mBase);
    end;
    Result := Named(ABranches, mBase);
    if Result <> '' then
    begin
      Exit;
    end;
  end;
  if (AKind = TAtlasVcsKind.Git) and (Trim(AConfigured) = '') then
  begin
    Result := ServerMain(ABranches);
  end;
end;

class function TAtlasBranchOverviewPlan.Bases(const AData: TAtlasBranchOverviewData): TArray<string>;
var
  mBranch: TAtlasVcsBranchStatus;
begin
  Result := nil;
  if AData.Main <> '' then
  begin
    Result := [AData.Main];
  end;
  for mBranch in AData.Branches do
  begin
    if not HasText(Result, BaseNameOf(AData, mBranch)) then
    begin
      Result := Result + [BaseNameOf(AData, mBranch)];
    end;
  end;
end;

class function TAtlasBranchOverviewPlan.Shown(const AData: TAtlasBranchOverviewData; AFilter: TAtlasBranchFilter;
  const ASearch: string): TArray<Integer>;
var
  mIndex: Integer;
  mSearch: string;
  mFits: Boolean;
  mRequest: TAtlasVcsCleanupRequest;
begin
  Result := nil;
  mRequest := EmptyRequest(AData, FullOptions);
  mSearch := AnsiLowerCase(Trim(ASearch));
  for mIndex := 0 to High(AData.Branches) do
  begin
    case AFilter of
      TAtlasBranchFilter.Local:
        mFits := not AData.Branches[mIndex].Remote;
      TAtlasBranchFilter.Remote:
        mFits := AData.Branches[mIndex].Remote;
      TAtlasBranchFilter.Merged:
        mFits := IsMerged(AData.Branches[mIndex], mRequest);
    else
      mFits := True;
    end;
    if mFits and Matches(AData, mIndex, mSearch) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

class function TAtlasBranchOverviewPlan.Roles(const AData: TAtlasBranchOverviewData): TArray<TAtlasBranchRole>;
var
  mIndex: Integer;
  mRequest: TAtlasVcsCleanupRequest;
begin
  Result := nil;
  SetLength(Result, Length(AData.Branches));
  mRequest := EmptyRequest(AData, FullOptions);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := RoleWith(AData.Branches[mIndex], mRequest);
  end;
end;

class function TAtlasBranchOverviewPlan.Counts(const AData: TAtlasBranchOverviewData): TAtlasBranchCounts;
var
  mIndex: Integer;
  mRequest: TAtlasVcsCleanupRequest;
begin
  Result := Default(TAtlasBranchCounts);
  mRequest := EmptyRequest(AData, FullOptions);
  Result.Total := Length(AData.Branches);
  for mIndex := 0 to High(AData.Branches) do
  begin
    if AData.Branches[mIndex].State = TAtlasVcsBranchMergeState.Unknown then
    begin
      Inc(Result.Unknown);
    end
    else if IsMerged(AData.Branches[mIndex], mRequest) then
    begin
      Inc(Result.Merged, Ord(AData.Branches[mIndex].State = TAtlasVcsBranchMergeState.Contained));
      Inc(Result.Equivalent, Ord(AData.Branches[mIndex].State = TAtlasVcsBranchMergeState.Equivalent));
    end;
  end;
end;

class function TAtlasBranchOverviewPlan.Block(const AData: TAtlasBranchOverviewData;
  AIndex: Integer): TAtlasVcsCleanupBlock;
begin
  Result := TAtlasVcsCleanupBlock.Unknown;
  if (AIndex >= 0) and (AIndex <= High(AData.Branches)) then
  begin
    Result := TAtlasVcsBranchCleanup.Block(AData.Branches[AIndex], EmptyRequest(AData, FullOptions));
  end;
end;

class function TAtlasBranchOverviewPlan.Merged(const AData: TAtlasBranchOverviewData): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex in DeletableOf(AData) do
  begin
    if (AData.Branches[mIndex].State <> TAtlasVcsBranchMergeState.Unused) and
      not IsLongLived(AData.Branches[mIndex]) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

class function TAtlasBranchOverviewPlan.Selected(const AData: TAtlasBranchOverviewData;
  const ASelected: TArray<Integer>): TArray<Integer>;
var
  mIndex: Integer;
  mDeletable: TArray<Integer>;
  mChosen: TArray<Boolean>;
  mNames: TArray<string>;
begin
  Result := nil;
  mDeletable := DeletableOf(AData);
  SetLength(mChosen, Length(AData.Branches));
  for mIndex in ASelected do
  begin
    mChosen[mIndex] := True;
  end;
  mNames := nil;
  for mIndex in mDeletable do
  begin
    if mChosen[mIndex] and not AData.Branches[mIndex].Remote then
    begin
      mNames := mNames + [AData.Branches[mIndex].LocalName];
    end;
  end;
  for mIndex in mDeletable do
  begin
    // Zu lokalen auch die entfernten gleichen Namens; gelöscht werden sie erst mit „Entfernte auch“.
    if mChosen[mIndex] or ((AData.Kind = TAtlasVcsKind.Git) and AData.Branches[mIndex].Remote and
      HasText(mNames, AData.Branches[mIndex].LocalName)) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

class function TAtlasBranchOverviewPlan.Choice(const AData: TAtlasBranchOverviewData;
  const AIndexes: TArray<Integer>): TAtlasBranchDeleteChoice;
var
  mIndex: Integer;
  mOptions: TAtlasBranchDeleteOptions;
  mRequest: TAtlasVcsCleanupRequest;
begin
  Result := Default(TAtlasBranchDeleteChoice);
  mOptions := FullOptions;
  mOptions.Force := False;
  mRequest := EmptyRequest(AData, mOptions);
  for mIndex in AIndexes do
  begin
    Inc(Result.Remote, Ord((AData.Kind = TAtlasVcsKind.Git) and AData.Branches[mIndex].Remote));
    Inc(Result.Forced, Ord(TAtlasVcsBranchCleanup.Block(AData.Branches[mIndex], mRequest) =
      TAtlasVcsCleanupBlock.Equivalent));
  end;
end;

class function TAtlasBranchOverviewPlan.Request(const AData: TAtlasBranchOverviewData;
  const AIndexes: TArray<Integer>; const AOptions: TAtlasBranchDeleteOptions): TAtlasVcsCleanupRequest;
var
  mIndex: Integer;
begin
  Result := EmptyRequest(AData, AOptions);
  for mIndex in AIndexes do
  begin
    Result.Branches := Result.Branches + [AData.Branches[mIndex]];
  end;
end;

class function TAtlasBranchOverviewPlan.CanSwitch(const AData: TAtlasBranchOverviewData; AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(AData.Branches)) and not AData.Branches[AIndex].Current and
    (AData.Branches[AIndex].Worktree = '') and (AData.Branches[AIndex].Held = TAtlasVcsCleanupBlock.None);
end;

class function TAtlasBranchOverviewPlan.RestoreText(const ARequest: TAtlasVcsCleanupRequest; const ARoot: string;
  AWhen: TDateTime): string;
var
  mLines: TArray<string>;
begin
  Result := '';
  mLines := TAtlasVcsBranchCleanup.RestoreLines(ARequest);
  if Length(mLines) > 0 then
  begin
    Result := '# ' + FormatDateTime('yyyy"-"mm"-"dd hh":"nn', AWhen) + ' ' + ARoot + #13#10 +
      string.Join(#13#10, mLines) + #13#10#13#10;
  end;
end;

class function TAtlasBranchOverviewPlan.Run(const ABranching: IAtlasVcsBranching;
  const ASteps: TArray<TAtlasVcsBranchStep>): TAtlasBranchDeleteRun;
var
  mIndex: Integer;
  mOutcome: TAtlasVcsOutcome;
begin
  Result := Default(TAtlasBranchDeleteRun);
  Result.Reason := TAtlasVcsOutcome.Ok;
  if ABranching = nil then
  begin
    Result.Reason := TAtlasVcsOutcome.NoWorkingCopy;
    Result.Skipped := Length(ASteps);
    Exit;
  end;
  for mIndex := 0 to High(ASteps) do
  begin
    if RemoteOfFailed(ASteps[mIndex], Result.Failed) then
    begin
      // git schützt den lokalen Branch, etwa während eines Rebase: Dann bleibt auch der auf dem Server.
      Inc(Result.Skipped);
      Continue;
    end;
    mOutcome := ABranching.RunStep(ASteps[mIndex]);
    if mOutcome = TAtlasVcsOutcome.Ok then
    begin
      Inc(Result.Deleted);
      Continue;
    end;
    Result.Failed := Result.Failed + [ASteps[mIndex]];
    if Result.Reason = TAtlasVcsOutcome.Ok then
    begin
      Result.Reason := mOutcome;
    end;
    if mOutcome in cStops then
    begin
      Inc(Result.Skipped, High(ASteps) - mIndex);
      Break;
    end;
  end;
end;

class function TAtlasBranchOverviewPlan.Delete(const AVcs: IAtlasVersionControl;
  const AOptions: TAtlasVcsSvnBranchOptions; const ARequest: TAtlasVcsCleanupRequest;
  const ASave: TAtlasBranchRestoreSave): TAtlasBranchDeleteRun;
var
  mOverview: IAtlasVcsBranchOverview;
  mBranching: IAtlasVcsBranching;
  mFresh: TArray<TAtlasVcsBranchStatus>;
  mRequest: TAtlasVcsCleanupRequest;
  mChanged: TArray<string>;
begin
  Result := Default(TAtlasBranchDeleteRun);
  Result.Reason := TAtlasVcsOutcome.NoWorkingCopy;
  if Supports(AVcs, IAtlasVcsBranchOverview, mOverview) and Supports(AVcs, IAtlasVcsBranching, mBranching) then
  begin
    Result.Reason := ListedBranches(AVcs, mOverview, AOptions, ARequest.SvnFolder, mFresh);
  end;
  if Result.Reason <> TAtlasVcsOutcome.Ok then
  begin
    // Die Meldung nennt so, was hätte laufen sollen.
    Result.Failed := TAtlasVcsBranchCleanup.DeleteSteps(ARequest);
    Exit;
  end;
  mRequest := Rechecked(mOverview, AOptions, ARequest, mFresh, mChanged);
  // Ohne Antwort nennen die Schritte den Grund.
  mOverview.CheckServer(mRequest.Branches);
  if (Length(mRequest.Branches) > 0) and not ASave(mRequest) then
  begin
    Result.SaveFailed := True;
    Result.Changed := mChanged;
    Exit;
  end;
  Result := Run(mBranching, TAtlasVcsBranchCleanup.DeleteSteps(mRequest));
  Result.Changed := mChanged;
end;

end.
