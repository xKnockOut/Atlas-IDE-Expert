/// <summary>Geänderte Mitglieder in der Gliederung: welche Einträge gegenüber der Vergleichsbasis neu oder geändert
/// sind.</summary>
/// <remarks>
/// Geänderte Mitglieder in der Gliederung (#2576), ohne VCL und Open Tools API:
/// - Build ordnet die Blöcke der Änderungsmarken (#507) den Einträgen zu. Ein Mitglied umfasst den Bereich seiner
///   Deklaration und den seines Rumpfs, wie der Server sie meldet, also ohne Kommentare und Attribute darüber: neu,
///   wenn alle Zeilen beider Bereiche hinzugefügt sind, geändert, wenn mindestens eine hinzugefügt oder geändert ist
///   oder innerhalb gelöscht wurde. Ein Typ trägt die Marke für alles in seinem Bereich und die Rümpfe seiner
///   Mitglieder.
/// - Gelöschte Zeilen im Bereich eines Typs außerhalb seiner Mitglieder zählen beim innersten Typ; Rows hängt dafür
///   nach seinen eigenen Mitgliedern die Zeile „Zeilen gelöscht (n)“ an. Löschungen zwischen Rümpfen im
///   implementation-Teil gehören zu keinem Eintrag.
/// - Grenzt eine Löschung an eine geänderte Zeile, meldet der Vergleich einen geänderten Block mit mehr früheren als
///   neuen Zeilen. Was zu viel ist, zählt ebenso beim Typ, außer der Block liegt ganz in einem mehrzeiligen Mitglied.
/// - Aligned rückt die Blöcke vorher an die Grenzen der Methoden: Ein Zeilenvergleich darf eine neue Methode auch
///   vom „end;“ der Methode darüber bis zu ihrem „begin“ melden, dann wären beide geändert statt eine neu. Dasselbe
///   gilt, wenn er sie mit einer geänderten Zeile davor zu einem Block verbindet.
/// - TAtlasOutlineChangeFollower fragt den Vergleich im Takt der Gliederung, weil es keine Meldung über einen neuen
///   gibt, und sagt, wann er sich geändert hat.
/// - Own nennt die Treffer für den Filter „Nur geänderte“: bei Typen nur, was nicht schon ein Mitglied zeigt.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.ChangePlan;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Editor.Outline.Hosting.InheritedPlan;

