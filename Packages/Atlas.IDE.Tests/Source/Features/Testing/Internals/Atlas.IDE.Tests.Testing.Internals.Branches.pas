/// <summary>Zweigabdeckung ohne VCL und Open Tools API: Zweigziele des Servers und ihre Abdeckung aus dem
/// Zeilenbericht.</summary>
/// <remarks>
/// Zweigabdeckung (#2617) ohne VCL und Open Tools API:
/// - Zweigziele: Antwort des Serverbefehls atlas.server.branches (Atlas.Common.Testing.Branches) als Records. Je
///   if, case, while und repeat nennt der Server die Seiten mit der Zeile ihrer ersten Anweisung und ob die Zeile
///   nur Code dieser Seite enthält (exclusive).
/// - Ableiten: Aus dem Zeilenbericht (HitsAt wie in Atlas.IDE.Tests.Testing.Internals.Coverage) folgt nur, was sich
/// sicher
///   sagen lässt. Eine Seite gilt als nie erreicht, wenn ihre Zeile nur diese Seite enthält und im Bericht null
///   Durchläufe hat, die Bedingung selbst aber lief. Ziele in derselben Zeile wie die Bedingung (if … then Exit;)
///   bleiben ohne Marke, statt falsch zu melden. Lief die Bedingung nie, sagt das schon die rote Zeile.
/// - Lage der Marke: halb gefüllt an der Zeile der Bedingung (if, while, repeat), hohl an der Zeile des case-Zweigs.
/// Texte und Zeichnen liegen in der IDE-Schicht (Atlas.IDE.Tests.Testing.Internals.BranchMarks).</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Branches;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Contract.Marks;

{$SCOPEDENUMS ON}

type
  /// <summary>Art der Verzweigung.</summary>
  TAtlasBranchKind = (IfStatement, CaseStatement, WhileLoop, RepeatLoop);

  /// <summary>Seite einer Verzweigung: then und else von if, ein Zweig bzw. else von case, Rumpf einer Schleife.
  /// </summary>
  TAtlasBranchSide = (ThenPart, ElsePart, CasePart, CaseElsePart, BodyPart);

  TAtlasBranchTarget = record
    Side: TAtlasBranchSide;
    /// <summary>Zeile (ab 0) der ersten Anweisung der Seite.</summary>
    Line: Integer;
    /// <summary>Die else-Seite eines if ohne else (die Anweisung dahinter).</summary>
    Implicit: Boolean;
    /// <summary>Die Zeile enthält nur Code dieser Seite: Der Zeilenbericht sagt, ob die Seite lief.</summary>
    Exclusive: Boolean;
  end;

  TAtlasBranchPoint = record
    Kind: TAtlasBranchKind;
    /// <summary>Zeile (ab 0) der Bedingung.</summary>
    Line: Integer;
    Targets: TArray<TAtlasBranchTarget>;
  end;

  /// <summary>Eine Seite, die im Zeilenbericht nie lief.</summary>
  TAtlasBranchGap = record
    Kind: TAtlasBranchKind;
    Side: TAtlasBranchSide;
    Implicit: Boolean;
    /// <summary>Zeile der Marke (ab 0).</summary>
    Line: Integer;
    Glyph: TAtlasTestBranchGlyph;
  end;

  /// <summary>Durchläufe der Zeile ALine (ab 0); -1 ohne Code oder ohne Bericht.</summary>
  TAtlasBranchHits = reference to function(ALine: Integer): Integer;

  TAtlasBranches = class
  public const
    cCommand = 'atlas.server.branches';
  public
    /// <summary>Argumente des Befehls als JSON-Array: die URI der Unit.</summary>
    class function Arguments(const AUri: string): string; static;
    /// <summary>Antwort lesen. False, wenn sie kein Objekt mit branches ist; unlesbare Einträge fallen weg.
    /// </summary>
    class function Parse(const AJson: string; out APoints: TArray<TAtlasBranchPoint>): Boolean; static;
    /// <summary>Seiten, die nie liefen, nach Zeile sortiert.</summary>
    class function Evaluate(const APoints: TArray<TAtlasBranchPoint>; const AHits: TAtlasBranchHits):
      TArray<TAtlasBranchGap>; static;
    /// <summary>Index der ersten Lücke in der Zeile ALine von AGaps (sortiert wie von Evaluate); -1 ohne.</summary>
    class function FirstAt(const AGaps: TArray<TAtlasBranchGap>; ALine: Integer): Integer; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.Generics.Defaults,
  System.JSON,
  Atlas.Text.Json;

const
  cKindNames: array[TAtlasBranchKind] of string = ('if', 'case', 'while', 'repeat');
  cSideNames: array[TAtlasBranchSide] of string = ('then', 'else', 'case', 'caseElse', 'body');

function KindOf(const AName: string; out AKind: TAtlasBranchKind): Boolean;
var
  mKind: TAtlasBranchKind;
begin
  AKind := TAtlasBranchKind.IfStatement;
  for mKind := Low(TAtlasBranchKind) to High(TAtlasBranchKind) do
  begin
    if cKindNames[mKind] = AName then
    begin
      AKind := mKind;
      Exit(True);
    end;
  end;
  Result := False;
end;

function SideOf(const AName: string; out ASide: TAtlasBranchSide): Boolean;
var
  mSide: TAtlasBranchSide;
