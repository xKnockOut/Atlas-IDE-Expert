/// <summary>Atlas-Gliederung in der Strukturansicht der IDE: der Baum aus Abschnitten, Typen, Routinen, uses und
/// Regionen.</summary>
/// <remarks>
/// Atlas-Gliederung in der Strukturansicht der IDE (#2655), ohne VCL und Open Tools API:
/// - Build bildet die Knoten des Gliederungsfensters (Abschnitte, Typen mit Mitgliedern, Routinen) samt den
///   uses-Klauseln mit ihren Units und den {$REGION}-Blöcken auf einen Baum ab. Eine Region nimmt die Knoten auf,
///   deren Anfang in ihr liegt, solange sie selbst im Elternknoten liegt; lokale Routinen bleiben unter ihrer
///   Methode. Kinder stehen in Quelltextreihenfolge.
/// - Je Routine bzw. Methode zählt Build die Befunde in Deklaration und Rumpf und merkt die schwerste Stufe;
///   inaktive Bereiche ({$IFDEF}) zählen nicht. Ohne AFindings bleibt es bei null.
/// - ItemAt sucht für die Einfügemarke den innersten Eintrag; im Rumpf einer Methode ist es ihre Deklaration.
/// - Provide entscheidet nach outline.structureView (replace, fallback, off), ob Atlas den Kontext setzt.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.StructurePlan;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Outline.Model;

type
{$SCOPEDENUMS ON}
  /// <summary>Werte von outline.structureView: Off wie ohne Atlas, Fallback nur ohne Struktur der IDE, Replace
  /// immer für Pascal-Units.</summary>
  TAtlasStructureMode = (Off, Fallback, Replace);
  TAtlasStructureKind = (Section, UsesClause, UsedUnit, TypeDecl, Member, Routine, Region, Other);
{$SCOPEDENUMS OFF}

  TAtlasStructureItem = record
    Caption: string;
    /// <summary>Name ohne Zusatz (Befunde, Art des Typs).</summary>
    Name: string;
    Kind: TAtlasStructureKind;
    /// <summary>Sprungziel, 0-basiert.</summary>
    Line: Integer;
    Character: Integer;
    /// <summary>Bereich der Deklaration, 0-basiert, Ende exklusiv.</summary>
    StartLine: Integer;
    StartCharacter: Integer;
    EndLine: Integer;
    EndCharacter: Integer;
    /// <summary>Rumpf einer Methode; BodyLine -1 ohne.</summary>
    BodyLine: Integer;
    BodyCharacter: Integer;
    BodyEndLine: Integer;
    BodyEndCharacter: Integer;
    Parent: Integer;
    Children: TArray<Integer>;
    Depth: Integer;
    /// <summary>Knoten der Gliederung; -1 bei uses und Regionen.</summary>
    Node: Integer;
    Findings: Integer;
    /// <summary>Schwerste Stufe der Befunde; nur gültig bei Findings > 0.</summary>
    Worst: TAtlasProblemSeverity;
    /// <summary>Anfangs aufgeklappt (Regionen und Units der uses-Klausel nicht).</summary>
    Expanded: Boolean;
  end;

  TAtlasStructureTree = record
    Items: TArray<TAtlasStructureItem>;
    Roots: TArray<Integer>;
  end;

  TAtlasStructureInput = record
    Nodes: TAtlasOutlineNodes;
    Lines: TArray<string>;
    Problems: TArray<TAtlasProblem>;
    /// <summary>outline.structureView.findings und Modul der Probleme vorhanden.</summary>
    Findings: Boolean;
  end;

  TAtlasStructurePlan = class
  public const
    cModeNames: array[TAtlasStructureMode] of string = ('off', 'fallback', 'replace');
    /// <summary>Zeichen vor der Befundzahl.</summary>
    cBadge = #$25B2;
    /// <summary>So lange bleibt die Struktur der IDE leer, bevor fallback übernimmt: DelphiLSP füllt sie nach dem
    /// Öffnen erst nach und nach.</summary>
    cFallbackWaitMs = 2000;
  public
    /// <summary>Wert von outline.structureView; unbekannt gilt fallback.</summary>
    class function ModeOf(const AText: string): TAtlasStructureMode; static;
    /// <summary>Setzt Atlas den Kontext? AIdeRoots: Wurzelknoten des Kontexts der IDE für die Unit; AEmptyMs: so
    /// lange ist er schon leer.</summary>
    class function Provide(AMode: TAtlasStructureMode; AIsPascal: Boolean; AIdeRoots: Integer; AEmptyMs: UInt64):
      Boolean; static;
    /// <summary>Baum der Strukturansicht aus AInput.</summary>
    class function Build(const AInput: TAtlasStructureInput): TAtlasStructureTree; static;
    /// <summary>Innerster Eintrag an der Stelle (0-basiert); -1 außerhalb.</summary>
    class function ItemAt(const ATree: TAtlasStructureTree; ALine, ACharacter: Integer): Integer; static;
    /// <summary>„▲2“ bei Befunden, sonst leer.</summary>
    class function Badge(const AItem: TAtlasStructureItem): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Plugin.Outline.Regions,
  Atlas.Plugin.Editor.Sections;

