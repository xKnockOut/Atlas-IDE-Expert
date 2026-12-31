/// <summary>Issue je Branch aus der Kennung im Namen, ohne VCL (#2586, Branch-Übersicht der Versionsverwaltung).
/// </summary>
/// <remarks>Die Kennung liest TAtlasTrackerNaming.KeyOfBranch wie beim aktiven Issue; Titel und Zustand liefert der
/// Aufrufer Atlas.IDE.Tracker.Issues.Internals.IssueWorkStatus (Liste „Meine Issues“, Zwischenspeicher der Vorschau).
/// Den Vertrag von Base erfüllt Atlas.IDE.Tracker.Adapters.IssueWork.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.BranchIssues;

interface

uses
  Atlas.IDE.Base.Foundation.IssueWork;

type
  /// <summary>Titel und Zustand der Issues AKeys, in derselben Reihenfolge.</summary>
  TAtlasTrackerStatusesOf = reference to function(const AKeys: TArray<string>): TArray<TAtlasIssueWorkInfo>;

  /// <summary>Ordnet Branches ihren Issues zu.</summary>
  TAtlasTrackerBranchIssues = class
  public
    /// <summary>Issue je Branch, in derselben Reihenfolge; leer ohne Kennung im Namen. AStatuses wird höchstens
    /// einmal gefragt, mit jeder Kennung einmal.</summary>
    class function Resolve(const AProvider, AProject: string; const ABranches: TArray<string>;
      const AStatuses: TAtlasTrackerStatusesOf): TArray<TAtlasIssueWorkInfo>; static;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.Naming;

/// <summary>Stelle von AKey in AKeys; -1 ohne.</summary>
function PlaceOf(const AKeys: TArray<string>; const AKey: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AKeys) do
  begin
    if AKeys[mIndex] = AKey then
    begin
      Exit(mIndex);
    end;
  end;
end;

class function TAtlasTrackerBranchIssues.Resolve(const AProvider, AProject: string; const ABranches: TArray<string>;
  const AStatuses: TAtlasTrackerStatusesOf): TArray<TAtlasIssueWorkInfo>;
var
  mInfos: TArray<TAtlasIssueWorkInfo>;
  mKeys: TArray<string>;
  mPlaces: TArray<Integer>;
  mKey: string;
  mIndex, mPlace: Integer;
begin
  SetLength(Result, Length(ABranches));
  SetLength(mPlaces, Length(ABranches));
  mKeys := nil;
  for mIndex := 0 to High(ABranches) do
  begin
    Result[mIndex] := Default(TAtlasIssueWorkInfo);
    mPlaces[mIndex] := -1;
    mKey := TAtlasTrackerNaming.KeyOfBranch(AProvider, AProject, ABranches[mIndex]);
    if mKey <> '' then
    begin
      Result[mIndex].Key := mKey;
      mPlace := PlaceOf(mKeys, mKey);
      if mPlace < 0 then
      begin
        mPlace := Length(mKeys);
        mKeys := mKeys + [mKey];
      end;
      mPlaces[mIndex] := mPlace;
    end;
  end;
  if mKeys = nil then
  begin
    Exit;
  end;
  mInfos := AStatuses(mKeys);
  for mIndex := 0 to High(Result) do
  begin
    if (mPlaces[mIndex] >= 0) and (mPlaces[mIndex] <= High(mInfos)) then
    begin
      Result[mIndex] := mInfos[mPlaces[mIndex]];
    end;
  end;
end;

end.
