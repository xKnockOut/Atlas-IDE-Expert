/// <summary>Logik der Atlas-Suche hinter IAtlasFindLogic: Treffer, Bereiche, Masken, Dateien, Ersetzen und
/// Liste.</summary>
/// <remarks>
/// Atlas-Suche (#877, #878, #893, #2287): IAtlasFindLogic über die Logik des
/// Features (Treffer, Bereiche, Dateimasken, Suche über Dateien, Ersetzen,
/// Trefferliste, Suchleiste). Die Komposition erzeugt sie und reicht sie an
/// die Teile des Fensters weiter. Änderungen wendet sie über die Funktion an,
/// die ihr die Komposition mitgibt (Puffer der IDE, Änderungsprotokoll).</remarks>
unit Atlas.IDE.Search.Find.Providers.Logic;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Base.Foundation.MultiCarets,
  Atlas.IDE.Search.Find.Contract;

type
  /// <summary>Änderungen als ein Schritt AAction anwenden; '' oder der Fehler.</summary>
  TAtlasFindApplyEdit = reference to function(const AEdit: TLspWorkspaceEdit; const AAction: string): string;

  TAtlasFindLogic = class(TInterfacedObject, IAtlasFindLogic)
  private
    FApply: TAtlasFindApplyEdit;
    /// <summary>Treffer im Modus „Wert“ (#2607) über den Server.</summary>
    FValues: IAtlasValueSearch;
  public
    /// <summary>AValues findet Werte (#2607); nil = der Modus „Wert“ findet nichts.</summary>
    constructor Create(const AApply: TAtlasFindApplyEdit; const AValues: IAtlasValueSearch);
    /// <inheritdoc/>
    function FindAll(const ALines: TArray<string>; const ANeedle: string; const AOptions: TAtlasSearchOptions;
      const AArea: TAtlasSearchArea): TArray<TAtlasSearchHit>;
    /// <inheritdoc/>
    function NextHit(const AHits: TArray<TAtlasSearchHit>; const AFrom: TAtlasSearchPos; ABackward: Boolean;
      out AWrapped: Boolean): Integer;
    /// <inheritdoc/>
    function RegexValid(const APattern: string; out AError: string): Boolean;
    /// <inheritdoc/>
    function ParseMasks(const AText: string; out AMasks: TAtlasFileMasks; out AError: TAtlasFileMaskError;
      out ADetail: string): Boolean;
    /// <inheritdoc/>
    function MasksOrEmpty(const AText: string): TAtlasFileMasks;
    /// <inheritdoc/>
    function BaseDirFrom(const AGroupFile, AProjectFile: string): string;
    /// <inheritdoc/>
    function IsSearchable(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function DiskLoader: TAtlasSearchLoader;
    /// <inheritdoc/>
    function MaskedSources(const AFiles: TArray<string>; const ABuffers: TArray<TAtlasSearchSource>;
      const AFirst: string; const AMasks: TAtlasFileMasks; const ABase: string; out AMaskSkipped: Integer):
      TArray<TAtlasSearchSource>;
    /// <inheritdoc/>
    function TakesFile(const AFileName: string; const AMasks: TAtlasFileMasks; const ABase: string): Boolean;
    /// <inheritdoc/>
    function SearchText(const AFileName, AText: string; const AQuery: TAtlasSearchQuery): TAtlasFileHits;
    /// <inheritdoc/>
    function RunFiles(const ASources: TArray<TAtlasSearchSource>; const AQuery: TAtlasSearchQuery;
      const ALoad: TAtlasSearchLoader; const ACancelled: TFunc<Boolean>; const AFound: TProc<TAtlasFileHits>):
      TAtlasFileSearchSummary;
    /// <inheritdoc/>
    function IndexOfFile(const AResults: TArray<TAtlasFileHits>; const AFileName: string): Integer;
    /// <inheritdoc/>
    function NextLocation(const AResults: TArray<TAtlasFileHits>; const AFileName: string; const AFrom: TAtlasSearchPos;
      ABackward: Boolean; out ALocation: TAtlasFileLocation): Boolean;
    /// <inheritdoc/>
    function ReplacePreview(const ALines: TArray<string>; const AHit: TAtlasSearchHit; const AQuery: TAtlasSearchQuery;
      const AReplace: string): TAtlasReplacePreview;
    /// <inheritdoc/>
    function ReplacementText(const ALines: TArray<string>; const AHit: TAtlasSearchHit;
      const AQuery: TAtlasSearchQuery; const AReplace: string): string;
    /// <inheritdoc/>
    function ReplaceInFile(const AFileName: string; const ALines: TArray<string>;
      const AHits: TArray<TAtlasSearchHit>; const AQuery: TAtlasSearchQuery; const AReplace, AAction: string): string;
    /// <inheritdoc/>
    function NewReplaceList(const AQuery: TAtlasSearchQuery; const AReplace: string): IAtlasReplaceList;
    /// <inheritdoc/>
    function IndexAt(const AHits: TArray<TAtlasSearchHit>; const APos: TAtlasSearchPos): Integer;
    /// <inheritdoc/>
    function TypingTarget(const AHits: TArray<TAtlasSearchHit>; const AOrigin: TAtlasSearchPos; AFromFirstHit: Boolean):
      Integer;
    /// <inheritdoc/>
    function Entries(const ALines: TArray<string>; const AHits: TArray<TAtlasSearchHit>; ATabWidth: Integer):
      TArray<TAtlasSearchEntry>;
    /// <inheritdoc/>
    function RoutineName(const ACaption: string): string;
    /// <inheritdoc/>
    function FollowSelection(const ALast: TAtlasSearchQuery; const ASelected: string; out AChanged: Boolean):
      TAtlasSearchQuery;
    /// <inheritdoc/>
    function StartQuery(const ALast: TAtlasSearchQuery; const AProposal: string;
      AMultiLineSelection, AInMethod: Boolean): TAtlasSearchQuery;
    /// <inheritdoc/>
    function GroupRoutines(const AText: string; const AEntries: TArray<TAtlasSearchEntry>; ATabWidth: Integer):
      TArray<TAtlasSearchRoutineGroup>;
    /// <inheritdoc/>
    function GroupRoutineLines(const ALines: TArray<string>; const AEntries: TArray<TAtlasSearchEntry>;
      ATabWidth: Integer): TArray<TAtlasSearchRoutineGroup>;
    /// <inheritdoc/>
    function RoutineCount(const AGroups: TArray<TAtlasSearchRoutineGroup>): Integer;
    /// <inheritdoc/>
    function SpansFiles(AScope: TAtlasSearchScope): Boolean;
    /// <inheritdoc/>
    function RoutinesAt(const AText: string; const APos: TAtlasSearchPos): TArray<TAtlasSearchRoutine>;
    /// <inheritdoc/>
    function AreaFor(const AText: string; AScope: TAtlasSearchScope; const ACursor: TAtlasSearchPos;
      const ASelection: TAtlasSearchArea; ALevel: Integer; out AArea: TAtlasSearchArea): Boolean;
    /// <inheritdoc/>
    function BarProposal(const ASelected: string; const ALines: TArray<string>; const ACursor: TAtlasSearchPos;
      const ALast: string): string;
    /// <inheritdoc/>
    function BarLevels(const AText: string; const ACursor: TAtlasSearchPos): TArray<string>;
    /// <inheritdoc/>
    function BarAsSelection(AHasSelection: Boolean; const ASelection: TAtlasSearchArea): Boolean;
    /// <inheritdoc/>
    function BarOrigin(const ACursor: TAtlasSearchPos; AHasSelection: Boolean; const ASelection: TAtlasSearchArea):
      TAtlasSearchPos;
    /// <inheritdoc/>
    function WithinFocusGrace(AEnteredAt, ANowMs: UInt64): Boolean;
    /// <inheritdoc/>
    function BarPlaces(const AWidths: TArray<Integer>; AAvailable, ASeparator: Integer):
      TArray<TAtlasSearchBarPlace>;
    /// <inheritdoc/>
    function SelectAllSpans(const AHits: TArray<TAtlasSearchHit>; const AFrom: TAtlasSearchPos; AMax: Integer;
      out ASpans: TArray<TAtlasCaretSpan>): TAtlasSelectAllCheck;
  end;

implementation

uses
  Atlas.IDE.Search.Find.Internals.Matching,
  Atlas.IDE.Search.Find.Internals.FileMasks,
  Atlas.IDE.Search.Find.Internals.Files,
  Atlas.IDE.Search.Find.Internals.Replace,
  Atlas.IDE.Search.Find.Internals.ReplaceList,
  Atlas.IDE.Search.Find.Internals.Results,
  Atlas.IDE.Search.Find.Internals.RoutineGroups,
  Atlas.IDE.Search.Find.Internals.Scopes,
  Atlas.IDE.Search.Find.Internals.BarPlan,
  Atlas.IDE.Search.Find.Internals.BarLayout,
  Atlas.IDE.Search.Find.Internals.SelectAll;

type
  /// <summary>IAtlasReplaceList über TAtlasReplaceList; merkt sich den letzten Plan für Apply.</summary>
  TAtlasReplaceListRef = class(TInterfacedObject, IAtlasReplaceList)
  private
    FList: TAtlasReplaceList;
    FPlan: TAtlasReplacePlan;
    FApply: TAtlasFindApplyEdit;
    function GetResults: TArray<TAtlasFileHits>;
    function GetQuery: TAtlasSearchQuery;
    function GetReplace: string;
    procedure SetReplace(const AValue: string);
  public
    constructor Create(const AQuery: TAtlasSearchQuery; const AReplace: string; const AApply: TAtlasFindApplyEdit);
    destructor Destroy; override;
    procedure Add(const AFile: TAtlasFileHits);
    procedure SetFileChecked(AFile: Integer; AValue: Boolean);
    procedure SetHitChecked(AFile, AHit: Integer; AValue: Boolean);
    function FileChecked(AFile: Integer): Boolean;
    function HitChecked(AFile, AHit: Integer): Boolean;
    function CheckedCount: Integer;
    function HitCount: Integer;
    function Rows: TArray<TAtlasReplaceRow>;
    function Plan(const AIsReadOnly: TAtlasReplaceFileCheck; const ACurrentText: TAtlasReplaceFileText):
      TAtlasReplaceSummary;
    function Apply(const AAction: string): string;
  end;

const
  /// <summary>Fehler ohne Funktion zum Anwenden (nur ohne Komposition, etwa in Tests).</summary>
  cNoApply = 'no edit function';

/// <summary>AEdit über AApply anwenden; ohne AApply cNoApply.</summary>
function ApplyWith(const AApply: TAtlasFindApplyEdit; const AEdit: TLspWorkspaceEdit; const AAction: string): string;
begin
  if not Assigned(AApply) then
  begin
    Exit(cNoApply);
  end;
  Result := AApply(AEdit, AAction);
end;

{ TAtlasReplaceListRef }

constructor TAtlasReplaceListRef.Create(const AQuery: TAtlasSearchQuery; const AReplace: string;
  const AApply: TAtlasFindApplyEdit);
begin
  inherited Create;
  FList := TAtlasReplaceList.Create(AQuery, AReplace);
  FApply := AApply;
end;

destructor TAtlasReplaceListRef.Destroy;
begin
  FList.Free;
  inherited Destroy;
end;

function TAtlasReplaceListRef.GetResults: TArray<TAtlasFileHits>;
begin
  Result := FList.Results;
end;

function TAtlasReplaceListRef.GetQuery: TAtlasSearchQuery;
begin
  Result := FList.Query;
end;

function TAtlasReplaceListRef.GetReplace: string;
begin
  Result := FList.Replace;
end;

procedure TAtlasReplaceListRef.SetReplace(const AValue: string);
begin
  FList.Replace := AValue;
end;

procedure TAtlasReplaceListRef.Add(const AFile: TAtlasFileHits);
begin
  FList.Add(AFile);
end;

procedure TAtlasReplaceListRef.SetFileChecked(AFile: Integer; AValue: Boolean);
begin
  FList.SetFileChecked(AFile, AValue);
end;

procedure TAtlasReplaceListRef.SetHitChecked(AFile, AHit: Integer; AValue: Boolean);
begin
  FList.SetHitChecked(AFile, AHit, AValue);
end;

function TAtlasReplaceListRef.FileChecked(AFile: Integer): Boolean;
begin
  Result := FList.FileChecked(AFile);
end;

function TAtlasReplaceListRef.HitChecked(AFile, AHit: Integer): Boolean;
begin
  Result := FList.HitChecked(AFile, AHit);
end;

function TAtlasReplaceListRef.CheckedCount: Integer;
begin
  Result := FList.CheckedCount;
end;

function TAtlasReplaceListRef.HitCount: Integer;
begin
  Result := FList.HitCount;
end;

function TAtlasReplaceListRef.Rows: TArray<TAtlasReplaceRow>;
begin
  Result := FList.Rows;
end;

function TAtlasReplaceListRef.Plan(const AIsReadOnly: TAtlasReplaceFileCheck;
  const ACurrentText: TAtlasReplaceFileText): TAtlasReplaceSummary;
begin
  FPlan := FList.Plan(AIsReadOnly, ACurrentText);
  Result := Default(TAtlasReplaceSummary);
  Result.Replacements := FPlan.Replacements;
  Result.Files := FPlan.Files;
  Result.ReadOnly := FPlan.ReadOnly;
  Result.Changed := FPlan.Changed;
end;

function TAtlasReplaceListRef.Apply(const AAction: string): string;
begin
  Result := ApplyWith(FApply, FPlan.Edit, AAction);
end;

{ TAtlasFindLogic }

constructor TAtlasFindLogic.Create(const AApply: TAtlasFindApplyEdit; const AValues: IAtlasValueSearch);
begin
  inherited Create;
  FApply := AApply;
  FValues := AValues;
end;

function TAtlasFindLogic.FindAll(const ALines: TArray<string>; const ANeedle: string;
  const AOptions: TAtlasSearchOptions; const AArea: TAtlasSearchArea): TArray<TAtlasSearchHit>;
begin
  if AOptions.Value then
  begin
    Result := nil;
    if FValues <> nil then
    begin
      Result := FValues.FindAll(ALines, ANeedle, AArea);
    end;
  end
  else
  begin
    Result := TAtlasTextSearch.FindAll(ALines, ANeedle, AOptions, AArea);
  end;
end;

function TAtlasFindLogic.NextHit(const AHits: TArray<TAtlasSearchHit>; const AFrom: TAtlasSearchPos; ABackward: Boolean;
  out AWrapped: Boolean): Integer;
begin
  Result := TAtlasTextSearch.Next(AHits, AFrom, ABackward, AWrapped);
end;

function TAtlasFindLogic.RegexValid(const APattern: string; out AError: string): Boolean;
begin
  Result := TAtlasSearchRegex.Check(APattern, AError);
end;

function TAtlasFindLogic.ParseMasks(const AText: string; out AMasks: TAtlasFileMasks; out AError: TAtlasFileMaskError;
  out ADetail: string): Boolean;
begin
  Result := TAtlasFileMasks.Parse(AText, AMasks, AError, ADetail);
end;

function TAtlasFindLogic.MasksOrEmpty(const AText: string): TAtlasFileMasks;
begin
  Result := TAtlasFileMasks.ParseOrEmpty(AText);
end;

function TAtlasFindLogic.BaseDirFrom(const AGroupFile, AProjectFile: string): string;
begin
  Result := TAtlasFileMasks.BaseDirFrom(AGroupFile, AProjectFile);
end;

function TAtlasFindLogic.IsSearchable(const AFileName: string): Boolean;
begin
  Result := TAtlasFileSearch.IsSearchable(AFileName);
end;

function TAtlasFindLogic.DiskLoader: TAtlasSearchLoader;
begin
  Result := TAtlasFileSearch.DiskLoader();
end;

function TAtlasFindLogic.MaskedSources(const AFiles: TArray<string>; const ABuffers: TArray<TAtlasSearchSource>;
  const AFirst: string; const AMasks: TAtlasFileMasks; const ABase: string; out AMaskSkipped: Integer):
  TArray<TAtlasSearchSource>;
begin
  Result := TAtlasFileSearch.Sources(AFiles, ABuffers, AFirst, AMasks, ABase, AMaskSkipped);
end;

function TAtlasFindLogic.TakesFile(const AFileName: string; const AMasks: TAtlasFileMasks; const ABase: string):
  Boolean;
begin
  Result := TAtlasFileSearch.Takes(AFileName, AMasks, ABase);
end;

function TAtlasFindLogic.SearchText(const AFileName, AText: string; const AQuery: TAtlasSearchQuery): TAtlasFileHits;
begin
  Result := TAtlasFileSearch.SearchText(AFileName, AText, AQuery);
  if AQuery.Options.Value then
  begin
    Result.Hits := FindAll(Result.Lines, AQuery.Text, AQuery.Options, TAtlasSearchArea.Whole(Result.Lines));
  end;
end;

function TAtlasFindLogic.RunFiles(const ASources: TArray<TAtlasSearchSource>; const AQuery: TAtlasSearchQuery;
  const ALoad: TAtlasSearchLoader; const ACancelled: TFunc<Boolean>; const AFound: TProc<TAtlasFileHits>):
  TAtlasFileSearchSummary;
begin
  Result := TAtlasFileSearch.Run(ASources, AQuery, ALoad, ACancelled, AFound, SearchText);
end;

function TAtlasFindLogic.IndexOfFile(const AResults: TArray<TAtlasFileHits>; const AFileName: string): Integer;
begin
  Result := TAtlasFileSearch.IndexOfFile(AResults, AFileName);
end;

function TAtlasFindLogic.NextLocation(const AResults: TArray<TAtlasFileHits>; const AFileName: string;
  const AFrom: TAtlasSearchPos; ABackward: Boolean; out ALocation: TAtlasFileLocation): Boolean;
begin
  Result := TAtlasFileSearch.NextLocation(AResults, AFileName, AFrom, ABackward, ALocation);
end;

function TAtlasFindLogic.ReplacePreview(const ALines: TArray<string>; const AHit: TAtlasSearchHit;
  const AQuery: TAtlasSearchQuery; const AReplace: string): TAtlasReplacePreview;
begin
  Result := TAtlasSearchReplace.Preview(ALines, AHit, AQuery, AReplace);
end;

function TAtlasFindLogic.ReplacementText(const ALines: TArray<string>; const AHit: TAtlasSearchHit;
  const AQuery: TAtlasSearchQuery; const AReplace: string): string;
begin
  Result := TAtlasSearchReplace.Replacement(ALines, AHit, AQuery, AReplace);
end;

function TAtlasFindLogic.ReplaceInFile(const AFileName: string; const ALines: TArray<string>;
  const AHits: TArray<TAtlasSearchHit>; const AQuery: TAtlasSearchQuery; const AReplace, AAction: string): string;
var
  mEdit: TLspWorkspaceEdit;
  mChanges: TLspFileEdits;
begin
  mChanges := Default(TLspFileEdits);
  mChanges.FileName := AFileName;
  mChanges.Edits := TAtlasSearchReplace.Edits(ALines, AHits, AQuery, AReplace);
  mEdit := Default(TLspWorkspaceEdit);
  mEdit.Files := [mChanges];
  Result := ApplyWith(FApply, mEdit, AAction);
end;

function TAtlasFindLogic.NewReplaceList(const AQuery: TAtlasSearchQuery; const AReplace: string): IAtlasReplaceList;
begin
  Result := TAtlasReplaceListRef.Create(AQuery, AReplace, FApply);
end;

function TAtlasFindLogic.IndexAt(const AHits: TArray<TAtlasSearchHit>; const APos: TAtlasSearchPos): Integer;
begin
  Result := TAtlasSearchResults.IndexAt(AHits, APos);
end;

function TAtlasFindLogic.TypingTarget(const AHits: TArray<TAtlasSearchHit>; const AOrigin: TAtlasSearchPos;
  AFromFirstHit: Boolean): Integer;
begin
  Result := TAtlasSearchResults.TypingTarget(AHits, AOrigin, AFromFirstHit);
end;

function TAtlasFindLogic.Entries(const ALines: TArray<string>; const AHits: TArray<TAtlasSearchHit>;
  ATabWidth: Integer): TArray<TAtlasSearchEntry>;
begin
  Result := TAtlasSearchResults.Entries(ALines, AHits, ATabWidth);
end;

function TAtlasFindLogic.RoutineName(const ACaption: string): string;
begin
  Result := TAtlasSearchResults.RoutineName(ACaption);
end;

function TAtlasFindLogic.FollowSelection(const ALast: TAtlasSearchQuery; const ASelected: string;
  out AChanged: Boolean): TAtlasSearchQuery;
begin
  Result := TAtlasSearchResults.FollowSelection(ALast, ASelected, AChanged);
end;

function TAtlasFindLogic.StartQuery(const ALast: TAtlasSearchQuery; const AProposal: string;
  AMultiLineSelection, AInMethod: Boolean): TAtlasSearchQuery;
begin
  Result := TAtlasSearchResults.StartQuery(ALast, AProposal, AMultiLineSelection, AInMethod);
end;

function TAtlasFindLogic.GroupRoutines(const AText: string; const AEntries: TArray<TAtlasSearchEntry>;
  ATabWidth: Integer): TArray<TAtlasSearchRoutineGroup>;
begin
  Result := TAtlasSearchRoutineGroups.Group(AText, AEntries, ATabWidth);
end;

function TAtlasFindLogic.GroupRoutineLines(const ALines: TArray<string>; const AEntries: TArray<TAtlasSearchEntry>;
  ATabWidth: Integer): TArray<TAtlasSearchRoutineGroup>;
begin
  Result := TAtlasSearchRoutineGroups.GroupLines(ALines, AEntries, ATabWidth);
end;

function TAtlasFindLogic.RoutineCount(const AGroups: TArray<TAtlasSearchRoutineGroup>): Integer;
begin
  Result := TAtlasSearchRoutineGroups.RoutineCount(AGroups);
end;

function TAtlasFindLogic.SpansFiles(AScope: TAtlasSearchScope): Boolean;
begin
  Result := TAtlasSearchScopes.SpansFiles(AScope);
end;

function TAtlasFindLogic.RoutinesAt(const AText: string; const APos: TAtlasSearchPos): TArray<TAtlasSearchRoutine>;
begin
  Result := TAtlasSearchScopes.RoutinesAt(AText, APos);
end;

function TAtlasFindLogic.AreaFor(const AText: string; AScope: TAtlasSearchScope; const ACursor: TAtlasSearchPos;
  const ASelection: TAtlasSearchArea; ALevel: Integer; out AArea: TAtlasSearchArea): Boolean;
begin
  Result := TAtlasSearchScopes.AreaFor(AText, AScope, ACursor, ASelection, ALevel, AArea);
end;

function TAtlasFindLogic.BarProposal(const ASelected: string; const ALines: TArray<string>;
  const ACursor: TAtlasSearchPos; const ALast: string): string;
begin
  Result := TAtlasSearchBarPlan.Proposal(ASelected, ALines, ACursor, ALast);
end;

function TAtlasFindLogic.BarLevels(const AText: string; const ACursor: TAtlasSearchPos): TArray<string>;
begin
  Result := TAtlasSearchBarPlan.Levels(AText, ACursor);
end;

function TAtlasFindLogic.BarAsSelection(AHasSelection: Boolean; const ASelection: TAtlasSearchArea): Boolean;
begin
  Result := TAtlasSearchBarPlan.AsSelection(AHasSelection, ASelection);
end;

function TAtlasFindLogic.BarOrigin(const ACursor: TAtlasSearchPos; AHasSelection: Boolean;
  const ASelection: TAtlasSearchArea): TAtlasSearchPos;
begin
  Result := TAtlasSearchBarPlan.Origin(ACursor, AHasSelection, ASelection);
end;

function TAtlasFindLogic.WithinFocusGrace(AEnteredAt, ANowMs: UInt64): Boolean;
begin
  Result := TAtlasSearchBarPlan.WithinFocusGrace(AEnteredAt, ANowMs);
end;

function TAtlasFindLogic.BarPlaces(const AWidths: TArray<Integer>; AAvailable, ASeparator: Integer):
  TArray<TAtlasSearchBarPlace>;
begin
  Result := TAtlasSearchBarLayout.Place(AWidths, AAvailable, ASeparator);
end;

function TAtlasFindLogic.SelectAllSpans(const AHits: TArray<TAtlasSearchHit>; const AFrom: TAtlasSearchPos;
  AMax: Integer; out ASpans: TArray<TAtlasCaretSpan>): TAtlasSelectAllCheck;
begin
  Result := TAtlasSearchSelectAll.Spans(AHits, AFrom, AMax, ASpans);
end;

end.