const
  /// <summary>Schlüsselwort der Klausel; Delphi-Syntax, nicht übersetzt.</summary>
  cUsesCaption = 'uses';
  cRegionCaption = '{$REGION ''%s''}';
  cRegionEmpty = '{$REGION}';
  /// <summary>Letztes ASCII-Zeichen; alles darüber zählt in Namen als Buchstabe.</summary>
  cLastAscii = 127;

function Before(ALine, ACharacter, AOtherLine, AOtherCharacter: Integer): Boolean;
begin
  Result := (ALine < AOtherLine) or ((ALine = AOtherLine) and (ACharacter < AOtherCharacter));
end;

function InRange(ALine, ACharacter, AStartLine, AStartCharacter, AEndLine, AEndCharacter: Integer): Boolean;
begin
  Result := not Before(ALine, ACharacter, AStartLine, AStartCharacter) and
    Before(ALine, ACharacter, AEndLine, AEndCharacter);
end;

function Contains(const AItem: TAtlasStructureItem; ALine, ACharacter: Integer): Boolean;
begin
  Result := InRange(ALine, ACharacter, AItem.StartLine, AItem.StartCharacter, AItem.EndLine, AItem.EndCharacter) or
    ((AItem.BodyLine >= 0) and InRange(ALine, ACharacter, AItem.BodyLine, AItem.BodyCharacter, AItem.BodyEndLine,
    AItem.BodyEndCharacter));
end;

function NewItem(const AName: string; AKind: TAtlasStructureKind; ALine, ACharacter: Integer): TAtlasStructureItem;
begin
  Result := Default(TAtlasStructureItem);
  Result.Name := AName;
  Result.Caption := AName;
  Result.Kind := AKind;
  Result.Line := ALine;
  Result.Character := ACharacter;
  Result.StartLine := ALine;
  Result.StartCharacter := ACharacter;
  Result.EndLine := ALine;
  Result.EndCharacter := ACharacter + Length(AName);
  Result.BodyLine := -1;
  Result.Parent := -1;
  Result.Node := -1;
  Result.Expanded := True;
end;

function KindOf(const ANode: TAtlasOutlineNode): TAtlasStructureKind;
begin
  case ANode.Category of
    TAtlasOutlineCategory.Section:
      Result := TAtlasStructureKind.Section;
    TAtlasOutlineCategory.TypeDecl:
      Result := TAtlasStructureKind.TypeDecl;
    TAtlasOutlineCategory.Method, TAtlasOutlineCategory.Routine:
      Result := TAtlasStructureKind.Routine;
    TAtlasOutlineCategory.Field, TAtlasOutlineCategory.PropertyDecl, TAtlasOutlineCategory.EnumMember:
      Result := TAtlasStructureKind.Member;
  else
    Result := TAtlasStructureKind.Other;
  end;
