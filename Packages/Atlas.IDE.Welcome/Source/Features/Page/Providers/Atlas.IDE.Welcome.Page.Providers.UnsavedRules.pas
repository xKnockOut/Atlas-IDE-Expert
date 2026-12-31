/// <summary>Umsetzung der Verträge für „Nicht gesichert“.</summary>
/// <remarks>
/// Reicht die Aufrufe der Shell (Atlas.IDE.Welcome.Page.Contract.Unsaved) an die Logik des Features weiter. Ohne
/// eigenen Zustand; die Aufrufe dürfen aus jedem Thread kommen, soweit der Vertrag nichts anderes sagt.</remarks>
unit Atlas.IDE.Welcome.Page.Providers.UnsavedRules;

interface

uses
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Unsaved;

type
  /// <summary>Umsetzung von IAtlasUnsavedRules.</summary>
  TAtlasUnsavedRules = class(TInterfacedObject, IAtlasUnsavedRules)
  public
    /// <inheritdoc/>
    function ChangesBelow(const AChanges: TArray<TAtlasVcsChange>; const AFolder: string): TArray<TAtlasVcsChange>;
    /// <inheritdoc/>
    function Probe(const AVcs: IAtlasVersionControl; const AQuery: TAtlasUnsavedQuery;
      out AState: TAtlasUnsavedState): Boolean;
    /// <inheritdoc/>
    function Merge(const AOld, ANew: TAtlasUnsavedState; ANowUtc: TDateTime): TAtlasUnsavedState;
    /// <inheritdoc/>
    function View(const AProjects: TArray<TAtlasUnsavedProject>; ANowUtc: TDateTime;
      const AOptions: TAtlasUnsavedOptions): TAtlasUnsavedView;
    /// <inheritdoc/>
    function Tomorrow(ANowLocal: TDateTime): TDateTime;
    /// <inheritdoc/>
    procedure Ignore(var AState: TAtlasUnsavedState; AKind: TAtlasUnsavedKind; AUntilUtc: TDateTime);
    /// <inheritdoc/>
    function Read(const ASummary: TAtlasProjectSummary; out AState: TAtlasUnsavedState): Boolean;
    /// <inheritdoc/>
    procedure Write(var ASummary: TAtlasProjectSummary; const AState: TAtlasUnsavedState);
    /// <inheritdoc/>
    function PushPlans(const ALocal: IAtlasVcsLocalWork; const AItem: TAtlasUnsavedItem;
      out APlans: TArray<TAtlasUnsavedPush>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Reorder(AOn, AHideWhenClean, AWasVisible, AClean: Boolean): Boolean;
    /// <inheritdoc/>
    function Due(AForce, AKnown: Boolean; ALast, ANow: UInt64): Boolean;
    /// <inheritdoc/>
    function Running(AKnown: Boolean; AStarted, ANow: UInt64): Boolean;
    /// <inheritdoc/>
    function TimedOut(AStarted, ANow: UInt64): Boolean;
    /// <inheritdoc/>
    function OutcomeAt(const AOutcomes: TArray<TAtlasVcsOutcome>; AIndex: Integer): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ChangeText(AKind: TAtlasVcsChangeKind): TAtlasUnsavedChangeText;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Internals.Unsaved;

{ TAtlasUnsavedRules }

function TAtlasUnsavedRules.ChangesBelow(const AChanges: TArray<TAtlasVcsChange>;
  const AFolder: string): TArray<TAtlasVcsChange>;
begin
  Result := TAtlasWelcomeUnsaved.ChangesBelow(AChanges, AFolder);
end;

function TAtlasUnsavedRules.Probe(const AVcs: IAtlasVersionControl; const AQuery: TAtlasUnsavedQuery;
  out AState: TAtlasUnsavedState): Boolean;
begin
  Result := TAtlasWelcomeUnsaved.Probe(AVcs, AQuery, AState);
end;

function TAtlasUnsavedRules.Merge(const AOld, ANew: TAtlasUnsavedState; ANowUtc: TDateTime): TAtlasUnsavedState;
begin
  Result := TAtlasWelcomeUnsaved.Merge(AOld, ANew, ANowUtc);
end;

function TAtlasUnsavedRules.View(const AProjects: TArray<TAtlasUnsavedProject>; ANowUtc: TDateTime;
  const AOptions: TAtlasUnsavedOptions): TAtlasUnsavedView;
begin
  Result := TAtlasWelcomeUnsaved.View(AProjects, ANowUtc, AOptions);
end;

function TAtlasUnsavedRules.Tomorrow(ANowLocal: TDateTime): TDateTime;
begin
  Result := TAtlasWelcomeUnsaved.Tomorrow(ANowLocal);
end;

procedure TAtlasUnsavedRules.Ignore(var AState: TAtlasUnsavedState; AKind: TAtlasUnsavedKind; AUntilUtc: TDateTime);
begin
  TAtlasWelcomeUnsaved.Ignore(AState, AKind, AUntilUtc);
end;

function TAtlasUnsavedRules.Read(const ASummary: TAtlasProjectSummary; out AState: TAtlasUnsavedState): Boolean;
begin
  Result := TAtlasWelcomeUnsaved.Read(ASummary, AState);
end;

procedure TAtlasUnsavedRules.Write(var ASummary: TAtlasProjectSummary; const AState: TAtlasUnsavedState);
begin
  TAtlasWelcomeUnsaved.Write(ASummary, AState);
end;

function TAtlasUnsavedRules.PushPlans(const ALocal: IAtlasVcsLocalWork; const AItem: TAtlasUnsavedItem;
  out APlans: TArray<TAtlasUnsavedPush>): TAtlasVcsOutcome;
begin
  Result := TAtlasWelcomeUnsaved.PushPlans(ALocal, AItem, APlans);
end;

function TAtlasUnsavedRules.Reorder(AOn, AHideWhenClean, AWasVisible, AClean: Boolean): Boolean;
begin
  Result := TAtlasUnsavedSession.Reorder(AOn, AHideWhenClean, AWasVisible, AClean);
end;

function TAtlasUnsavedRules.Due(AForce, AKnown: Boolean; ALast, ANow: UInt64): Boolean;
begin
  Result := TAtlasUnsavedSession.Due(AForce, AKnown, ALast, ANow);
end;

function TAtlasUnsavedRules.Running(AKnown: Boolean; AStarted, ANow: UInt64): Boolean;
begin
  Result := TAtlasUnsavedSession.Running(AKnown, AStarted, ANow);
end;

function TAtlasUnsavedRules.TimedOut(AStarted, ANow: UInt64): Boolean;
begin
  Result := TAtlasUnsavedSession.TimedOut(AStarted, ANow);
end;

function TAtlasUnsavedRules.OutcomeAt(const AOutcomes: TArray<TAtlasVcsOutcome>; AIndex: Integer): TAtlasVcsOutcome;
begin
  Result := TAtlasUnsavedSession.OutcomeAt(AOutcomes, AIndex);
end;

function TAtlasUnsavedRules.ChangeText(AKind: TAtlasVcsChangeKind): TAtlasUnsavedChangeText;
begin
  Result := TAtlasUnsavedSession.ChangeText(AKind);
end;

end.
