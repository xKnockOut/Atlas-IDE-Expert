/// <summary>Geänderte Mitglieder in der Gliederung: welche Einträge gegenüber der Vergleichsbasis neu oder geändert
/// sind.</summary>
/// <remarks>
/// Geänderte Mitglieder in der Gliederung (#2576), ohne VCL und Open Tools API:
/// - Build ordnet die Blöcke der Änderungsmarken (#507) den Einträgen zu. Ein Mitglied umfasst den Bereich seiner
///   Deklaration und den seines Rumpfs, wie der Server sie meldet, also ohne Kommentare und Attribute darüber: neu,
///   wenn alle Zeilen beider Bereiche hinzugefügt sind, geändert, wenn mindestens eine hinzugefügt oder geändert ist
///   oder innerhalb gelöscht wurde. Ein Typ trägt die Marke für alles in seinem Bereich und die Rümpfe seiner
///   Mitglieder.
/// - Gelöschte Zeilen im Bereich eines Typs außerhalb seiner Mitglieder zählen beim innersten Typ.
///   Löschungen zwischen Rümpfen im implementation-Teil gehören zu keinem Eintrag.
/// - Grenzt eine Löschung an eine geänderte Zeile, meldet der Vergleich einen geänderten Block mit mehr früheren als
///   neuen Zeilen. Was zu viel ist, zählt ebenso beim Typ, außer der Block liegt ganz in einem mehrzeiligen Mitglied.
/// - Aligned rückt die Blöcke vorher an die Grenzen der Methoden: Ein Zeilenvergleich darf eine neue Methode auch
///   vom „end;“ der Methode darüber bis zu ihrem „begin“ melden, dann wären beide geändert statt eine neu. Dasselbe
///   gilt, wenn er sie mit einer geänderten Zeile davor zu einem Block verbindet.
/// - Own nennt die Treffer für den Filter „Nur geänderte“: bei Typen nur, was nicht schon ein Mitglied zeigt.</remarks>
unit Atlas.IDE.Editor.Outline.Internals.ChangePlan;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Outline.Contract,
  Atlas.IDE.Editor.Outline.Contract.Changes;

type
  /// <summary>Rechnung der geänderten Mitglieder; ohne Zustand.</summary>
  TAtlasOutlineChangePlan = class(TInterfacedObject, IAtlasOutlineChangePlan)
  public
    /// <inheritdoc/>
    function Aligned(const AChanges: TAtlasLineChangeList; const ALines: TArray<string>): TAtlasLineChangeList;
    /// <inheritdoc/>
    function Build(const ANodes: TAtlasOutlineNodes; const AChanges: TAtlasLineChangeList): TAtlasOutlineChangeSet;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Outline.Model;

const
  /// <summary>Zeile bzw. Fuge ohne umgebenden Typ oder innerhalb eines Mitglieds.</summary>
  cNoOwner = -1;

type
  /// <summary>Geänderte Zeilen als laufende Summen (Index N: Anzahl über der Zeile N), damit die Marke eines Bereichs
  /// ohne Schleife über alle Änderungen zu haben ist.</summary>
  TChangedLines = record
  private
    /// <summary>Hinzugefügte Zeilen.</summary>
    FAdded: TArray<Integer>;
    /// <summary>Hinzugefügte und geänderte Zeilen.</summary>
    FTouched: TArray<Integer>;
    /// <summary>Löschungen vor der Zeile.</summary>
    FDeleted: TArray<Integer>;
  public
    /// <summary>Summen über die ersten ACount Zeilen; Änderungen dahinter entfallen.</summary>
    class function From(const AChanges: TAtlasLineChangeList; ACount: Integer): TChangedLines; static;
    /// <summary>Marke der Zeilen AFirst bis ALast (einschließlich); eine Löschung vor AFirst liegt davor.</summary>
    function MarkOf(AFirst, ALast: Integer): TAtlasOutlineNodeChange;
  end;