end;

function NodeItem(const ANodes: TAtlasOutlineNodes; ANode: Integer): TAtlasStructureItem;
var
  mNode: TAtlasOutlineNode;
begin
  mNode := ANodes[ANode];
  Result := NewItem(mNode.Name, KindOf(mNode), mNode.NameLine, mNode.NameCharacter);
  if (mNode.Detail <> '') and (mNode.Category = TAtlasOutlineCategory.TypeDecl) then
  begin
    Result.Caption := mNode.Name + ' = ' + mNode.Detail;
  end;
  Result.StartLine := mNode.StartLine;
  Result.StartCharacter := mNode.StartCharacter;
  Result.EndLine := mNode.EndLine;
  Result.EndCharacter := mNode.EndCharacter;
  if mNode.Body >= 0 then
  begin
    Result.BodyLine := ANodes[mNode.Body].StartLine;
    Result.BodyCharacter := ANodes[mNode.Body].StartCharacter;
    Result.BodyEndLine := ANodes[mNode.Body].EndLine;
    Result.BodyEndCharacter := ANodes[mNode.Body].EndCharacter;
  end;
  Result.Node := ANode;
end;

type
  /// <summary>Baut den Baum aus Gliederung, uses und Regionen.</summary>
  TStructureBuilder = class
  private
    FInput: TAtlasStructureInput;
    FItems: TList<TAtlasStructureItem>;
    /// <summary>Eintrag je Knoten der Gliederung; -1, wenn nicht gezeigt.</summary>
    FItemOfNode: TArray<Integer>;
    FRegions: TArray<Integer>;
    procedure AddNodes;
    procedure AddRegions;
    procedure AddUses;
    procedure AddClause(const AMark: TAtlasUsesMark);
    procedure AddUnits(AClause: Integer; const AMark: TAtlasUsesMark);
    function ShownParent(ANode: Integer): Integer;
    function InnermostRegion(ALine, ACharacter, AInside: Integer): Integer;
    function InnermostContainer(ALine, ACharacter, ASelf: Integer): Integer;
    procedure Link;
    procedure CountFindings;
    function Result_: TAtlasStructureTree;
  public
    constructor Create(const AInput: TAtlasStructureInput);
    destructor Destroy; override;
    function Run: TAtlasStructureTree;
  end;

constructor TStructureBuilder.Create(const AInput: TAtlasStructureInput);
begin
  inherited Create;
  FInput := AInput;
  FItems := TList<TAtlasStructureItem>.Create;
end;

destructor TStructureBuilder.Destroy;
begin
  FItems.Free;
  inherited;
end;

function TStructureBuilder.ShownParent(ANode: Integer): Integer;
var
  mParent: Integer;
begin
  mParent := FInput.Nodes[ANode].Parent;
  while (mParent >= 0) and (FItemOfNode[mParent] < 0) do
  begin
    mParent := FInput.Nodes[mParent].Parent;
  end;
  Result := -1;
  if mParent >= 0 then
  begin
    Result := FItemOfNode[mParent];
  end;
end;

procedure TStructureBuilder.AddNodes;
var
  mRow: TAtlasOutlineRow;
  mIndex: Integer;
begin
  SetLength(FItemOfNode, Length(FInput.Nodes));
  for mIndex := 0 to High(FItemOfNode) do
  begin
    FItemOfNode[mIndex] := -1;
  end;
  for mRow in TAtlasOutline.Rows(FInput.Nodes, TAtlasOutlineFilter.All, TAtlasOutlineSort.Source) do
  begin
    if mRow.Kind = TAtlasOutlineRowKind.Node then
    begin
      FItemOfNode[mRow.Node] := FItems.Add(NodeItem(FInput.Nodes, mRow.Node));
    end;
  end;
end;

procedure TStructureBuilder.AddRegions;
var
  mMark: TAtlasRegionMark;
  mItem: TAtlasStructureItem;
