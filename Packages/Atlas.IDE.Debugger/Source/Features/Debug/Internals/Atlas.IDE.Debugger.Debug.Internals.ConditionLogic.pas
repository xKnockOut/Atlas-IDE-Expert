/// <summary>Wahrheitswert und Kurzschluss im Baum einer Bedingung, ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Gemeinsam für „Warum bin ich hier?“ (#1878), die Vorhersage (#2169) und „Bedingung beim Halt zerlegen“ (#3927):
///   - and entscheidet ein False, or ein True, xor braucht alle Teile, not kehrt sein Kind um. Atlas rechnet diese
///     Verknüpfungen selbst; bekannt sind nur die Werte der übrigen Teile (Known).
///   - Kurzschluss: Hat ein Geschwister vor einem Teil and bzw. or schon entschieden, ist der Teil samt seinen
///     Kindern nicht nötig.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.ConditionLogic;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.WhyHere;

type
  /// <summary>Teil einer Bedingung, so weit ihn die Logik braucht.</summary>
  TAtlasConditionNode = record
    /// <summary>and, or, xor, not, compare oder value.</summary>
    Kind: string;
    /// <summary>Index des Elternteils, -1 an der Wurzel. Eltern stehen vor ihren Kindern.</summary>
    Parent: Integer;
    /// <summary>Ausgewerteter Wahrheitswert; bei and, or, xor und not ohne Bedeutung.</summary>
    Known: TAtlasWhyHereTruth;
  end;

  /// <summary>Baum einer Bedingung.</summary>
  TAtlasConditionNodes = TArray<TAtlasConditionNode>;

  /// <summary>Rechnet Verknüpfungen aus und erkennt den Kurzschluss.</summary>
  TAtlasConditionLogic = class
  private
    /// <summary>Wahrheitswert einer Verknüpfung: and entscheidet ein False, or ein True, xor braucht alle
    /// Teile.</summary>
    class function LogicalTruth(const ANodes: TAtlasConditionNodes; APart: Integer): TAtlasWhyHereTruth; static;
    /// <summary>Hat in der and/or-Verknüpfung AParent ein Geschwister vor AChild das Ergebnis schon entschieden?
    /// </summary>
    class function ShortCircuited(const ANodes: TAtlasConditionNodes; AParent, AChild: Integer): Boolean; static;
  public
    /// <summary>Wahrheitswert aus dem Text des Debuggers; Unknown, wenn er weder True noch False ist.</summary>
    class function TruthOfText(const AValue: string): TAtlasWhyHereTruth; static;
    /// <summary>AText ohne Leerraum außen, ab AMax Zeichen mit „…“ gekürzt.</summary>
    class function Shorten(const AText: string; AMax: Integer): string; static;
    /// <summary>Verknüpfung, die Atlas selbst ausrechnet (and, or, xor, not)?</summary>
    class function IsJoin(const AKind: string): Boolean; static;
    /// <summary>Kinder des Teils APart, in Reihenfolge.</summary>
    class function ChildrenOf(const ANodes: TAtlasConditionNodes; APart: Integer): TArray<Integer>; static;
    /// <summary>Wahrheitswert des Teils APart (Verknüpfungen aus ihren Teilen gerechnet).</summary>
    class function Truth(const ANodes: TAtlasConditionNodes; APart: Integer): TAtlasWhyHereTruth; static;
    /// <summary>Wird der Teil gebraucht? False, wenn ein Kurzschluss vorher entschieden hat.</summary>
    class function Needed(const ANodes: TAtlasConditionNodes; APart: Integer): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasConditionLogic }

class function TAtlasConditionLogic.LogicalTruth(const ANodes: TAtlasConditionNodes;
  APart: Integer): TAtlasWhyHereTruth;
var
  mKind: string;
  mChild: Integer;
  mTruth: TAtlasWhyHereTruth;
  mDecides, mKeeps: TAtlasWhyHereTruth;
  mAllKnown, mParity: Boolean;