type
  /// <summary>Änderungen einer Gliederung, je Knoten; alle Felder leer ohne Vergleichsstand.</summary>
  TAtlasOutlineChangeSet = record
    /// <summary>Punkt vor dem Namen.</summary>
    Marks: TArray<TAtlasOutlineChange>;
    /// <summary>Selbst geändert: Treffer des Filters „Nur geänderte“.</summary>
    Own: TArray<Boolean>;
    /// <summary>Je Typ: gelöschte Zeilen außerhalb seiner Mitglieder; sonst 0.</summary>
    Deleted: TArray<Integer>;
  end;

  /// <summary>Zuordnung der geänderten Zeilen zu den Einträgen der Gliederung und ihre Zeilen in der Liste.</summary>
  TAtlasOutlineChangePlan = class
  public
    /// <summary>AChanges mit hinzugefügten und gelöschten Blöcken so weit unten, wie derselbe Vergleich es zulässt;
    /// ein geänderter Block gibt dabei seine überzähligen Zeilen ab, wenn sie sich verschieben lassen. ALines sind
    /// die Zeilen des Puffers.</summary>
    class function Aligned(const AChanges: TAtlasLineChangeList; const ALines: TArray<string>):
      TAtlasLineChangeList; static;
    /// <summary>Änderungen AChanges (Zeilen des Puffers) auf die Knoten ANodes verteilt.</summary>
    class function Build(const ANodes: TAtlasOutlineNodes; const AChanges: TAtlasLineChangeList):
      TAtlasOutlineChangeSet; static;
    /// <summary>Trägt die Marken aus ASet in die Einträge der Zeilen ARows ein; Verweise und Zeilen ohne Knoten
    /// bleiben ohne Punkt.</summary>
    class procedure Mark(const ARows: TArray<TAtlasOutlineRow>; const ASet: TAtlasOutlineChangeSet); static;
    /// <summary>ARows mit Marken und den Zeilen „Zeilen gelöscht (n)“ unter ihren Typen; deren Beschreibungen kommen
    /// zu AExtras dazu.</summary>
    class function Rows(const ARows: TArray<TAtlasOutlineRow>; const ASet: TAtlasOutlineChangeSet;
      var AExtras: TAtlasOutlineExtraRows): TArray<TAtlasOutlineRow>; static;
    /// <summary>Zeigt die Liste mit beiden Ständen dieselben Zeilen, höchstens mit anderen Punkten? AOnlyChanged: Der
    /// Filter „Nur geänderte“ gilt.</summary>
    class function SameRows(const ALeft, ARight: TAtlasOutlineChangeSet; AOnlyChanged: Boolean): Boolean; static;
  end;

  /// <summary>Letzter Vergleichsstand der gezeigten Datei; leer (Default) ohne.</summary>
  TAtlasOutlineChangeFollower = record
  private
    FFileName: string;
    FKnown: Boolean;
    /// <summary>Änderungen, wie zuletzt geliefert; nur zum Vergleich mit dem nächsten Takt.</summary>
    FDelivered: TAtlasLineChangeList;
    /// <summary>Text, an dem FChanges ausgerichtet ist.</summary>
    FText: string;
    FChanges: TAtlasLineChangeList;
    /// <summary>Im letzten Takt fehlten die Änderungen zum ersten Mal.</summary>
    FGone: Boolean;
    /// <summary>Vergisst den Stand; True, wenn es einen gab.</summary>
    function Forget: Boolean;
    /// <summary>Übernimmt AKnown und die gelieferten Änderungen ADelivered für den Text AText mit den Zeilen
    /// ALines.</summary>
    procedure Take(AKnown: Boolean; const ADelivered: TAtlasLineChangeList; const AText: string;
      const ALines: TArray<string>);
  public
    /// <summary>Ein Takt: fragt ASource nach dem Vergleich zu AFileName; AText ist der Text, zu dem die Knoten gehören.
    /// True, wenn sich der Stand geändert hat. Ohne ASource (Marken aus) und bei einer anderen Datei verfällt der
    /// alte sofort. Leere und fehlende Änderungen gelten erst beim zweiten Takt in Folge, weil der Vergleich beim
    /// Laden der Vergleichsbasis kurz leer ist; Änderungen zu einem Text mit anderer Zeilenzahl warten. Ein neuer
    /// Text richtet auch dieselben Änderungen neu aus: Der Vergleich ist oft vor den Knoten fertig.</summary>
    function Follow(const ASource: IAtlasLineChangesLookup; const AFileName, AText: string): Boolean;
    /// <summary>Gibt es einen Vergleich, auch ohne Unterschied?</summary>
    property Known: Boolean read FKnown;
    /// <summary>Änderungen für TAtlasOutlineChangePlan.Build (Aligned).</summary>
    property Changes: TAtlasLineChangeList read FChanges;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.IDE.Editor.Outline.Hosting.Texts;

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
    function MarkOf(AFirst, ALast: Integer): TAtlasOutlineChange;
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
function Combined(ALeft, ARight: TAtlasOutlineChange): TAtlasOutlineChange;
begin
  Result := ALeft;
  if ALeft <> ARight then
  begin
    Result := TAtlasOutlineChange.Modified;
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

function TChangedLines.MarkOf(AFirst, ALast: Integer): TAtlasOutlineChange;
var
  mAdded, mTouched, mDeleted: Integer;