begin
  FRegions := nil;
  for mMark in TAtlasRegionFinder.At(FInput.Lines, -1, -1).Regions do
  begin
    mItem := NewItem(mMark.Name, TAtlasStructureKind.Region, mMark.Line, mMark.Character);
    mItem.Caption := cRegionEmpty;
    if mMark.Name <> '' then
    begin
      mItem.Caption := Format(cRegionCaption, [mMark.Name]);
    end;
    mItem.EndLine := mMark.EndLine;
    mItem.EndCharacter := mMark.EndCharacter;
    mItem.Expanded := False;
    FRegions := FRegions + [FItems.Add(mItem)];
  end;
end;

function IsNameChar(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', '&']) or (Ord(AChar) > cLastAscii);
end;

/// <summary>Überspringt Kommentar oder String ab ALine/AColumn (1-basiert); False, wenn dort keiner beginnt.
/// </summary>
function SkipComment(const ALines: TArray<string>; var ALine, AColumn: Integer): Boolean;
var
  mText, mClose: string;
  mFound: Integer;
begin
  mText := ALines[ALine];
  mClose := '';
  if mText[AColumn] = '{' then
  begin
    mClose := '}';
  end
  else if (mText[AColumn] = '(') and (Copy(mText, AColumn, 2) = '(*') then
  begin
    mClose := '*)';
  end
  else if Copy(mText, AColumn, 2) = '//' then
  begin
    AColumn := Length(mText) + 1;
    Exit(True);
  end
  else if mText[AColumn] = '''' then
  begin
    mClose := '''';
  end;
  Result := mClose <> '';
  if not Result then
  begin
    Exit;
  end;
  mFound := Pos(mClose, mText, AColumn + 1);
  while (mFound = 0) and (ALine < High(ALines)) do
  begin
    Inc(ALine);
    mText := ALines[ALine];
    mFound := Pos(mClose, mText);
  end;
  AColumn := Length(mText) + 1;
  if mFound > 0 then
  begin
    AColumn := mFound + Length(mClose);
  end;
end;

procedure TStructureBuilder.AddUnits(AClause: Integer; const AMark: TAtlasUsesMark);
var
  mLine, mColumn, mStart: Integer;
  mText, mWord: string;
  mExpect: Boolean;
  mItem: TAtlasStructureItem;
begin
  mLine := AMark.Start.Line;
  mColumn := AMark.Start.Character + Length(cUsesCaption) + 1;
  mExpect := True;
  while (mLine <= High(FInput.Lines)) and (not AMark.Stop.Found or Before(mLine, mColumn - 1, AMark.Stop.Line,
    AMark.Stop.Character)) do
  begin
    mText := FInput.Lines[mLine];
    if mColumn > Length(mText) then
    begin
      Inc(mLine);
      mColumn := 1;
    end
    else if SkipComment(FInput.Lines, mLine, mColumn) then
    begin
      // Kommentar, Direktive oder Dateiname hinter in
    end
    else if IsNameChar(mText[mColumn]) then
    begin
      mStart := mColumn;
      while (mColumn <= Length(mText)) and IsNameChar(mText[mColumn]) do
      begin
        Inc(mColumn);
      end;
      mWord := Copy(mText, mStart, mColumn - mStart);
      if mExpect then
      begin
        mItem := NewItem(mWord.Replace('&', ''), TAtlasStructureKind.UsedUnit, mLine, mStart - 1);
        mItem.Parent := AClause;
        FItems.Add(mItem);
        mExpect := False;
      end;
    end
    else
    begin
      mExpect := mExpect or (mText[mColumn] = ',');
      Inc(mColumn);
    end;
  end;
end;

procedure TStructureBuilder.AddClause(const AMark: TAtlasUsesMark);
var
  mItem: TAtlasStructureItem;
begin
  if not AMark.Start.Found then
  begin
    Exit;
  end;
  mItem := NewItem(cUsesCaption, TAtlasStructureKind.UsesClause, AMark.Start.Line, AMark.Start.Character);
  if AMark.Stop.Found then
  begin
    mItem.EndLine := AMark.Stop.Line;
    mItem.EndCharacter := AMark.Stop.Character + 1;
  end
  else
  begin
    mItem.EndLine := Length(FInput.Lines);
    mItem.EndCharacter := 0;
  end;
  AddUnits(FItems.Add(mItem), AMark);
end;

procedure TStructureBuilder.AddUses;
var
  mSections: TAtlasUnitSections;
begin
  mSections := TAtlasSectionScanner.Scan(FInput.Lines);
  AddClause(mSections.HeaderUses);
  AddClause(mSections.InterfaceUses);
  AddClause(mSections.ImplementationUses);
end;

function TStructureBuilder.InnermostRegion(ALine, ACharacter, AInside: Integer): Integer;
var
  mRegion: Integer;
  mItem: TAtlasStructureItem;
begin
  Result := -1;
  for mRegion in FRegions do
  begin
    mItem := FItems[mRegion];
    if Contains(mItem, ALine, ACharacter) and ((AInside < 0) or Contains(FItems[AInside], mItem.StartLine,
      mItem.StartCharacter)) and ((Result < 0) or not Before(mItem.StartLine, mItem.StartCharacter,
      FItems[Result].StartLine, FItems[Result].StartCharacter)) then
    begin
      Result := mRegion;
    end;
  end;
end;

function TStructureBuilder.InnermostContainer(ALine, ACharacter, ASelf: Integer): Integer;
var
  mIndex: Integer;
  mItem: TAtlasStructureItem;
begin
  Result := -1;
  for mIndex := 0 to FItems.Count - 1 do
  begin
    mItem := FItems[mIndex];
    if (mIndex <> ASelf) and (mItem.Kind <> TAtlasStructureKind.UsedUnit) and
      InRange(ALine, ACharacter, mItem.StartLine, mItem.StartCharacter, mItem.EndLine, mItem.EndCharacter) and
      ((Result < 0) or Before(FItems[Result].StartLine, FItems[Result].StartCharacter, mItem.StartLine,
      mItem.StartCharacter)) then
    begin
      Result := mIndex;
    end;
  end;
end;

procedure TStructureBuilder.Link;
var
  mIndex, mParent, mRegion: Integer;
  mItem: TAtlasStructureItem;
begin
  for mIndex := 0 to FItems.Count - 1 do
  begin
    mItem := FItems[mIndex];
    if mItem.Node >= 0 then
    begin
      mParent := ShownParent(mItem.Node);
      mRegion := -1;
      if (mParent < 0) or (FItems[mParent].Kind <> TAtlasStructureKind.Routine) then
      begin
        mRegion := InnermostRegion(mItem.StartLine, mItem.StartCharacter, mParent);
      end;
      if mRegion >= 0 then
      begin
        mParent := mRegion;
      end;
    end
    else if mItem.Kind = TAtlasStructureKind.UsedUnit then
    begin
      mParent := mItem.Parent;
    end
    else
    begin
      mParent := InnermostContainer(mItem.StartLine, mItem.StartCharacter, mIndex);
    end;
    mItem.Parent := mParent;
    FItems[mIndex] := mItem;
  end;
end;

procedure TStructureBuilder.CountFindings;
var
  mIndex: Integer;
  mItem: TAtlasStructureItem;
  mProblem: TAtlasProblem;
begin
  for mIndex := 0 to FItems.Count - 1 do
  begin
    mItem := FItems[mIndex];
    if mItem.Kind <> TAtlasStructureKind.Routine then
    begin
      Continue;
    end;
    for mProblem in FInput.Problems do
    begin
      if not mProblem.Unnecessary and Contains(mItem, mProblem.StartLine, mProblem.StartCharacter) then
      begin
        if (mItem.Findings = 0) or (mProblem.Severity < mItem.Worst) then
        begin
          mItem.Worst := mProblem.Severity;
        end;
        Inc(mItem.Findings);
      end;
    end;
    FItems[mIndex] := mItem;
  end;
end;

function TStructureBuilder.Result_: TAtlasStructureTree;
var
  mOrder: TArray<Integer>;
  mIndex, mItem: Integer;
  mItems: TArray<TAtlasStructureItem>;
begin
  mItems := FItems.ToArray;
  SetLength(mOrder, Length(mItems));
  for mIndex := 0 to High(mOrder) do
  begin
    mOrder[mIndex] := mIndex;
  end;
  TArray.Sort<Integer>(mOrder, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      Result := mItems[ALeft].StartLine - mItems[ARight].StartLine;
      if Result = 0 then
      begin
        Result := mItems[ALeft].StartCharacter - mItems[ARight].StartCharacter;
      end;
      if Result = 0 then
      begin
        Result := ALeft - ARight;
      end;
    end));
  Result.Items := mItems;
  Result.Roots := nil;
  for mItem in mOrder do
  begin
    if mItems[mItem].Parent < 0 then
    begin
      Result.Roots := Result.Roots + [mItem];
    end
    else
    begin
      Result.Items[mItems[mItem].Parent].Children := Result.Items[mItems[mItem].Parent].Children + [mItem];
    end;
  end;
