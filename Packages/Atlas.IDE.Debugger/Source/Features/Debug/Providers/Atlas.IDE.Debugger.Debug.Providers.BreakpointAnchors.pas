/// <summary>Logik der Anker an Haltepunkten für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der Anker an Haltepunkten für das Hosting (#3093): füllt TAtlasBreakpointAnchorsLogic aus
/// Atlas.IDE.Debugger.Debug.Contract.BreakpointAnchors mit der Root
/// (Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchors, Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorFlow) und legt sie in
/// Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.BreakpointAnchors;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointAnchors;

/// <summary>Logik aus Root.</summary>
function BreakpointAnchorsLogic: TAtlasBreakpointAnchorsLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseBreakpointAnchorsLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseBreakpointAnchorsLogic;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchors,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorFlow;

/// <summary>Teile aus TAtlasBreakpointAnchors: Text, Schlüssel, Verschiebungen und Ablage.</summary>
procedure AddAnchors(var ALogic: TAtlasBreakpointAnchorsLogic);
begin
  ALogic.IsExternal :=
    function(AKnown, ADiskChanged: Boolean; AOldLines, ANewLines: Integer): Boolean
    begin
      Result := TAtlasBreakpointAnchors.IsExternal(AKnown, ADiskChanged, AOldLines, ANewLines);
    end;
  ALogic.Ordered :=
    function(AValue: TAtlasAnchorMoves): TAtlasAnchorMoves
    begin
      Result := TAtlasBreakpointAnchors.Ordered(AValue);
    end;
  ALogic.Reversed :=
    function(AValue: TAtlasAnchorMoves): TAtlasAnchorMoves
    begin
      Result := TAtlasBreakpointAnchors.Reversed(AValue);
    end;
  ALogic.NewText :=
    function(AValue: string): IAtlasAnchorText
    begin
      Result := TAtlasAnchorText.Create(AValue);
    end;
  ALogic.Key :=
    function(const AFileName: string; ALine: Integer): string
    begin
      Result := TAtlasBreakpointAnchors.Key(AFileName, ALine);
    end;
  ALogic.ToJson :=
    function(AValue: TAtlasAnchoredBreakpoints): string
    begin
      Result := TAtlasBreakpointAnchors.ToJson(AValue);
    end;
  ALogic.Parse :=
    function(const AJson: string; out AItems: TAtlasAnchoredBreakpoints): Boolean
    begin
      Result := TAtlasBreakpointAnchors.Parse(AJson, AItems);
    end;
end;

/// <summary>Teile aus TAtlasBreakpointAnchorFlow: Ablauf je Datei.</summary>
procedure AddFlow(var ALogic: TAtlasBreakpointAnchorsLogic);
begin
  ALogic.Changed :=
    function(AKnown: Boolean; const ASeen: TAtlasAnchorFileSeen; ANowHash: Integer): Boolean
    begin
      Result := TAtlasBreakpointAnchorFlow.Changed(AKnown, ASeen, ANowHash);
    end;
  ALogic.CaseOf :=
    function(AHasAnchor, AHasStored, AChanged: Boolean): TAtlasAnchorCase
    begin
      Result := TAtlasBreakpointAnchorFlow.CaseOf(AHasAnchor, AHasStored, AChanged);
    end;
  ALogic.OutcomeOf :=
    function(AStep: TAtlasAnchorStep; AExternal, AStored: Boolean): TAtlasAnchorOutcome
    begin
      Result := TAtlasBreakpointAnchorFlow.OutcomeOf(AStep, AExternal, AStored);
    end;
  ALogic.SaveDue :=
    function(ADirty: Boolean; ANow, ASavedAt, AInterval: UInt64): Boolean
    begin
      Result := TAtlasBreakpointAnchorFlow.SaveDue(ADirty, ANow, ASavedAt, AInterval);
    end;
  ALogic.KeepsOrphan :=
    function(const AOld: TAtlasAnchorOrphan; const ANew: TAtlasAnchorOrphans): Boolean
    begin
      Result := TAtlasBreakpointAnchorFlow.KeepsOrphan(AOld, ANew);
    end;
end;

function BreakpointAnchorsLogic: TAtlasBreakpointAnchorsLogic;
begin
  Result := Default(TAtlasBreakpointAnchorsLogic);
  AddAnchors(Result);
  AddFlow(Result);
end;

procedure UseBreakpointAnchorsLogic;
begin
  TAtlasDebugBreakpointAnchorsSlot.Use(BreakpointAnchorsLogic);
end;

procedure ReleaseBreakpointAnchorsLogic;
begin
  TAtlasDebugBreakpointAnchorsSlot.Release;
end;

end.
