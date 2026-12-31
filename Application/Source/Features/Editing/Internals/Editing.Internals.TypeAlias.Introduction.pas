/// <summary>„Typ-Alias einführen“: schreibt den Alias in den passenden type-Abschnitt und ersetzt die Stelle bzw. alle
/// gleichen.</summary>
/// <remarks>
/// „Typ-Alias einführen“ (#681): schreibt „TName = Ausdruck;“ in den passenden type-Abschnitt (bei Bedarf mit
/// Vorwärtsdeklaration) und ersetzt die Stelle bzw. alle gleichen Ausdrücke der Unit oder des Projekts.</remarks>
unit Editing.Internals.TypeAlias.Introduction;

interface

uses
  Editing.Internals.TypeAlias.Shared;

/// <summary>Arbeit von TTypeAlias.Introduce.</summary>
function IntroduceCore(const ADeclaring: TTypeAliasSource; const AOthers: TArray<TTypeAliasSource>;
  const ARequest: TTypeAliasRequest; out AResult: TTypeAliasResult; out AReason: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.UsesClauses,
  Editing.Internals.TypeAlias.Texts,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Text.Names,
  Atlas.Text.PathKeys;

function ChildIndex(AParent, AChild: TSyntaxNode): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to AParent.ChildCount - 1 do
  begin
    if AParent[mIndex] = AChild then
    begin
      Exit(mIndex);
    end;
  end;
end;

function IsIdentifier(const AName: string): Boolean;
var
  mIndex: Integer;
begin
  Result := (AName <> '') and CharInSet(AName[1], ['A'..'Z', 'a'..'z', '_']) and
    not TPascalLexer.IsReservedWord(AName);
  for mIndex := 2 to Length(AName) do
  begin
    if not CharInSet(AName[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Deklaration direkt unter dem Abschnitt, die ANode enthält.</summary>
function TopLevelOf(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := ANode;
  while (Result.Parent <> nil) and (Result.Parent.Parent <> nil) and
    not (Result.Parent.Kind in [TSyntaxKind.InterfaceSection, TSyntaxKind.ImplementationSection]) do
  begin
    Result := Result.Parent;
  end;
end;

type
  /// <summary>Eine zu ersetzende Stelle.</summary>
  TAliasSite = record
    Node: TSyntaxNode;
    Start: Integer;
    Stop: Integer;
  end;

/// <summary>Alle Ausdrücke in ATree mit dem Schlüssel AKey, die ein Alias ersetzen darf; ineinander liegende nur
/// einmal (der äußere).</summary>
function SitesIn(ATree: TSyntaxTree; const AFileName, AKey: string; AKind: TSyntaxKind;
  const ALookup: TTypeAliasLookup): TArray<TAliasSite>;
var
  mSites: TArray<TAliasSite>;
begin
  mSites := nil;
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      Site: TAliasSite;
    begin
      Result := True;
      if (ANode.Kind <> AKind) or not Allowed(ANode) or
        (UsedParams(ANode, GenericParamsAround(ANode)) <> '') or
        (TypeKeyOf(ATree, AFileName, ANode, ALookup) <> AKey) then
      begin
        Exit;
      end;
      Site.Node := ANode;
      Site.Start := ANode.StartOffset;
      Site.Stop := ANode.EndOffset;
      mSites := mSites + [Site];
      Result := False;
    end);
  Result := mSites;
end;

/// <summary>Anfang der Zeile von AOffset, über unmittelbar darüber stehende Kommentarzeilen hinweg.</summary>
function LineAbove(const ALines: TLineTable; const AText: string; AOffset: Integer): Integer;
var
  mLine: Integer;
  mContent: string;
begin
  mLine := ALines.PositionAt(AOffset).Line;
  while mLine > 0 do
  begin
    mContent := Trim(Copy(AText, ALines.LineStart(mLine - 1) + 1, ALines.LineContentEnd(mLine - 1) -
      ALines.LineStart(mLine - 1)));
    if not (StartsStr('//', mContent) or StartsStr('{', mContent) and not StartsStr('{$', mContent) or
      StartsStr('(*', mContent)) then
    begin
      Break;
    end;
    Dec(mLine);
  end;
  Result := ALines.LineStart(mLine);
end;

/// <summary>In der Unit deklarierter Typ (oberste Ebene) namens AName, ohne Vorwärtsdeklarationen; nil ohne.
/// AForwardEnd: Ende der ersten Vorwärtsdeklaration, sonst -1.</summary>
function LocalType(ATree: TSyntaxTree; const AName: string; out AForwardEnd: Integer): TSyntaxNode;
var
  mFound: TSyntaxNode;
  mForwardEnd: Integer;
begin
  mFound := nil;
  mForwardEnd := -1;
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := ANode.Kind in [TSyntaxKind.UnitFile, TSyntaxKind.ProgramFile, TSyntaxKind.LibraryFile,
        TSyntaxKind.InterfaceSection, TSyntaxKind.ImplementationSection, TSyntaxKind.TypeSection];
      if (ANode.Kind = TSyntaxKind.TypeDecl) and SameText(ANode.Name, AName) then
      begin
        if ANode.FindChild(TSyntaxKind.ForwardType) <> nil then
        begin
          if mForwardEnd < 0 then
          begin
            mForwardEnd := ANode.EndOffset;
          end;
        end
        else if mFound = nil then
        begin
          mFound := ANode;
        end;
      end;
    end);
  AForwardEnd := mForwardEnd;
  Result := mFound;
end;

/// <summary>Bindet die Unit von ATree AUnitName so ein, dass die Stelle an AOffset sie sieht?</summary>
function SeesUnit(ATree: TSyntaxTree; const AUnitName: string; AOffset: Integer): Boolean;
var
  mReference: TUsesReference;
  mImplementation_: TSyntaxNode;
  mInImplementation, mBefore: Boolean;
begin
  Result := False;
  mImplementation_ := ATree.Root.FindChild(TSyntaxKind.ImplementationSection);
  mInImplementation := (mImplementation_ <> nil) and (AOffset >= mImplementation_.StartOffset);
  for mReference in TPascalUses.References(ATree.Tokens) do
  begin
    if (mReference.List <> TUsesListKind.UsesList) or not (SameText(mReference.Name, AUnitName) or
      EndsText('.' + AUnitName, mReference.Name)) then
    begin
      Continue;
    end;
    mBefore := (mImplementation_ = nil) or (mReference.Range.StartPos.Line < mImplementation_.StartPos.Line) or
      (mReference.Range.StartPos.Line = mImplementation_.StartPos.Line) and
      (mReference.Range.StartPos.Character < mImplementation_.StartPos.Character);
    if mInImplementation or mBefore then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Knoten in ATree, der genau den Ausdruck ATarget umfasst; nil ohne.</summary>
function TargetNode(ATree: TSyntaxTree; const ATarget: TTypeAliasTarget): TSyntaxNode;
begin
  Result := TSyntaxNodes.DeepestAt(ATree.Root, ATarget.StartOffset);
  while (Result <> nil) and not ((Result.Kind = ATarget.Kind) and (Result.StartOffset = ATarget.StartOffset) and
    (Result.EndOffset = ATarget.EndOffset)) do
  begin
    Result := Result.Parent;
  end;
end;

/// <summary>Stehen alle in der Unit deklarierten Typen, die ANode nennt, im interface-Teil?</summary>
function NamesInInterface(ATree: TSyntaxTree; ANode: TSyntaxNode): Boolean;
var
  mNameNode, mLocal: TSyntaxNode;
  mForwardEnd: Integer;
begin
  Result := True;
  for mNameNode in NamesIn(ANode) do
  begin
    mLocal := LocalType(ATree, TTextNames.LastPart(mNameNode.Name), mForwardEnd);
    if (mLocal <> nil) and not InInterface(mLocal) then
    begin
      Result := False;
    end;
  end;
end;

type
  /// <summary>Arbeitsstand von TTypeAlias.Introduce: Ausdruck Node mit Schlüssel Key, seine Stellen Sites (First die
  /// erste), Einfügestelle Insert mit Declaration, die Änderungen und das Ergebnis Outcome.</summary>
  TIntroduction = record
    Declaring: TTypeAliasSource;
    Others: TArray<TTypeAliasSource>;
    Name: string;
    Scope: TTypeAliasScope;
    Lookup: TTypeAliasLookup;
    Lines: TLineTable;
    LineBreak: string;
    Target: TTypeAliasTarget;
    Node: TSyntaxNode;
    Key: string;
    Sites: TArray<TAliasSite>;
    First: TSyntaxNode;
    ExportNeeded: Boolean;
    Top: TSyntaxNode;
    Insert: Integer;
    Indent: string;
    Declaration: string;
    Changes: TArray<TFileChange>;
    PreviewLines: TArray<string>;
    Outcome: TTypeAliasResult;
    class function Create(const ADeclaring: TTypeAliasSource; const AOthers: TArray<TTypeAliasSource>;
      const ARequest: TTypeAliasRequest): TIntroduction; static;
    function TargetIssue(const APosition: TTextPosition): string;
    procedure CollectSites;
    procedure DecideExport;
    function AliasLine: string;
    procedure AppendTo(ASection: TSyntaxNode);
    function PlaceInInterface: string;
    procedure PlaceInTypeSection;
    procedure PlaceBefore(ASection: TSyntaxNode);
    function PlacementIssue: string;
    function ForwardKindOf(ALocal: TSyntaxNode): string;
    function ForwardsIssue(out AForwards: string): string;
    procedure AddOwnChange(const AForwards: string);
    function SiteBlocked(const AOther: TTypeAliasSource; const AUnitName: string; AStart: Integer): Boolean;
    procedure AddOtherChange(const AOther: TTypeAliasSource; const AUnitName: string);
    procedure AddOtherChanges;
    function PreviewText(const AResult: TTypeAliasResult): string;
  end;

{ TIntroduction }

class function TIntroduction.Create(const ADeclaring: TTypeAliasSource; const AOthers: TArray<TTypeAliasSource>;
  const ARequest: TTypeAliasRequest): TIntroduction;
begin
  Result := Default(TIntroduction);
  Result.Declaring := ADeclaring;
  Result.Others := AOthers;
  Result.Name := ARequest.Name;
  Result.Scope := ARequest.Scope;
  Result.Lookup := ARequest.Lookup;
  Result.Lines := TLineTable.Build(ADeclaring.Text);
  Result.LineBreak := TTextLines.LineBreakOf(ADeclaring.Text);
  Result.Indent := '  ';
end;

/// <summary>Sucht den Ausdruck an APosition (innerer, wenn er dort beginnt) und seinen Schlüssel; Grund, wenn es
/// keinen gibt oder der Name ungültig ist, sonst ''.</summary>
function TIntroduction.TargetIssue(const APosition: TTextPosition): string;
var
  mCandidates: TArray<TTypeAliasTarget>;
  mIndex: Integer;
begin
  if not IsIdentifier(Name) then
  begin
    Exit(cTexts[TEditingTypeAliasText.IsNotAValidIdentifier].Fmt([Name]));
  end;
  mCandidates := AliasTargets(Declaring.Text, Declaring.Tree, Declaring.FileName, APosition, Lookup);
  if mCandidates = nil then
  begin
    Exit(cTexts[TEditingTypeAliasText.ThereIsNoTypeExpression].Text);
  end;
  Target := mCandidates[0];
  for mIndex := 1 to High(mCandidates) do
  begin
    if mCandidates[mIndex].StartOffset = Lines.OffsetAt(APosition) then
    begin
      Target := mCandidates[mIndex];
    end;
  end;
  Result := '';
  Node := TargetNode(Declaring.Tree, Target);
  if Target.OpenParams <> '' then
  begin
    Result := Format(cTexts[TEditingTypeAliasText.NoTypeAliasTheExpression].Text, [Target.OpenParams]);
  end
  else if Node = nil then
  begin
    Result := cTexts[TEditingTypeAliasText.ThereIsNoTypeExpression].Text;
  end
  else
  begin
    Key := TypeKeyOf(Declaring.Tree, Declaring.FileName, Node, Lookup);
  end;
end;

/// <summary>Stellen der Unit: nur der Ausdruck selbst oder alle gleichen; First ist die erste.</summary>
procedure TIntroduction.CollectSites;
var
  mSite: TAliasSite;
begin
  if Scope = TTypeAliasScope.Here then
  begin
    mSite.Node := Node;
    mSite.Start := Node.StartOffset;
    mSite.Stop := Node.EndOffset;
    Sites := [mSite];
  end
  else
  begin
    Sites := SitesIn(Declaring.Tree, Declaring.FileName, Key, Node.Kind, Lookup);
  end;
  First := Node;
  for mSite in Sites do
  begin
    if mSite.Start < First.StartOffset then
    begin
      First := mSite.Node;
    end;
  end;
end;

/// <summary>Im Projekt steht der Alias im interface-Teil, sonst sehen ihn andere Units nicht; mit Typen aus dem
/// implementation-Teil geht das nicht, dann nur in der Unit.</summary>
procedure TIntroduction.DecideExport;
begin
  ExportNeeded := (Scope = TTypeAliasScope.Project) and (Others <> nil) and not InInterface(First);
  if ExportNeeded and not NamesInInterface(Declaring.Tree, Node) then
  begin
    ExportNeeded := False;
    Scope := TTypeAliasScope.InUnit;
    Outcome.Warnings := Outcome.Warnings + [cTexts[TEditingTypeAliasText.UsesTypesFromTheImplementation].Fmt([
      Target.TypeText])];
  end;
end;

function TIntroduction.AliasLine: string;
begin
  Result := Indent + Name + ' = ' + Target.TypeText + ';' + LineBreak;
end;

/// <summary>Einfügen hinter der letzten Deklaration des type-Abschnitts ASection, eingerückt wie sie.</summary>
procedure TIntroduction.AppendTo(ASection: TSyntaxNode);
var
  mLast: TSyntaxNode;
begin
  mLast := ASection[ASection.ChildCount - 1];
  Insert := Lines.LineStart(Lines.PositionAt(mLast.EndOffset).Line + 1);
  Indent := TTextLines.IndentOf(Declaring.Text, Lines.PositionAt(mLast.StartOffset).Line);
  Declaration := AliasLine;
end;

/// <summary>Ans Ende des interface-Teils: in den letzten type-Abschnitt oder als neuer Abschnitt.</summary>
function TIntroduction.PlaceInInterface: string;
var
  mSection: TSyntaxNode;
begin
  mSection := Declaring.Tree.Root.FindChild(TSyntaxKind.InterfaceSection);
  if mSection = nil then
  begin
    Exit(cTexts[TEditingTypeAliasText.TheUnitHasNoInterface].Text);
  end;
  Result := '';
  Top := nil;
  if mSection.ChildCount > 0 then
  begin
    Top := mSection[mSection.ChildCount - 1];
  end;
  if (Top <> nil) and (Top.Kind = TSyntaxKind.TypeSection) and (Top.ChildCount > 0) then
  begin
    AppendTo(Top);
    Exit;
  end;
  Insert := Lines.LineStart(Lines.PositionAt(mSection.EndOffset).Line);
  if Top <> nil then
  begin
    Insert := Lines.LineStart(Lines.PositionAt(Top.EndOffset).Line + 1);
  end;
  Declaration := LineBreak + 'type' + LineBreak + AliasLine;
end;

/// <summary>Vor die Typdeklaration des Abschnitts Top, in der die erste Verwendung steht.</summary>
procedure TIntroduction.PlaceInTypeSection;
var
  mIndex: Integer;
begin
  for mIndex := 0 to Top.ChildCount - 1 do
  begin
    if (First.StartOffset >= Top[mIndex].StartOffset) and (First.StartOffset < Top[mIndex].EndOffset) then
    begin
      Top := Top[mIndex];
      Break;
    end;
  end;
  Insert := LineAbove(Lines, Declaring.Text, Top.StartOffset);
  Indent := TTextLines.IndentOf(Declaring.Text, Lines.PositionAt(Top.StartOffset).Line);
  Declaration := AliasLine;
end;

/// <summary>Vor die Deklaration Top in ASection: ans Ende eines type-Abschnitts direkt davor, sonst als neuer.
/// </summary>
procedure TIntroduction.PlaceBefore(ASection: TSyntaxNode);
var
  mPrevious: TSyntaxNode;
  mIndex: Integer;
begin
  mPrevious := nil;
  mIndex := ChildIndex(ASection, Top);
  if mIndex > 0 then
  begin
    mPrevious := ASection[mIndex - 1];
  end;
  if (mPrevious <> nil) and (mPrevious.Kind = TSyntaxKind.TypeSection) and (mPrevious.ChildCount > 0) then
  begin
    AppendTo(mPrevious);
  end
  else
  begin
    Insert := LineAbove(Lines, Declaring.Text, Top.StartOffset);
    Declaration := 'type' + LineBreak + AliasLine + LineBreak;
  end;
end;

/// <summary>Einfügestelle: vor der Typdeklaration mit der ersten Verwendung, sonst ein neuer type-Abschnitt; im
/// Projekt am Ende des interface-Teils. Grund, wenn der Name vergeben ist oder der interface-Teil fehlt.</summary>
function TIntroduction.PlacementIssue: string;
begin
  if Assigned(Lookup.NameTaken) and Lookup.NameTaken(Declaring.Tree, Declaring.FileName, Name, First.StartOffset) then
  begin
    Exit(cTexts[TEditingTypeAliasText.TheNameIsAlreadyTaken].Fmt([Name]));
  end;
  Result := '';
  if ExportNeeded then
  begin
    Result := PlaceInInterface;
    Exit;
  end;
  Top := TopLevelOf(First);
  if Top.Kind = TSyntaxKind.TypeSection then
  begin
    PlaceInTypeSection;
  end
  else
  begin
    PlaceBefore(SectionOf(First));
  end;
end;

/// <summary>Art der Vorwärtsdeklaration für den Typ ALocal der Unit, der die erste Verwendung enthält: class bzw.
/// interface; '' wenn keine geht.</summary>
function TIntroduction.ForwardKindOf(ALocal: TSyntaxNode): string;
begin
  Result := '';
  if not ((ALocal.StartOffset <= First.StartOffset) and (First.StartOffset < ALocal.EndOffset) and (Top <> nil) and
    (ALocal = Top)) then
  begin
    Exit;
  end;
  if ALocal.FindChild(TSyntaxKind.ClassType) <> nil then
  begin
    Result := 'class';
  end
  else if ALocal.FindChild(TSyntaxKind.InterfaceType) <> nil then
  begin
    Result := 'interface';
  end;
end;

/// <summary>Typen der Unit, die der Ausdruck nennt, müssen vor dem Alias stehen; die eigene Klasse geht per
/// Vorwärtsdeklaration (AForwards). Grund, wenn ein Typ erst danach deklariert ist.</summary>
function TIntroduction.ForwardsIssue(out AForwards: string): string;
var
  mNameNode, mLocal: TSyntaxNode;
  mForwardEnd: Integer;
  mKind: string;
begin
  AForwards := '';
  Result := '';
  for mNameNode in NamesIn(Node) do
  begin
    mLocal := LocalType(Declaring.Tree, TTextNames.LastPart(mNameNode.Name), mForwardEnd);
    if (mLocal = nil) or (mLocal.EndOffset <= Insert) or (mForwardEnd >= 0) and (mForwardEnd <= Insert) then
    begin
      Continue;
    end;
    mKind := ForwardKindOf(mLocal);
    if mKind = '' then
    begin
      Exit(cTexts[TEditingTypeAliasText.IsNotDeclaredYetBefore].Fmt([mLocal.Name, Target.TypeText]));
    end;
    if not ContainsText(AForwards, ' ' + mLocal.Name + ' = ') then
    begin
      AForwards := AForwards + Indent + mLocal.Name + ' = ' + mKind + ';' + LineBreak;
    end;
    Outcome.Warnings := Outcome.Warnings + [cTexts[TEditingTypeAliasText.GetsAForwardDeclarationBefore].Fmt([
      mLocal.Name])];
  end;
end;

/// <summary>Deklaration (mit AForwards davor) und die Stellen der eigenen Unit.</summary>
procedure TIntroduction.AddOwnChange(const AForwards: string);
var
  mChange: TFileChange;
  mSite: TAliasSite;
begin
  mChange := FileChange(Declaring);
  if AForwards <> '' then
  begin
    Declaration := AForwards + Declaration;
  end;
  mChange.Edits := [Edit(Lines, Insert, Insert, Declaration)];
  PreviewLines := nil;
  for mSite in Sites do
  begin
    mChange.Edits := mChange.Edits + [Edit(Lines, mSite.Start, mSite.Stop, Name)];
    PreviewLines := PreviewLines + [Where(Declaring.FileName, Lines.PositionAt(mSite.Start).Line)];
  end;
  Outcome.Places := Length(Sites);
  Changes := [mChange];
end;

/// <summary>Bleibt die Stelle AStart in AOther, weil AOther die Unit AUnitName nicht einbindet oder den Namen selbst
/// vergibt?</summary>
function TIntroduction.SiteBlocked(const AOther: TTypeAliasSource; const AUnitName: string; AStart: Integer): Boolean;
begin
  Result := not SeesUnit(AOther.Tree, AUnitName, AStart) or Assigned(Lookup.NameTaken) and
    Lookup.NameTaken(AOther.Tree, AOther.FileName, Name, AStart);
end;

/// <summary>Gleiche Ausdrücke in der Unit AOther, die AUnitName einbindet.</summary>
procedure TIntroduction.AddOtherChange(const AOther: TTypeAliasSource; const AUnitName: string);
var
  mSites: TArray<TAliasSite>;
  mSite: TAliasSite;
  mChange: TFileChange;
  mLines: TLineTable;
  mSkipped: Integer;
begin
  mSites := SitesIn(AOther.Tree, AOther.FileName, Key, Node.Kind, Lookup);
  if mSites = nil then
  begin
    Exit;
  end;
  mChange := FileChange(AOther);
  mLines := TLineTable.Build(AOther.Text);
  mSkipped := 0;
  for mSite in mSites do
  begin
    if SiteBlocked(AOther, AUnitName, mSite.Start) then
    begin
      Inc(mSkipped);
      Continue;
    end;
    mChange.Edits := mChange.Edits + [Edit(mLines, mSite.Start, mSite.Stop, Name)];
    PreviewLines := PreviewLines + [Where(AOther.FileName, mLines.PositionAt(mSite.Start).Line)];
    Inc(Outcome.Places);
  end;
  if mSkipped > 0 then
  begin
    Outcome.Warnings := Outcome.Warnings + [cTexts[TEditingTypeAliasText.EqualExpressionsRemainNotUsed].Fmt([
      ExtractFileName(AOther.FileName), mSkipped, AUnitName, Name])];
  end;
  if mChange.Edits <> nil then
  begin
    Changes := Changes + [mChange];
  end;
end;

/// <summary>Andere Units des Projekts: nur, wenn sie die Unit einbinden und den Namen nicht selbst vergeben.
/// </summary>
procedure TIntroduction.AddOtherChanges;
var
  mOther: TTypeAliasSource;
  mUnitName: string;
begin
  if (Scope = TTypeAliasScope.Project) and (InInterface(First) or ExportNeeded) then
  begin
    mUnitName := TPascalUses.OwnName(Declaring.Tree.Tokens);
    for mOther in Others do
    begin
      if not TPathKeys.Same(mOther.FileName, Declaring.FileName) and (mOther.Tree <> nil) then
      begin
        AddOtherChange(mOther, mUnitName);
      end;
    end;
  end
  else if (Scope = TTypeAliasScope.Project) and (Others <> nil) then
  begin
    Outcome.Warnings := Outcome.Warnings + [cTexts[TEditingTypeAliasText.IsInTheImplementationPart].Fmt([Name])];
  end;
end;

function TIntroduction.PreviewText(const AResult: TTypeAliasResult): string;
var
  mVisible: string;
begin
  mVisible := cTexts[TEditingTypeAliasText.ImplementationPart].Text;
  if InInterface(First) or ExportNeeded then
  begin
    mVisible := cTexts[TEditingTypeAliasText.InterfacePart].Text;
  end;
  Result := cTexts[TEditingTypeAliasText.InPlacesInFiles].Fmt([Name, Target.TypeText, mVisible, AResult.Places,
    Length(AResult.Files)]) + sLineBreak + cTexts[TEditingTypeAliasText.AtlasWritesXYAssignment].Text;
  if PreviewLines <> nil then
  begin
    Result := Result + sLineBreak + string.Join(sLineBreak, PreviewLines);
  end;
end;

function IntroduceCore(const ADeclaring: TTypeAliasSource; const AOthers: TArray<TTypeAliasSource>;
  const ARequest: TTypeAliasRequest; out AResult: TTypeAliasResult; out AReason: string): Boolean;
var
  mIntroduction: TIntroduction;
  mForwards: string;
begin
  Result := False;
  mIntroduction := TIntroduction.Create(ADeclaring, AOthers, ARequest);
  AReason := mIntroduction.TargetIssue(ARequest.Position);
  if AReason = '' then
  begin
    mIntroduction.CollectSites;
    mIntroduction.DecideExport;
    AReason := mIntroduction.PlacementIssue;
  end;
  if AReason = '' then
  begin
    AReason := mIntroduction.ForwardsIssue(mForwards);
  end;
  AResult := mIntroduction.Outcome;
  if AReason <> '' then
  begin
    Exit;
  end;
  mIntroduction.AddOwnChange(mForwards);
  mIntroduction.AddOtherChanges;
  AResult := mIntroduction.Outcome;
  if Finish(mIntroduction.Changes, AResult, AReason) then
  begin
    AResult.Preview := mIntroduction.PreviewText(AResult);
    Result := True;
  end;
end;

end.