end;

function TStructureBuilder.Run: TAtlasStructureTree;
begin
  AddNodes;
  AddRegions;
  AddUses;
  Link;
  if FInput.Findings then
  begin
    CountFindings;
  end;
  Result := Result_;
end;

procedure SetDepths(var ATree: TAtlasStructureTree);
var
  mIndex, mParent: Integer;
begin
  for mIndex := 0 to High(ATree.Items) do
  begin
    ATree.Items[mIndex].Depth := 0;
    mParent := ATree.Items[mIndex].Parent;
    while mParent >= 0 do
    begin
      Inc(ATree.Items[mIndex].Depth);
      mParent := ATree.Items[mParent].Parent;
    end;
  end;
end;

{ TAtlasStructurePlan }

class function TAtlasStructurePlan.ModeOf(const AText: string): TAtlasStructureMode;
var
  mMode: TAtlasStructureMode;
begin
  for mMode := Low(TAtlasStructureMode) to High(TAtlasStructureMode) do
  begin
    if SameText(AText, cModeNames[mMode]) then
    begin
      Exit(mMode);
    end;
  end;
  Result := TAtlasStructureMode.Fallback;
end;

class function TAtlasStructurePlan.Provide(AMode: TAtlasStructureMode; AIsPascal: Boolean; AIdeRoots: Integer;
  AEmptyMs: UInt64): Boolean;