/// <summary>Letzte Zeile des Knotens ANode (Ende ist ausschließlich).</summary>
function LastLine(const ANode: TAtlasOutlineNode): Integer;
begin
  Result := ANode.EndLine;
  if (ANode.EndCharacter = 0) and (ANode.EndLine > ANode.StartLine) then
  begin
    Dec(Result);
  end;
end;

/// <summary>Trägt der Knoten AIndex eine Marke: Eintrag der Liste oder lokale Routine, kein Abschnitt?</summary>
function CarriesMark(const ANodes: TAtlasOutlineNodes; AIndex: Integer): Boolean;
begin
  Result := not TAtlasOutline.IsSection(ANodes[AIndex]) and (not ANodes[AIndex].Hidden or
    TAtlasOutline.IsLocalRoutine(ANodes, AIndex));
end;

/// <summary>Ist der Knoten AIndex ein Typ, der in der Liste steht?</summary>
function IsShownType(const ANodes: TAtlasOutlineNodes; AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and not ANodes[AIndex].Hidden and
    (ANodes[AIndex].Category = TAtlasOutlineCategory.TypeDecl);
end;

/// <summary>Gemeinsame Marke zweier Bereiche: neu nur, wenn beide neu sind.</summary>
function Combined(ALeft, ARight: TAtlasOutlineNodeChange): TAtlasOutlineNodeChange;
begin
  Result := ALeft;
  if ALeft <> ARight then
  begin
    Result := TAtlasOutlineNodeChange.Modified;
  end;
end;

{ TChangedLines }

/// <summary>Zählwerte je Zeile in laufende Summen umrechnen.</summary>
procedure SumUp(const ACounts: TArray<Integer>);
var
  mIndex: Integer;
begin
  for mIndex := 1 to High(ACounts) do
  begin
    ACounts[mIndex] := ACounts[mIndex] + ACounts[mIndex - 1];
  end;
end;

class function TChangedLines.From(const AChanges: TAtlasLineChangeList; ACount: Integer): TChangedLines;
var
  mChange: TAtlasLineChange;
  mLine: Integer;
begin
  Result := Default(TChangedLines);
  SetLength(Result.FAdded, ACount + 1);
  SetLength(Result.FTouched, ACount + 1);
  SetLength(Result.FDeleted, ACount + 1);
  for mChange in AChanges do
  begin
    if (mChange.Kind = TAtlasLineChangeKind.Deleted) and (mChange.Line < ACount) then
    begin
      Inc(Result.FDeleted[mChange.Line + 1]);
    end;
    for mLine := mChange.Line to Min(mChange.Line + mChange.Count, ACount) - 1 do
    begin
      Inc(Result.FTouched[mLine + 1]);
      Inc(Result.FAdded[mLine + 1], Ord(mChange.Kind = TAtlasLineChangeKind.Added));
    end;
  end;
  SumUp(Result.FAdded);
  SumUp(Result.FTouched);
  SumUp(Result.FDeleted);
end;

function TChangedLines.MarkOf(AFirst, ALast: Integer): TAtlasOutlineNodeChange;
var
  mAdded, mTouched, mDeleted: Integer;
begin
  mAdded := FAdded[ALast + 1] - FAdded[AFirst];
  mTouched := FTouched[ALast + 1] - FTouched[AFirst];
  mDeleted := FDeleted[ALast + 1] - FDeleted[AFirst + 1];
  Result := TAtlasOutlineNodeChange.Modified;
  if (mTouched = 0) and (mDeleted = 0) then
  begin
    Result := TAtlasOutlineNodeChange.None;
  end
  else if (mAdded = ALast - AFirst + 1) and (mDeleted = 0) then
  begin
    Result := TAtlasOutlineNodeChange.Added;
  end;
end;

type
  /// <summary>Baut die Änderungen einer Gliederung.</summary>
  TChangeSetBuilder = class
  private
    FNodes: TAtlasOutlineNodes;
    FLines: TChangedLines;
    FSet: TAtlasOutlineChangeSet;
    /// <summary>Innerster Typ je Zeile; cNoOwner in einem Mitglied und außerhalb von Typen.</summary>
    FLineOwner: TArray<Integer>;
    /// <summary>Innerster Typ bzw. Mitglied je Fuge über der Zeile (dort steht eine Löschung); cNoOwner außerhalb von
    /// Typen.</summary>
    FGapOwner: TArray<Integer>;
    /// <summary>Marke des Bereichs von ANode.</summary>
    function RangeMark(ANode: Integer): TAtlasOutlineNodeChange;
    /// <summary>Marken der Einträge aus Deklaration und Rumpf.</summary>
    procedure MarkNodes;
    /// <summary>Rümpfe der Mitglieder zählen bei ihren Typen mit; deren Deklarationen liegen schon darin.</summary>
    procedure MarkTypesByBodies;
    /// <summary>FLineOwner und FGapOwner füllen: Eltern stehen vor ihren Kindern, die innersten gelten.</summary>
    procedure FindOwners;
    /// <summary>Liegt AChange ganz im Bereich des Knotens ANode?</summary>
    function Covers(ANode: Integer; const AChange: TAtlasLineChange): Boolean;
    /// <summary>Typ, dem die früheren Zeilen ohne Gegenstück aus AChange fehlen: der innerste an den Fugen des Blocks.
    /// cNoOwner außerhalb von Typen und in einem einzigen Mitglied, das dafür seine Marke trägt.</summary>
    function DeletedOwner(const AChange: TAtlasLineChange): Integer;
    /// <summary>Eigene Änderungen der Typen und die gelöschten Zeilen aus AChange.</summary>
    procedure Assign(const AChange: TAtlasLineChange);
  public
    /// <summary>Verteilt AChanges auf ANodes.</summary>
    constructor Create(const ANodes: TAtlasOutlineNodes; const AChanges: TAtlasLineChangeList);
    /// <summary>Ergebnis.</summary>
    property ChangeSet: TAtlasOutlineChangeSet read FSet;
  end;

constructor TChangeSetBuilder.Create(const ANodes: TAtlasOutlineNodes; const AChanges: TAtlasLineChangeList);
var
  mNode: TAtlasOutlineNode;
  mChange: TAtlasLineChange;
  mCount: Integer;
begin
  inherited Create;
  FNodes := ANodes;
  mCount := 0;
  for mNode in ANodes do
  begin
    mCount := Max(mCount, LastLine(mNode) + 1);
  end;
  FLines := TChangedLines.From(AChanges, mCount);
  SetLength(FSet.Marks, Length(ANodes));
  SetLength(FSet.Own, Length(ANodes));
  SetLength(FSet.Deleted, Length(ANodes));
  SetLength(FLineOwner, mCount);
  SetLength(FGapOwner, mCount);
  MarkNodes;
  MarkTypesByBodies;
  FindOwners;
  for mChange in AChanges do
  begin
    Assign(mChange);
  end;
end;

function TChangeSetBuilder.RangeMark(ANode: Integer): TAtlasOutlineNodeChange;
begin
  Result := FLines.MarkOf(FNodes[ANode].StartLine, LastLine(FNodes[ANode]));
end;

procedure TChangeSetBuilder.MarkNodes;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FNodes) do
  begin
    if not CarriesMark(FNodes, mIndex) then
    begin
      Continue;
    end;
    FSet.Marks[mIndex] := RangeMark(mIndex);
    if FNodes[mIndex].Body >= 0 then
    begin
      FSet.Marks[mIndex] := Combined(FSet.Marks[mIndex], RangeMark(FNodes[mIndex].Body));
    end;
    if IsShownType(FNodes, mIndex) then
    begin
      // Der Kopf des Typs gehört ihm, auch wenn Mitglieder in derselben Zeile stehen.
      FSet.Own[mIndex] := FLines.MarkOf(FNodes[mIndex].StartLine, FNodes[mIndex].StartLine) <>
        TAtlasOutlineNodeChange.None;
    end
    else
    begin
      FSet.Own[mIndex] := FSet.Marks[mIndex] <> TAtlasOutlineNodeChange.None;
    end;
  end;