begin
  mAdded := FAdded[ALast + 1] - FAdded[AFirst];
  mTouched := FTouched[ALast + 1] - FTouched[AFirst];
  mDeleted := FDeleted[ALast + 1] - FDeleted[AFirst + 1];
  Result := TAtlasOutlineChange.Modified;
  if (mTouched = 0) and (mDeleted = 0) then
  begin
    Result := TAtlasOutlineChange.None;
  end
  else if (mAdded = ALast - AFirst + 1) and (mDeleted = 0) then
  begin
    Result := TAtlasOutlineChange.Added;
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
    function RangeMark(ANode: Integer): TAtlasOutlineChange;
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

function TChangeSetBuilder.RangeMark(ANode: Integer): TAtlasOutlineChange;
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
        TAtlasOutlineChange.None;
    end
    else
    begin
      FSet.Own[mIndex] := FSet.Marks[mIndex] <> TAtlasOutlineChange.None;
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

class function TAtlasOutlineChangePlan.Aligned(const AChanges: TAtlasLineChangeList;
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

class function TAtlasOutlineChangePlan.Build(const ANodes: TAtlasOutlineNodes; const AChanges: TAtlasLineChangeList):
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

class procedure TAtlasOutlineChangePlan.Mark(const ARows: TArray<TAtlasOutlineRow>;
  const ASet: TAtlasOutlineChangeSet);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ARows) do
  begin
    ARows[mIndex].Change := TAtlasOutlineChange.None;
    if (ARows[mIndex].Kind = TAtlasOutlineRowKind.Node) and (ARows[mIndex].Node <= High(ASet.Marks)) then
    begin
      ARows[mIndex].Change := ASet.Marks[ARows[mIndex].Node];
    end;
  end;
end;

/// <summary>Beschreibung der Zeile „Zeilen gelöscht (n)“ unter dem Typ ATypeNode.</summary>
function DeletedExtra(ATypeNode, ACount: Integer): TAtlasOutlineExtraRow;
begin
  Result := Default(TAtlasOutlineExtraRow);
  Result.Style := TAtlasOutlineExtraStyle.Deleted;
  Result.Text := TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDeletedLines, [ACount]);
  Result.TypeNode := ATypeNode;
end;

/// <summary>Stelle hinter den eigenen Mitgliedern des Typs in Zeile AIndex, vor seinen geerbten Zeilen.</summary>
function BehindMembers(ARows: TList<TAtlasOutlineRow>; AIndex: Integer): Integer;
begin
  Result := AIndex + 1;
  while (Result < ARows.Count) and (ARows[Result].Depth > ARows[AIndex].Depth) and
    not ((ARows[Result].Kind = TAtlasOutlineRowKind.Extra) and (ARows[Result].Node = ARows[AIndex].Node)) do
  begin
    Inc(Result);
  end;
end;

class function TAtlasOutlineChangePlan.Rows(const ARows: TArray<TAtlasOutlineRow>;
  const ASet: TAtlasOutlineChangeSet; var AExtras: TAtlasOutlineExtraRows): TArray<TAtlasOutlineRow>;
var
  mRows: TList<TAtlasOutlineRow>;
  mRow: TAtlasOutlineRow;
  mIndex: Integer;
begin
  mRows := TList<TAtlasOutlineRow>.Create;
  try
    mRows.AddRange(ARows);
    // Von unten: Ein verschachtelter Typ am Ende seines Typs bekommt seinen Hinweis vor diesem.
    for mIndex := High(ARows) downto 0 do
    begin
      mRow := ARows[mIndex];
      if (mRow.Kind <> TAtlasOutlineRowKind.Node) or (mRow.Node > High(ASet.Deleted)) or
        (ASet.Deleted[mRow.Node] = 0) then
      begin
        Continue;
      end;
      AExtras := AExtras + [DeletedExtra(mRow.Node, ASet.Deleted[mRow.Node])];
      mRow.Kind := TAtlasOutlineRowKind.Extra;
      mRow.Extra := High(AExtras);
      mRow.Depth := mRow.Depth + 1;
      mRow.Matched := True;
      mRows.Insert(BehindMembers(mRows, mIndex), mRow);
    end;
    Result := mRows.ToArray;
  finally
    mRows.Free;
  end;
  Mark(Result, ASet);
end;

