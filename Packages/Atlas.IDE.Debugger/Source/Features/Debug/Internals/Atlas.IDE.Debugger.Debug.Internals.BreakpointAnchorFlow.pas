/// <summary>Entscheidungen der mitwandernden Haltepunkte (#841) außerhalb von Anker und Suche, ohne IDE prüfbar
/// (#1967).</summary>
/// <remarks>
/// Ob sich eine Datei geändert hat, was mit dem Haltepunkt einer Zeile geschieht, was nach dem Nachziehen gilt, wann
/// gespeichert wird und welche alten Verwaisten bleiben. Den Durchlauf führt
/// Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorStore, Debugger und Editor fragt
/// Atlas.IDE.Debugger.Debug.Hosting.BreakpointAnchors.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchorFlow;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointAnchors,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointAnchors;

type
  /// <summary>Zuletzt gesehener Stand einer Datei.</summary>
  TAtlasAnchorFileSeen = record
    Hash: Integer;
    Age: TDateTime;
    LineCount: Integer;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Haltepunkt einer Zeile: gespeicherter Anker einer früheren Sitzung (immer nachziehen), neuer
  /// Haltepunkt (Anker merken), Datei unverändert (Anker bleibt), Datei geändert (nachziehen).</summary>
  TAtlasAnchorCase = (Stored, Added, Unchanged, Follow);
  /// <summary>Nach dem Nachziehen: Anker an der Zeile neu nehmen, Haltepunkt verschieben, verwaist.</summary>
  TAtlasAnchorOutcome = (Recapture, Move, Orphan);
  {$SCOPEDENUMS OFF}

  /// <summary>Entscheidungen des Durchlaufs; hält keinen Zustand.</summary>
  TAtlasBreakpointAnchorFlow = class
  public
    /// <summary>Text geändert: Datei unbekannt (AKnown False) oder anderer Hash.</summary>
    class function Changed(AKnown: Boolean; const ASeen: TAtlasAnchorFileSeen; ANowHash: Integer): Boolean; static;
    /// <summary>Fall des Haltepunkts: AHasAnchor aus diesem Lauf, AHasStored aus der Datei, AChanged wie Changed.
    /// </summary>
    class function CaseOf(AHasAnchor, AHasStored, AChanged: Boolean): TAtlasAnchorCase; static;
    /// <summary>Was nach Follow gilt: Verschieben und Verwaisen nur bei einer Änderung außerhalb (AExternal) oder
    /// für einen gespeicherten Anker (AStored).</summary>
    class function OutcomeOf(AStep: TAtlasAnchorStep; AExternal, AStored: Boolean): TAtlasAnchorOutcome; static;
    /// <summary>Endet eine der Verschiebungen AMoves an ALine?</summary>
    class function HasTarget(const AMoves: TAtlasAnchorMoves; ALine: Integer): Boolean; static;
    /// <summary>Von den möglichen Verschiebungen AMoves einer Datei die, die die IDE schon ausgeführt hat; ALines:
    /// Zeilen der Haltepunkte jetzt. Am Ziel steht ein Haltepunkt, und die alte Zeile ist frei oder selbst Ziel einer
    /// anderen. Je Ziel höchstens eine.</summary>
    class function CarriedOf(const AMoves: TAtlasAnchorMoves; const ALines: TArray<Integer>): TAtlasAnchorMoves;
      static;
    /// <summary>Speichern fällig: Änderungen (ADirty) und mindestens AInterval ms seit dem letzten Speichern.</summary>
    class function SaveDue(ADirty: Boolean; ANow, ASavedAt, AInterval: UInt64): Boolean; static;
    /// <summary>Bleibt der alte Verwaiste AOld neben den neuen ANew (nicht wieder darunter)?</summary>
    class function KeepsOrphan(const AOld: TAtlasAnchorOrphan; const ANew: TAtlasAnchorOrphans): Boolean; static;
    /// <summary>Neue Liste der Verwaisten: alte aus AOld, die nicht auch in ANew stehen und deren Haltepunkt noch
    /// besteht (AExists), dann die neuen.</summary>
    class function MergeOrphans(const AOld, ANew: TAtlasAnchorOrphans;
      const AExists: TAtlasAnchorOrphanTest): TAtlasAnchorOrphans; static;
  end;