begin
  mKind := ANodes[APart].Kind;
  // and: ein False entscheidet; or: ein True. xor: alle müssen bekannt sein.
  mDecides := TAtlasWhyHereTruth.IsTrue;
  mKeeps := TAtlasWhyHereTruth.IsFalse;
  if mKind = 'and' then
  begin
    mDecides := TAtlasWhyHereTruth.IsFalse;
    mKeeps := TAtlasWhyHereTruth.IsTrue;
  end;
  mAllKnown := True;
  mParity := False;
  for mChild in ChildrenOf(ANodes, APart) do
  begin
    mTruth := Truth(ANodes, mChild);
    if (mKind <> 'xor') and (mTruth = mDecides) then
    begin
      Exit(mDecides);
    end;
    if mTruth = TAtlasWhyHereTruth.Unknown then
    begin
      mAllKnown := False;
    end;
    mParity := mParity xor (mTruth = TAtlasWhyHereTruth.IsTrue);
  end;
  Result := TAtlasWhyHereTruth.Unknown;
  if not mAllKnown then
  begin
    Exit;
  end;
  Result := mKeeps;
  if mKind = 'xor' then
  begin
    Result := TAtlasWhyHereTruth.IsFalse;
    if mParity then
    begin
      Result := TAtlasWhyHereTruth.IsTrue;
    end;
  end;
end;

class function TAtlasConditionLogic.ShortCircuited(const ANodes: TAtlasConditionNodes;
  AParent, AChild: Integer): Boolean;
var
  mSibling: Integer;
  mDecides: TAtlasWhyHereTruth;
  mKind: string;
begin
  Result := False;
  mKind := ANodes[AParent].Kind;
  // and entscheidet ein False, or ein True; andere Verknüpfungen werten alles aus.
  if mKind = 'and' then
  begin
    mDecides := TAtlasWhyHereTruth.IsFalse;
  end
  else if mKind = 'or' then
  begin
    mDecides := TAtlasWhyHereTruth.IsTrue;
  end
  else
  begin
    Exit;
  end;
  for mSibling in ChildrenOf(ANodes, AParent) do
  begin
    if (mSibling >= AChild) or Result then
    begin
      Break;
    end;
    Result := Truth(ANodes, mSibling) = mDecides;
  end;
end;

class function TAtlasConditionLogic.TruthOfText(const AValue: string): TAtlasWhyHereTruth;
begin
  Result := TAtlasWhyHereTruth.Unknown;
  if SameText(Trim(AValue), 'True') then
  begin
    Result := TAtlasWhyHereTruth.IsTrue;
  end
  else if SameText(Trim(AValue), 'False') then
  begin
    Result := TAtlasWhyHereTruth.IsFalse;
  end;
end;

class function TAtlasConditionLogic.Shorten(const AText: string; AMax: Integer): string;
begin
  Result := Trim(AText);
  if Length(Result) > AMax then
  begin
    Result := Copy(Result, 1, AMax - 1) + '…';
  end;
end;

class function TAtlasConditionLogic.IsJoin(const AKind: string): Boolean;
begin
  Result := (AKind = 'and') or (AKind = 'or') or (AKind = 'xor') or (AKind = 'not');
end;

class function TAtlasConditionLogic.ChildrenOf(const ANodes: TAtlasConditionNodes; APart: Integer): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := APart + 1 to High(ANodes) do
  begin
    if ANodes[mIndex].Parent = APart then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

class function TAtlasConditionLogic.Truth(const ANodes: TAtlasConditionNodes; APart: Integer): TAtlasWhyHereTruth;
var
  mChildren: TArray<Integer>;
begin
  if ANodes[APart].Kind = 'not' then
  begin
    Result := TAtlasWhyHereTruth.Unknown;
    mChildren := ChildrenOf(ANodes, APart);
    if Length(mChildren) = 1 then
    begin
      case Truth(ANodes, mChildren[0]) of
        TAtlasWhyHereTruth.IsTrue:
          Result := TAtlasWhyHereTruth.IsFalse;
        TAtlasWhyHereTruth.IsFalse:
          Result := TAtlasWhyHereTruth.IsTrue;
      end;
    end;
  end
  else if IsJoin(ANodes[APart].Kind) then
  begin
    Result := LogicalTruth(ANodes, APart);
  end
  else
  begin
    Result := ANodes[APart].Known;
  end;
end;

class function TAtlasConditionLogic.Needed(const ANodes: TAtlasConditionNodes; APart: Integer): Boolean;
var
  mChild, mParent: Integer;
begin
  Result := True;
  mChild := APart;
  mParent := ANodes[APart].Parent;
  while Result and (mParent >= 0) do
  begin
    Result := not ShortCircuited(ANodes, mParent, mChild);
    mChild := mParent;
    mParent := ANodes[mParent].Parent;
  end;
end;

end.
