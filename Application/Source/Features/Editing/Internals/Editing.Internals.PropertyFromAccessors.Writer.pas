/// <summary>Property aus Getter und Setter: Änderungen schreiben – Properties einfügen und Zugriffsmethoden
/// verbergen.</summary>
/// <remarks>
/// Property aus Getter und Setter (#682): Änderungen schreiben – Properties einfügen und Zugriffsmethoden
/// verbergen (#3096: aus Editing.Internals.PropertyFromAccessors gelöst).</remarks>
unit Editing.Internals.PropertyFromAccessors.Writer;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.PropertyFromAccessors.Shared;

/// <summary>Änderungen in der Datei der Klasse: Properties anlegen, Zugriffsmethoden aus AHidden (Namen)
/// verbergen (TPropertyFromAccessors.Edits).</summary>
function PropertyEdits(ATree: TSyntaxTree; const AText: string;
  const AProperties: TArray<TAccessorProperty>; const AHidden: TArray<string>;
  const AOptions: TPropertyFromAccessorsOptions): TArray<TTextEdit>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Editing.Internals.PropertyFromAccessors.Reader;

function Accessors(const AProperty: TAccessorProperty): TArray<TAccessorMethod>;
begin
  Result := nil;
  if AProperty.Getter.Exists then
  begin
    Result := Result + [AProperty.Getter];
  end;
  if AProperty.Setter.Exists then
  begin
    Result := Result + [AProperty.Setter];
  end;
end;

type
  TInsertion = record
    Position: TTextPosition;
    Text: string;
  end;

procedure AddInsertion(var AInsertions: TArray<TInsertion>; const APosition: TTextPosition; const AText: string);
var
  mIndex: Integer;
  mItem: TInsertion;
begin
  for mIndex := 0 to High(AInsertions) do
  begin
    if AInsertions[mIndex].Position = APosition then
    begin
      AInsertions[mIndex].Text := AInsertions[mIndex].Text + AText;
      Exit;
    end;
  end;
  mItem.Position := APosition;
  mItem.Text := AText;
  AInsertions := AInsertions + [mItem];
end;

function LastLineOf(const ASection: TClassSection): Integer;
begin
  Result := ASection.HeadLine;
  if ASection.MemberLines <> nil then
  begin
    Result := ASection.MemberLines[High(ASection.MemberLines)];
  end;
end;

/// <summary>Letzte Zeile der Zugriffsmethoden von AItem; -1 ohne.</summary>
function AccessorsEnd(const AItem: TAccessorProperty): Integer;
begin
  Result := -1;
  if AItem.Getter.Exists then
  begin
    Result := AItem.Getter.LastLine;
  end;
  if AItem.Setter.Exists and (AItem.Setter.LastLine > Result) then
  begin
    Result := AItem.Setter.LastLine;
  end;
end;

/// <summary>Abschnitt, in den verborgene Zugriffsmethoden wandern.</summary>
function HidingSection(const AOptions: TPropertyFromAccessorsOptions): TMemberSection;
begin
  Result := TMemberSection.Private_;
  if AOptions.Hiding = TAccessorHiding.Protected_ then
  begin
    Result := TMemberSection.Protected_;
  end;
end;

type
  /// <summary>Sammelt für TPropertyFromAccessors.Edits gelöschte Zeilen und Einfügungen.</summary>
  TPropertyWriter = record
    Lines: TArray<string>;
    LB: string;
    Options: TPropertyFromAccessorsOptions;
    Hidden: TArray<string>;
    Deleted: TDictionary<Integer, Boolean>;
    /// <summary>Je Einfügezeile der zuletzt dort geöffnete Abschnitt.</summary>
    Opened: TDictionary<Integer, string>;
    Insertions: TArray<TInsertion>;
    Decl: TSyntaxNode;
    Reader: TClassReader;
    ClassIndent: string;
    MemberIndent: string;
    function IsHidden(const AMethod: TAccessorMethod): Boolean;
    function IsDeleted(ALine: Integer): Boolean;
    /// <summary>Zuerst alle wandernden Methoden: Die Einfügestellen dürfen nicht in gelöschten Zeilen liegen.
    /// </summary>
    procedure MarkDeleted(const AProperties: TArray<TAccessorProperty>);
    /// <summary>Letzte nicht gelöschte Zeile des Abschnitts; die Kopfzeile, wenn alle wandern.</summary>
    function LastKept(const ASection: TClassSection): Integer;
    function LineEnd(ALine: Integer): TTextPosition;
    function Heading(ASection: TMemberSection): string;
    procedure SetIndents;
    procedure AddClass(ADecl: TSyntaxNode; AReader: TClassReader; const AProperties: TArray<TAccessorProperty>);
    /// <summary>Einfügestelle: Ende des letzten passenden Abschnitts hinter den Zugriffsmethoden; -1 ohne.</summary>
    function AnchorOf(const AItem: TAccessorProperty; ASection: TMemberSection): Integer;
    /// <summary>Neuer Abschnitt vor "end": hinter die letzte bleibende Zeile der Klasse.</summary>
    function NewSectionAnchor: Integer;
    function MovedText(const AItem: TAccessorProperty): string;
    /// <summary>Verborgene Methoden in einen private- bzw. protected-Abschnitt vor der Property.</summary>
    procedure HideMoved(const AMoved: string; AAnchor: Integer; ASection: TMemberSection; var AHead: string);
    /// <summary>Mehrere Properties an derselben Stelle: Abschnitt nur öffnen, wenn dort zuletzt ein anderer
    /// begann.</summary>
    procedure ResolveHead(AAnchor: Integer; ASection: TMemberSection; const AMoved: string; var AHead: string);
    procedure AddProperty(const AItem: TAccessorProperty);
    function DeletionEdits: TArray<TTextEdit>;
    function InsertionEdits: TArray<TTextEdit>;
  end;