begin
  ASide := TAtlasBranchSide.ThenPart;
  for mSide := Low(TAtlasBranchSide) to High(TAtlasBranchSide) do
  begin
    if cSideNames[mSide] = AName then
    begin
      ASide := mSide;
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Ziel aus einem Eintrag von "targets"; False ohne bekannte Seite oder Zeile.</summary>
function TargetOf(AObject: TJSONObject; out ATarget: TAtlasBranchTarget): Boolean;
begin
  ATarget := Default(TAtlasBranchTarget);
  ATarget.Line := TJsonRead.IntOr(AObject, 'line', -1);
  ATarget.Implicit := TJsonRead.Flag(AObject, 'implicit');
  ATarget.Exclusive := TJsonRead.Flag(AObject, 'exclusive');
  Result := SideOf(TJsonRead.Text(AObject, 'side'), ATarget.Side) and (ATarget.Line >= 0);
end;

/// <summary>Verzweigung aus einem Eintrag von "branches"; False ohne bekannte Art oder Zeile.</summary>
function PointOf(AObject: TJSONObject; out APoint: TAtlasBranchPoint): Boolean;
var
  mObject: TJSONObject;
  mTarget: TAtlasBranchTarget;
begin
  APoint := Default(TAtlasBranchPoint);
  APoint.Line := TJsonRead.IntOr(AObject, 'line', -1);
  Result := KindOf(TJsonRead.Text(AObject, 'kind'), APoint.Kind) and (APoint.Line >= 0);
  if not Result then
  begin
    Exit;
  end;
  for mObject in TJsonRead.Objects(AObject, 'targets') do
  begin
    if TargetOf(mObject, mTarget) then
    begin
      APoint.Targets := APoint.Targets + [mTarget];
    end;
  end;
end;

/// <summary>Reihenfolge der Lücken: Zeile, dann Seite und Art, damit sie bei gleicher Zeile eindeutig ist.</summary>
function CompareGaps(const ALeft, ARight: TAtlasBranchGap): Integer;
begin
  Result := ALeft.Line - ARight.Line;
  if Result = 0 then
  begin
    Result := Ord(ALeft.Side) - Ord(ARight.Side);
  end;
  if Result = 0 then
  begin
    Result := Ord(ALeft.Kind) - Ord(ARight.Kind);
  end;
end;

function GapOf(const APoint: TAtlasBranchPoint; const ATarget: TAtlasBranchTarget): TAtlasBranchGap;
begin
  Result := Default(TAtlasBranchGap);
  Result.Kind := APoint.Kind;
  Result.Side := ATarget.Side;
  Result.Implicit := ATarget.Implicit;
  if APoint.Kind = TAtlasBranchKind.CaseStatement then
  begin
    // Ein case-Zweig, der nie lief, trägt die Marke an seiner eigenen Zeile.
    Result.Line := ATarget.Line;
    Result.Glyph := TAtlasTestBranchGlyph.Hollow;
  end
  else
  begin
    Result.Line := APoint.Line;
    Result.Glyph := TAtlasTestBranchGlyph.Half;
  end;
end;

{ TAtlasBranches }

class function TAtlasBranches.Arguments(const AUri: string): string;
begin
  Result := TJsonText.List([AUri]);
end;

class function TAtlasBranches.Parse(const AJson: string; out APoints: TArray<TAtlasBranchPoint>): Boolean;
var
  mRoot, mObject: TJSONObject;
  mPoint: TAtlasBranchPoint;
begin
  APoints := nil;
  mRoot := TJsonRead.ParseObject(AJson);
  if mRoot = nil then
  begin
    Exit(False);
  end;
  try
    Result := TJsonRead.Items(mRoot, 'branches') <> nil;
    if not Result then
    begin
      Exit;
    end;
    for mObject in TJsonRead.Objects(mRoot, 'branches') do
    begin
      if PointOf(mObject, mPoint) then
      begin
        APoints := APoints + [mPoint];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasBranches.Evaluate(const APoints: TArray<TAtlasBranchPoint>; const AHits: TAtlasBranchHits):
  TArray<TAtlasBranchGap>;
var
  mPoint: TAtlasBranchPoint;
  mTarget: TAtlasBranchTarget;
begin
  Result := nil;
  for mPoint in APoints do
  begin
    // Lief die Bedingung nie, sagt das schon die rote Zeile; eine Seitenmarke käme als zweite Aussage dazu.
    if AHits(mPoint.Line) <= 0 then
    begin
      Continue;
    end;
    for mTarget in mPoint.Targets do
    begin
      if mTarget.Exclusive and (AHits(mTarget.Line) = 0) then
      begin
        Result := Result + [GapOf(mPoint, mTarget)];
      end;
    end;
  end;
  TArray.Sort<TAtlasBranchGap>(Result, TComparer<TAtlasBranchGap>.Construct(CompareGaps));
end;

class function TAtlasBranches.FirstAt(const AGaps: TArray<TAtlasBranchGap>; ALine: Integer): Integer;
var
  mLow, mHigh, mMiddle: Integer;
begin
  Result := -1;
  mLow := 0;
  mHigh := High(AGaps);
  while mLow <= mHigh do
  begin
    mMiddle := (mLow + mHigh) div 2;
    if AGaps[mMiddle].Line < ALine then
    begin
      mLow := mMiddle + 1;
    end
    else
    begin
      if AGaps[mMiddle].Line = ALine then
      begin
        Result := mMiddle;
      end;
      mHigh := mMiddle - 1;
    end;
  end;
end;

end.
