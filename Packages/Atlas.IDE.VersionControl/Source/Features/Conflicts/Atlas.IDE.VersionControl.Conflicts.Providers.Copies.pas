/// <summary>Fragt die Arbeitskopien der Projektgruppe nach Dateien im Merge-Konflikt (IAtlasConflictCopies).</summary>
/// <remarks>
/// Welche Dateien im Konflikt stehen, sagt die Versionsverwaltung (git status, svn status; #1892). Das kostet einen
/// Prozess, deshalb nur, wenn sich die billige Marke der Arbeitskopie geändert hat. Antwortet sie nicht (gesperrt,
/// Zeitlimit), bleiben ihre bisherigen Dateien stehen und der nächste Blick fragt noch einmal: Eine leere Liste hieße
/// „kein Konflikt mehr“.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Providers.Copies;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.Conflicts.Contract;

type
  /// <summary>Fragt über IAtlasVcsService; welche Änderung ein Konflikt ist, sagt IAtlasConflictPlan.</summary>
  TAtlasConflictCopies = class(TInterfacedObject, IAtlasConflictCopies)
  private
    /// <summary>Arbeitskopie je Ordner und Arbeit im Hintergrund.</summary>
    FVcs: IAtlasVcsService;
    /// <summary>Entscheidet, welche Dateien im Konflikt stehen.</summary>
    FPlan: IAtlasConflictPlan;
    /// <summary>Arbeitskopie AVcs mit der Wurzel ARoot, wenn nötig neu gefragt; AKnown ist ihr letzter Stand (ohne
    /// Root: noch keiner).</summary>
    function Asked(const AVcs: IAtlasVersionControl; const ARoot: string; const AKnown: TAtlasConflictCopy;
      AForced: Boolean): TAtlasConflictCopy;
  public
    /// <summary>AVcs: Arbeitskopie je Ordner; APlan: wählt die Konflikte aus den Änderungen.</summary>
    constructor Create(const AVcs: IAtlasVcsService; const APlan: IAtlasConflictPlan);
    /// <inheritdoc/>
    function Look(const AFolders: TArray<string>; const AKnown: TArray<TAtlasConflictCopy>;
      AForced: Boolean): TArray<TAtlasConflictCopy>;
    /// <inheritdoc/>
    function Files(const ACopies: TArray<TAtlasConflictCopy>): TArray<string>;
    /// <inheritdoc/>
    function AnyFailed(const ACopies: TArray<TAtlasConflictCopy>): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.PathKeys;

/// <summary>Marke von AVcs, die sich mit jedem Konflikt ändert; ohne IAtlasVcsConflicts ChangeMarker.</summary>
function MarkerOf(const AVcs: IAtlasVersionControl): string;
var
  mConflicts: IAtlasVcsConflicts;
begin
  if Supports(AVcs, IAtlasVcsConflicts, mConflicts) then
  begin
    Result := mConflicts.ConflictMarker;
  end
  else
  begin
    Result := AVcs.ChangeMarker;
  end;
end;

/// <summary>Index der Arbeitskopie mit der Wurzel ARoot in ACopies; -1 ohne.</summary>
function IndexOfRoot(const ACopies: TArray<TAtlasConflictCopy>; const ARoot: string): Integer;
begin
  for Result := 0 to High(ACopies) do
  begin
    if TPathKeys.Same(ACopies[Result].Root, ARoot) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

{ TAtlasConflictCopies }

constructor TAtlasConflictCopies.Create(const AVcs: IAtlasVcsService; const APlan: IAtlasConflictPlan);
begin
  inherited Create;
  FVcs := AVcs;
  FPlan := APlan;
end;

function TAtlasConflictCopies.Asked(const AVcs: IAtlasVersionControl; const ARoot: string;
  const AKnown: TAtlasConflictCopy; AForced: Boolean): TAtlasConflictCopy;
var
  mChanges: TArray<TAtlasVcsChange>;
begin
  Result := AKnown;
  Result.Root := ARoot;
  // Vor der Abfrage: Was währenddessen geschieht, sieht der nächste Blick.
  Result.Marker := MarkerOf(AVcs);
  if not AForced and not AKnown.Failed and (AKnown.Root <> '') and (AKnown.Marker = Result.Marker) then
  begin
    Exit;
  end;
  Result.Failed := AVcs.Changes(mChanges) <> TAtlasVcsOutcome.Ok;
  if not Result.Failed then
  begin
    Result.Conflicted := FPlan.Conflicted(mChanges);
  end;
end;

function TAtlasConflictCopies.Look(const AFolders: TArray<string>; const AKnown: TArray<TAtlasConflictCopy>;
  AForced: Boolean): TArray<TAtlasConflictCopy>;
var
  mFolder, mRoot: string;
  mVcs: IAtlasVersionControl;
  mKnown: TAtlasConflictCopy;
  mIndex: Integer;
begin
  Result := nil;
  for mFolder in AFolders do
  begin
    mVcs := FVcs.ForFolder(mFolder, 0);
    if (mVcs = nil) or (mVcs.Kind = TAtlasVcsKind.None) then
    begin
      Continue;
    end;
    mRoot := mVcs.WorkingCopy.Root;
    if IndexOfRoot(Result, mRoot) >= 0 then
    begin
      Continue;
    end;
    mKnown := Default(TAtlasConflictCopy);
    mIndex := IndexOfRoot(AKnown, mRoot);
    if mIndex >= 0 then
    begin
      mKnown := AKnown[mIndex];
    end;
    Result := Result + [Asked(mVcs, mRoot, mKnown, AForced)];
  end;
end;

function TAtlasConflictCopies.Files(const ACopies: TArray<TAtlasConflictCopy>): TArray<string>;
var
  mCopy: TAtlasConflictCopy;
  mFile: string;
begin
  Result := nil;
  for mCopy in ACopies do
  begin
    for mFile in mCopy.Conflicted do
    begin
      if not MatchText(mFile, Result) then
      begin
        Result := Result + [mFile];
      end;
    end;
  end;
end;

function TAtlasConflictCopies.AnyFailed(const ACopies: TArray<TAtlasConflictCopy>): Boolean;
var
  mCopy: TAtlasConflictCopy;
begin
  Result := False;
  for mCopy in ACopies do
  begin
    Result := Result or mCopy.Failed;
  end;
end;

end.