end;

procedure TChangeSetBuilder.MarkTypesByBodies;
var
  mIndex, mType: Integer;
begin
  for mIndex := 0 to High(FNodes) do
  begin
    if FNodes[mIndex].Body < 0 then
    begin
      Continue;
    end;
    mType := FNodes[mIndex].Parent;
    while IsShownType(FNodes, mType) do
    begin
      FSet.Marks[mType] := Combined(FSet.Marks[mType], RangeMark(FNodes[mIndex].Body));
      mType := FNodes[mType].Parent;
    end;
  end;
end;

procedure TChangeSetBuilder.FindOwners;
var
  mIndex, mLine, mOwner: Integer;
begin
  for mLine := 0 to High(FLineOwner) do
  begin
    FLineOwner[mLine] := cNoOwner;
    FGapOwner[mLine] := cNoOwner;
  end;
  for mIndex := 0 to High(FNodes) do
  begin
    // Nur Typen und ihre Mitglieder; alles andere hat keinen umgebenden Typ.
    if not IsShownType(FNodes, mIndex) and not IsShownType(FNodes, FNodes[mIndex].Parent) then
    begin
      Continue;
    end;
    mOwner := cNoOwner;
    if IsShownType(FNodes, mIndex) then
    begin
      mOwner := mIndex;
    end;
    FLineOwner[FNodes[mIndex].StartLine] := mOwner;
    for mLine := FNodes[mIndex].StartLine + 1 to LastLine(FNodes[mIndex]) do
    begin
      FLineOwner[mLine] := mOwner;
      FGapOwner[mLine] := mIndex;
    end;
  end;