{ TPropertyWriter }

function TPropertyWriter.IsHidden(const AMethod: TAccessorMethod): Boolean;
begin
  Result := (IndexText(AMethod.Name, Hidden) >= 0) and CanHideAccessor(AMethod, Options);
end;

function TPropertyWriter.IsDeleted(ALine: Integer): Boolean;
begin
  Result := Deleted.ContainsKey(ALine);
end;

procedure TPropertyWriter.MarkDeleted(const AProperties: TArray<TAccessorProperty>);
var
  mItem: TAccessorProperty;
  mMethod: TAccessorMethod;
  mLine: Integer;
begin
  for mItem in AProperties do
  begin
    for mMethod in Accessors(mItem) do
    begin
      if IsHidden(mMethod) then
      begin
        for mLine := mMethod.FirstLine to mMethod.LastLine do
        begin
          Deleted.AddOrSetValue(mLine, True);
        end;
      end;
    end;
  end;
end;

function TPropertyWriter.LastKept(const ASection: TClassSection): Integer;
var
  mIndex: Integer;
begin
  Result := ASection.HeadLine;
  for mIndex := High(ASection.MemberLines) downto 0 do
  begin
    if not IsDeleted(ASection.MemberLines[mIndex]) then
    begin
      Exit(ASection.MemberLines[mIndex]);
    end;
  end;
end;

function TPropertyWriter.LineEnd(ALine: Integer): TTextPosition;
begin
  Result := TTextPosition.Create(ALine, Length(Lines[ALine]));
end;

function TPropertyWriter.Heading(ASection: TMemberSection): string;
begin
  Result := ClassIndent + SectionName(ASection) + LB;
end;

procedure TPropertyWriter.SetIndents;
var
  mIndex: Integer;
begin
  ClassIndent := TTextLines.IndentOf(Lines[Decl.StartPos.Line]);
  MemberIndent := ClassIndent + '  ';
  for mIndex := 0 to High(Reader.Sections) do
  begin
    if Reader.Sections[mIndex].MemberLines <> nil then
    begin
      MemberIndent := TTextLines.IndentOf(Lines[Reader.Sections[mIndex].MemberLines[0]]);
      Exit;
    end;
  end;
end;

procedure TPropertyWriter.AddClass(ADecl: TSyntaxNode; AReader: TClassReader;
  const AProperties: TArray<TAccessorProperty>);
var
  mItem: TAccessorProperty;
begin
  Decl := ADecl;
  Reader := AReader;
  SetIndents;
  for mItem in AProperties do
  begin
    if (mItem.ClassLine = Decl.StartPos.Line) and SameText(mItem.ClassName, Decl.Name) then
    begin
      AddProperty(mItem);
    end;
  end;
end;

function TPropertyWriter.AnchorOf(const AItem: TAccessorProperty; ASection: TMemberSection): Integer;
var
  mAfter, mIndex: Integer;
  mSection: TClassSection;
begin
  mAfter := AccessorsEnd(AItem);
  for mIndex := High(Reader.Sections) downto 0 do
  begin
    mSection := Reader.Sections[mIndex];
    if (mSection.Section = ASection) and not mSection.IsStrict and (LastLineOf(mSection) >= mAfter) then
    begin
      Exit(LastKept(mSection));
    end;
  end;
  Result := -1;
end;

function TPropertyWriter.NewSectionAnchor: Integer;
begin
  Result := Reader.ClassNode.EndPos.Line - 1;
  while (Result > Decl.StartPos.Line) and IsDeleted(Result) do
  begin
    Dec(Result);
  end;
end;

function TPropertyWriter.MovedText(const AItem: TAccessorProperty): string;
var
  mMethod: TAccessorMethod;
  mLine: Integer;