class function TAtlasOutlineChangePlan.SameRows(const ALeft, ARight: TAtlasOutlineChangeSet;
  AOnlyChanged: Boolean): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(ALeft.Marks) = Length(ARight.Marks);
  mIndex := 0;
  while Result and (mIndex <= High(ALeft.Marks)) do
  begin
    Result := (ALeft.Deleted[mIndex] = ARight.Deleted[mIndex]) and (not AOnlyChanged or
      (ALeft.Own[mIndex] = ARight.Own[mIndex]));
    Inc(mIndex);
  end;
end;

{ TAtlasOutlineChangeFollower }

/// <summary>Sind es dieselben Zeilen?</summary>
function SameLines(const ALeft, ARight: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(ALeft) = Length(ARight);
  mIndex := 0;
  while Result and (mIndex <= High(ALeft)) do
  begin
    Result := ALeft[mIndex] = ARight[mIndex];
    Inc(mIndex);
  end;
end;

/// <summary>Nennen beide Listen dieselben Blöcke?</summary>
function SameChanges(const ALeft, ARight: TAtlasLineChangeList): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(ALeft) = Length(ARight);
  mIndex := 0;
  while Result and (mIndex <= High(ALeft)) do
  begin
    Result := (ALeft[mIndex].Kind = ARight[mIndex].Kind) and (ALeft[mIndex].Line = ARight[mIndex].Line) and
      (ALeft[mIndex].Count = ARight[mIndex].Count) and (ALeft[mIndex].OldLine = ARight[mIndex].OldLine) and
      SameLines(ALeft[mIndex].OldLines, ARight[mIndex].OldLines);
    Inc(mIndex);
  end;
end;

/// <summary>Vergleich von ASource zu AFileName; False ohne angemeldete Marken oder ohne Vergleich, AChanges ist dann
/// leer.</summary>
function Ask(const ASource: IAtlasLineChangesLookup; const AFileName: string; out AChanges: TAtlasLineChangeList;
  out ALineCount: Integer): Boolean;
var
  mMarks: IAtlasLineChanges;
begin
  AChanges := nil;
  ALineCount := 0;
  mMarks := ASource.Current;
  Result := (mMarks <> nil) and mMarks.Snapshot(AFileName, AChanges, ALineCount);
  if not Result then
  begin
    AChanges := nil;
  end;
end;

function TAtlasOutlineChangeFollower.Forget: Boolean;
begin
  Result := FKnown;
  Self := Default(TAtlasOutlineChangeFollower);
end;

procedure TAtlasOutlineChangeFollower.Take(AKnown: Boolean; const ADelivered: TAtlasLineChangeList;
  const AText: string; const ALines: TArray<string>);
begin
  FKnown := AKnown;
  FDelivered := ADelivered;
  FText := AText;
  FChanges := TAtlasOutlineChangePlan.Aligned(ADelivered, ALines);
end;

function TAtlasOutlineChangeFollower.Follow(const ASource: IAtlasLineChangesLookup; const AFileName,
  AText: string): Boolean;
var
  mChanges: TAtlasLineChangeList;
  mLines: TArray<string>;
  mCount: Integer;
  mKnown, mGone, mReady: Boolean;
begin
  Result := False;
  if (ASource = nil) or not TPathKeys.Same(AFileName, FFileName) then
  begin
    Result := Forget;
    FFileName := AFileName;
  end;
  if ASource = nil then
  begin
    Exit;
  end;
  mKnown := Ask(ASource, AFileName, mChanges, mCount);
  mGone := FGone;
  FGone := False;
  if (mKnown = FKnown) and SameChanges(mChanges, FDelivered) and ((mChanges = nil) or (AText = FText)) then
  begin
    Exit;
  end;
  mLines := nil;
  if mChanges = nil then
  begin
    FGone := not mGone;
    mReady := mGone;
  end
  else
  begin
    mLines := TTextLines.SplitLines(AText);
    mReady := Length(mLines) = mCount;
  end;
  if mReady then
  begin
    Take(mKnown, mChanges, AText, mLines);
    Result := True;
  end;
end;

end.