implementation

/// <summary>Steht ALine in ALines?</summary>
function HasLine(const ALines: TArray<Integer>; ALine: Integer): Boolean;
var
  mLine: Integer;
begin
  for mLine in ALines do
  begin
    if mLine = ALine then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TAtlasBreakpointAnchorFlow }

class function TAtlasBreakpointAnchorFlow.Changed(AKnown: Boolean; const ASeen: TAtlasAnchorFileSeen;
  ANowHash: Integer): Boolean;
begin
  Result := not AKnown or (ASeen.Hash <> ANowHash);
end;

class function TAtlasBreakpointAnchorFlow.CaseOf(AHasAnchor, AHasStored, AChanged: Boolean): TAtlasAnchorCase;
begin
  if not AHasAnchor and AHasStored then
  begin
    Result := TAtlasAnchorCase.Stored;
  end
  else if not AHasAnchor then
  begin
    Result := TAtlasAnchorCase.Added;
  end
  else if not AChanged then
  begin
    Result := TAtlasAnchorCase.Unchanged;
  end
  else
  begin
    Result := TAtlasAnchorCase.Follow;
  end;
end;

class function TAtlasBreakpointAnchorFlow.OutcomeOf(AStep: TAtlasAnchorStep; AExternal,
  AStored: Boolean): TAtlasAnchorOutcome;
begin
  if (AStep = TAtlasAnchorStep.Keep) or not (AExternal or AStored) then
  begin
    Result := TAtlasAnchorOutcome.Recapture;
  end
  else if AStep = TAtlasAnchorStep.Move then
  begin
    Result := TAtlasAnchorOutcome.Move;
  end
  else
  begin
    Result := TAtlasAnchorOutcome.Orphan;
  end;
end;

class function TAtlasBreakpointAnchorFlow.HasTarget(const AMoves: TAtlasAnchorMoves; ALine: Integer): Boolean;
var
  mMove: TAtlasAnchorMove;
begin
  for mMove in AMoves do
  begin
    if mMove.ToLine = ALine then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasBreakpointAnchorFlow.CarriedOf(const AMoves: TAtlasAnchorMoves;
  const ALines: TArray<Integer>): TAtlasAnchorMoves;
var
  mMove: TAtlasAnchorMove;
  mBefore: TAtlasAnchorMoves;
begin
  Result := nil;
  for mMove in AMoves do
  begin
    if HasLine(ALines, mMove.ToLine) and not HasTarget(Result, mMove.ToLine) then
    begin
      Result := Result + [mMove];
    end;
  end;
  // Fällt eine weg, kann die nächste ihre Erklärung für die belegte alte Zeile verlieren: bis nichts mehr wegfällt.
  repeat
    mBefore := Result;
    Result := nil;
    for mMove in mBefore do
    begin
      if not HasLine(ALines, mMove.FromLine) or HasTarget(mBefore, mMove.FromLine) then
      begin
        Result := Result + [mMove];
      end;
    end;
  until Length(Result) = Length(mBefore);
end;

class function TAtlasBreakpointAnchorFlow.SaveDue(ADirty: Boolean; ANow, ASavedAt, AInterval: UInt64): Boolean;
begin
  Result := ADirty and (ANow - ASavedAt >= AInterval);
end;

class function TAtlasBreakpointAnchorFlow.KeepsOrphan(const AOld: TAtlasAnchorOrphan;
  const ANew: TAtlasAnchorOrphans): Boolean;
var
  mNew: TAtlasAnchorOrphan;
begin
  for mNew in ANew do
  begin
    if TAtlasBreakpointAnchors.Key(mNew.Item.FileName, mNew.Item.Line) =
      TAtlasBreakpointAnchors.Key(AOld.Item.FileName, AOld.Item.Line) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

class function TAtlasBreakpointAnchorFlow.MergeOrphans(const AOld, ANew: TAtlasAnchorOrphans;
  const AExists: TAtlasAnchorOrphanTest): TAtlasAnchorOrphans;
var
  mOld: TAtlasAnchorOrphan;
begin
  Result := nil;
  for mOld in AOld do
  begin
    if KeepsOrphan(mOld, ANew) and AExists(mOld) then
    begin
      Result := Result + [mOld];
    end;
  end;
  Result := Result + ANew;
end;

end.