begin
  case AMode of
    TAtlasStructureMode.Replace:
      Result := AIsPascal;
    TAtlasStructureMode.Fallback:
      Result := AIsPascal and (AIdeRoots = 0) and (AEmptyMs >= cFallbackWaitMs);
  else
    Result := False;
  end;
end;

class function TAtlasStructurePlan.Build(const AInput: TAtlasStructureInput): TAtlasStructureTree;
var
  mBuilder: TStructureBuilder;
begin
  mBuilder := TStructureBuilder.Create(AInput);
  try
    Result := mBuilder.Run;
  finally
    mBuilder.Free;
  end;
  SetDepths(Result);
end;

class function TAtlasStructurePlan.ItemAt(const ATree: TAtlasStructureTree; ALine, ACharacter: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ATree.Items) do
  begin
    if Contains(ATree.Items[mIndex], ALine, ACharacter) and ((Result < 0) or
      (ATree.Items[mIndex].Depth > ATree.Items[Result].Depth)) then
    begin
      Result := mIndex;
    end;
  end;
end;

class function TAtlasStructurePlan.Badge(const AItem: TAtlasStructureItem): string;
begin
  Result := '';
  if AItem.Findings > 0 then
  begin
    Result := cBadge + IntToStr(AItem.Findings);
  end;
end;

end.