end;

function TChangeSetBuilder.Covers(ANode: Integer; const AChange: TAtlasLineChange): Boolean;
begin
  Result := (FNodes[ANode].StartLine <= AChange.Line) and
    (AChange.Line + AChange.Count - 1 <= LastLine(FNodes[ANode]));
end;

function TChangeSetBuilder.DeletedOwner(const AChange: TAtlasLineChange): Integer;
var
  mLine, mNode: Integer;
begin
  Result := cNoOwner;
  // Bei einer Löschung ohne neue Zeilen ist es die eine Fuge, in der sie steht.
  for mLine := AChange.Line to Min(AChange.Line + AChange.Count, High(FGapOwner)) do
  begin
    mNode := FGapOwner[mLine];
    if IsShownType(FNodes, mNode) then
    begin
      // Verschachtelte Typen stehen hinter ihren umgebenden.
      Result := Max(Result, mNode);
    end
    else if (mNode <> cNoOwner) and Covers(mNode, AChange) then
    begin
      Exit(cNoOwner);
    end;
  end;
end;

procedure TChangeSetBuilder.Assign(const AChange: TAtlasLineChange);
var
  mLine, mDeleted, mOwner: Integer;
begin
  for mLine := AChange.Line to Min(AChange.Line + AChange.Count, Length(FLineOwner)) - 1 do
  begin
    if FLineOwner[mLine] <> cNoOwner then
    begin
      FSet.Own[FLineOwner[mLine]] := True;
    end;
  end;
  mDeleted := Length(AChange.OldLines) - AChange.Count;
  mOwner := DeletedOwner(AChange);
  if (mDeleted > 0) and (mOwner <> cNoOwner) then
  begin
    FSet.Own[mOwner] := True;
    Inc(FSet.Deleted[mOwner], mDeleted);
  end;
end;

{ TAtlasOutlineChangePlan }