begin
  Result := '';
  for mMethod in Accessors(AItem) do
  begin
    if IsHidden(mMethod) then
    begin
      for mLine := mMethod.FirstLine to mMethod.LastLine do
      begin
        Result := Result + Lines[mLine] + LB;
      end;
    end;
  end;
end;

procedure TPropertyWriter.HideMoved(const AMoved: string; AAnchor: Integer; ASection: TMemberSection;
  var AHead: string);
var
  mTarget: TMemberSection;
  mIndex: Integer;
  mSection: TClassSection;
begin
  mTarget := HidingSection(Options);
  for mIndex := High(Reader.Sections) downto 0 do
  begin
    mSection := Reader.Sections[mIndex];
    if (mSection.Section = mTarget) and not mSection.IsStrict and (LastKept(mSection) < AAnchor) then
    begin
      AddInsertion(Insertions, LineEnd(LastKept(mSection)), LB + Copy(AMoved, 1, Length(AMoved) - Length(LB)));
      Exit;
    end;
  end;
  // Eigener Abschnitt direkt vor der Property, danach geht ihr Abschnitt weiter.
  AHead := Heading(mTarget) + AMoved + Heading(ASection);
end;

procedure TPropertyWriter.ResolveHead(AAnchor: Integer; ASection: TMemberSection; const AMoved: string;
  var AHead: string);
var
  mName, mOpening: string;
begin
  mName := SectionName(ASection);
  if Opened.TryGetValue(AAnchor, mOpening) then
  begin
    if (AHead = '') and (mOpening <> mName) then
    begin
      AHead := Heading(ASection);
    end
    else if (AMoved = '') and (mOpening = mName) then
    begin
      AHead := '';
    end;
  end;
  if AHead <> '' then
  begin
    Opened.AddOrSetValue(AAnchor, mName);
  end;
end;

procedure TPropertyWriter.AddProperty(const AItem: TAccessorProperty);
var
  mSection: TMemberSection;
  mAnchor: Integer;
  mMoved, mHead: string;
begin
  mSection := AItem.Section(Options.Section);
  mAnchor := AnchorOf(AItem, mSection);
  mMoved := MovedText(AItem);
  mHead := '';
  if mAnchor < 0 then
  begin
    mAnchor := NewSectionAnchor;
    mHead := Heading(mSection);
  end;
  if mMoved <> '' then
  begin
    HideMoved(mMoved, mAnchor, mSection, mHead);
  end;
  ResolveHead(mAnchor, mSection, mMoved, mHead);
  AddInsertion(Insertions, LineEnd(mAnchor), LB + mHead + MemberIndent + AItem.Declaration);
end;

function TPropertyWriter.DeletionEdits: TArray<TTextEdit>;
var
  mLine, mLast: Integer;
begin
  Result := nil;
  for mLine in Deleted.Keys do
  begin
    if Deleted.ContainsKey(mLine - 1) then
    begin
      Continue;
    end;
    mLast := mLine;
    while Deleted.ContainsKey(mLast + 1) do
    begin
      Inc(mLast);
    end;
    Result := Result + [TTextEdit.Create(TTextRange.Create(mLine, 0, mLast + 1, 0), '')];
  end;
end;

function TPropertyWriter.InsertionEdits: TArray<TTextEdit>;
var
  mInsertion: TInsertion;
begin
  Result := nil;
  for mInsertion in Insertions do
  begin
    Result := Result + [TTextEdit.Create(TTextRange.Create(mInsertion.Position, mInsertion.Position),
      mInsertion.Text)];
  end;
end;

function PropertyEdits(ATree: TSyntaxTree; const AText: string;
  const AProperties: TArray<TAccessorProperty>; const AHidden: TArray<string>;
  const AOptions: TPropertyFromAccessorsOptions): TArray<TTextEdit>;
var
  mWriter: TPropertyWriter;
  mDecl: TSyntaxNode;
  mReader: TClassReader;
begin
  mWriter := Default(TPropertyWriter);
  mWriter.Lines := TTextLines.SplitLines(AText);
  mWriter.LB := TTextLines.LineBreakOf(AText);
  mWriter.Options := AOptions;
  mWriter.Hidden := AHidden;
  mWriter.Opened := TDictionary<Integer, string>.Create;
  mWriter.Deleted := TDictionary<Integer, Boolean>.Create;
  try
    mWriter.MarkDeleted(AProperties);
    for mDecl in ClassDecls(ATree) do
    begin
      mReader := TClassReader.Create(ATree, AText, mWriter.Lines, mDecl, AOptions);
      try
        mWriter.AddClass(mDecl, mReader, AProperties);
      finally
        mReader.Free;
      end;
    end;
    Result := mWriter.DeletionEdits + mWriter.InsertionEdits;
  finally
    mWriter.Deleted.Free;
    mWriter.Opened.Free;
  end;
end;

end.
