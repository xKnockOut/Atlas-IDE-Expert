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
    function IsExternal(AKnown, ADiskChanged: Boolean; AOldLines, ANewLines: Integer): Boolean;
    /// <inheritdoc/>
    function Ordered(AValue: TAtlasAnchorMoves): TAtlasAnchorMoves;
    /// <inheritdoc/>
    function Reversed(AValue: TAtlasAnchorMoves): TAtlasAnchorMoves;
    /// <inheritdoc/>
    function NewText(AValue: string): IAtlasAnchorText;
    /// <inheritdoc/>
    function Key(const AFileName: string; ALine: Integer): string;
    /// <inheritdoc/>
    function ToJson(AValue: TAtlasAnchoredBreakpoints): string;
    /// <inheritdoc/>
    function Parse(const AJson: string; out AItems: TAtlasAnchoredBreakpoints): Boolean;
    /// <inheritdoc/>
    function Changed(AKnown: Boolean; const ASeen: TAtlasAnchorFileSeen; ANowHash: Integer): Boolean;
    /// <inheritdoc/>
    function CaseOf(AHasAnchor, AHasStored, AChanged: Boolean): TAtlasAnchorCase;
    /// <inheritdoc/>
    function OutcomeOf(AStep: TAtlasAnchorStep; AExternal, AStored: Boolean): TAtlasAnchorOutcome;
    /// <inheritdoc/>
    function SaveDue(ADirty: Boolean; ANow, ASavedAt, AInterval: UInt64): Boolean;
    /// <inheritdoc/>
    function KeepsOrphan(const AOld: TAtlasAnchorOrphan; const ANew: TAtlasAnchorOrphans): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchors,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorFlow;

{ TAtlasBreakpointAnchorsLogic }

function TAtlasBreakpointAnchorsLogic.IsExternal(AKnown, ADiskChanged: Boolean; AOldLines, ANewLines: Integer): Boolean;
begin
  Result := TAtlasBreakpointAnchors.IsExternal(AKnown, ADiskChanged, AOldLines, ANewLines);
end;

function TAtlasBreakpointAnchorsLogic.Ordered(AValue: TAtlasAnchorMoves): TAtlasAnchorMoves;
begin
  Result := TAtlasBreakpointAnchors.Ordered(AValue);
end;

function TAtlasBreakpointAnchorsLogic.Reversed(AValue: TAtlasAnchorMoves): TAtlasAnchorMoves;
begin
  Result := TAtlasBreakpointAnchors.Reversed(AValue);
end;

function TAtlasBreakpointAnchorsLogic.NewText(AValue: string): IAtlasAnchorText;
begin
  Result := TAtlasAnchorText.Create(AValue);
end;

function TAtlasBreakpointAnchorsLogic.Key(const AFileName: string; ALine: Integer): string;
begin
  Result := TAtlasBreakpointAnchors.Key(AFileName, ALine);
end;

function TAtlasBreakpointAnchorsLogic.ToJson(AValue: TAtlasAnchoredBreakpoints): string;
begin
  Result := TAtlasBreakpointAnchors.ToJson(AValue);
end;

function TAtlasBreakpointAnchorsLogic.Parse(const AJson: string; out AItems: TAtlasAnchoredBreakpoints): Boolean;
begin
  Result := TAtlasBreakpointAnchors.Parse(AJson, AItems);
end;

function TAtlasBreakpointAnchorsLogic.Changed(AKnown: Boolean; const ASeen: TAtlasAnchorFileSeen;
  ANowHash: Integer): Boolean;
begin
  Result := TAtlasBreakpointAnchorFlow.Changed(AKnown, ASeen, ANowHash);
end;

function TAtlasBreakpointAnchorsLogic.CaseOf(AHasAnchor, AHasStored, AChanged: Boolean): TAtlasAnchorCase;
begin
  Result := TAtlasBreakpointAnchorFlow.CaseOf(AHasAnchor, AHasStored, AChanged);
end;

function TAtlasBreakpointAnchorsLogic.OutcomeOf(AStep: TAtlasAnchorStep;
  AExternal, AStored: Boolean): TAtlasAnchorOutcome;
begin
  Result := TAtlasBreakpointAnchorFlow.OutcomeOf(AStep, AExternal, AStored);
end;

function TAtlasBreakpointAnchorsLogic.SaveDue(ADirty: Boolean; ANow, ASavedAt, AInterval: UInt64): Boolean;
begin
  Result := TAtlasBreakpointAnchorFlow.SaveDue(ADirty, ANow, ASavedAt, AInterval);
end;

function TAtlasBreakpointAnchorsLogic.KeepsOrphan(const AOld: TAtlasAnchorOrphan;
  const ANew: TAtlasAnchorOrphans): Boolean;
begin
  Result := TAtlasBreakpointAnchorFlow.KeepsOrphan(AOld, ANew);
end;

end.