/// <summary>Hinzugefügten Block AChange nach unten rücken, höchstens bis ALimit: Jede übersprungene Zeile gleicht
/// der, die er dafür am Ende bekommt.</summary>
procedure MoveAdded(var AChange: TAtlasLineChange; const ALines: TArray<string>; ALimit: Integer);
begin
  while (AChange.Line + AChange.Count < ALimit) and
    (ALines[AChange.Line] = ALines[AChange.Line + AChange.Count]) do
  begin
    Inc(AChange.Line);
    Inc(AChange.OldLine);
  end;
end;

/// <summary>Löschung AChange nach unten rücken, höchstens bis ALimit: Jede übersprungene Zeile gleicht der ersten
/// gelöschten, die dafür ans Ende kommt.</summary>
procedure MoveDeleted(var AChange: TAtlasLineChange; const ALines: TArray<string>; ALimit: Integer);
var
  mOld: TArray<string>;
  mFirst: Integer;
begin
  mOld := AChange.OldLines;
  if mOld = nil then
  begin
    Exit;
  end;
  mFirst := 0;
  while (AChange.Line < ALimit) and (mOld[mFirst mod Length(mOld)] = ALines[AChange.Line]) do
  begin
    Inc(mFirst);
    Inc(AChange.Line);
    Inc(AChange.OldLine);
  end;
  mFirst := mFirst mod Length(mOld);
  AChange.OldLines := Copy(mOld, mFirst, Length(mOld)) + Copy(mOld, 0, mFirst);
end;

/// <summary>Überzählige Zeilen des geänderten Blocks AChange als hinzugefügten Block ATail abtrennen; False und
/// unverändert, wenn sie sich nicht verschieben lassen und so nichts dafür spricht.</summary>
function SplitTail(var AChange: TAtlasLineChange; const ALines: TArray<string>; ALimit: Integer;
  out ATail: TAtlasLineChange): Boolean;
var
  mReplaced: Integer;
begin
  mReplaced := Length(AChange.OldLines);
  ATail := Default(TAtlasLineChange);
  ATail.Kind := TAtlasLineChangeKind.Added;
  ATail.Line := AChange.Line + mReplaced;
  ATail.Count := AChange.Count - mReplaced;
  ATail.OldLine := AChange.OldLine + mReplaced;
  if ATail.Count > 0 then
  begin
    MoveAdded(ATail, ALines, ALimit);
  end;
  Result := (ATail.Count > 0) and (ATail.Line > AChange.Line + mReplaced);
  if Result then
  begin
    AChange.Count := mReplaced;
  end;
end;

function TAtlasOutlineChangePlan.Aligned(const AChanges: TAtlasLineChangeList;
  const ALines: TArray<string>): TAtlasLineChangeList;
var
  mTail: TAtlasLineChange;
  mIndex, mLimit: Integer;
begin
  Result := Copy(AChanges);
  mLimit := Length(ALines);
  // Von unten, jeder Block höchstens bis zum nächsten.
  for mIndex := High(Result) downto 0 do
  begin
    case Result[mIndex].Kind of
      TAtlasLineChangeKind.Added:
        MoveAdded(Result[mIndex], ALines, mLimit);
      TAtlasLineChangeKind.Deleted:
        MoveDeleted(Result[mIndex], ALines, mLimit);
    else
      if SplitTail(Result[mIndex], ALines, mLimit, mTail) then
      begin
        Insert(mTail, Result, mIndex + 1);
      end;
    end;
    mLimit := Min(mLimit, Result[mIndex].Line);
  end;
end;

function TAtlasOutlineChangePlan.Build(const ANodes: TAtlasOutlineNodes; const AChanges: TAtlasLineChangeList):
  TAtlasOutlineChangeSet;
var
  mBuilder: TChangeSetBuilder;
begin
  mBuilder := TChangeSetBuilder.Create(ANodes, AChanges);
  try
    Result := mBuilder.ChangeSet;
  finally
    mBuilder.Free;
  end;
end;

end.
