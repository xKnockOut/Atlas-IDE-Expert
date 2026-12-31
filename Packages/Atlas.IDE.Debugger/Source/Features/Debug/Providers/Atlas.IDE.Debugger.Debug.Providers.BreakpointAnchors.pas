/// <summary>Logik der Anker an Haltepunkten für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.BreakpointAnchors;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointAnchors;

type
  /// <summary>Setzt IAtlasBreakpointAnchorsLogic um.</summary>
  TAtlasBreakpointAnchorsLogic = class(TInterfacedObject, IAtlasBreakpointAnchorsLogic)
  public
    /// <inheritdoc/>
    function NewStore(const AFolder: string): IAtlasBreakpointAnchorStore;
    /// <inheritdoc/>
    function Ordered(AValue: TAtlasAnchorMoves): TAtlasAnchorMoves;
    /// <inheritdoc/>
    function Reversed(AValue: TAtlasAnchorMoves): TAtlasAnchorMoves;
    /// <inheritdoc/>
    function SaveDue(ADirty: Boolean; ANow, ASavedAt, AInterval: UInt64): Boolean;
    /// <inheritdoc/>
    function MergeOrphans(const AOld, ANew: TAtlasAnchorOrphans;
      const AExists: TAtlasAnchorOrphanTest): TAtlasAnchorOrphans;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchors,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorFlow,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorStore;

{ TAtlasBreakpointAnchorsLogic }

function TAtlasBreakpointAnchorsLogic.NewStore(const AFolder: string): IAtlasBreakpointAnchorStore;
begin
  Result := TAtlasBreakpointAnchorStore.Create(AFolder);
end;

function TAtlasBreakpointAnchorsLogic.Ordered(AValue: TAtlasAnchorMoves): TAtlasAnchorMoves;
begin
  Result := TAtlasBreakpointAnchors.Ordered(AValue);
end;

function TAtlasBreakpointAnchorsLogic.Reversed(AValue: TAtlasAnchorMoves): TAtlasAnchorMoves;
begin
  Result := TAtlasBreakpointAnchors.Reversed(AValue);
end;

function TAtlasBreakpointAnchorsLogic.SaveDue(ADirty: Boolean; ANow, ASavedAt, AInterval: UInt64): Boolean;
begin
  Result := TAtlasBreakpointAnchorFlow.SaveDue(ADirty, ANow, ASavedAt, AInterval);
end;

function TAtlasBreakpointAnchorsLogic.MergeOrphans(const AOld, ANew: TAtlasAnchorOrphans;
  const AExists: TAtlasAnchorOrphanTest): TAtlasAnchorOrphans;
begin
  Result := TAtlasBreakpointAnchorFlow.MergeOrphans(AOld, ANew, AExists);
end;

end.
