/// <summary>Geerbte Mitglieder in der Gliederung: welche Typen gefragt werden und wie sie unter ihren Typ
/// kommen.</summary>
/// <remarks>
/// Geerbte Mitglieder in der Gliederung (#2581), ohne VCL und Open Tools API:
/// - TypesOf nennt die Klassen und Interfaces, für die das Fenster atlas.server.inheritedMembers fragt;
///   FromJson liest die Antwort.
/// - Rows hängt unter jeden Typ, zu dem Geerbtes vorliegt, nach seinen eigenen Mitgliedern je Vorfahr eine
///   Gruppenzeile „geerbt von TBasis“ und darunter dessen Mitglieder: abstrakte, die bis hierher niemand
///   überschreibt, zuerst, dann die übrigen in Quelltextreihenfolge, überschriebene gekennzeichnet. Vorfahren aus
///   Bibliotheken (RTL, VCL) sind zugeklappt. Bricht die Kette ab, steht darunter „Vorfahr TFoo nicht gefunden“.
///   Die Zeilen tragen die Art Extra und zeigen auf die Beschreibungen in AExtras.
/// - OverrideDeclaration und OverrideInsert bauen für „Überschreiben“ die Deklaration mit override und die
///   Stelle vor dem end des Typs; den Rumpf legt danach die Code-Aktion „Methodenrümpfe erzeugen“ an.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.InheritedPlan;

interface

uses
  Atlas.Plugin.Outline.Model,
  Atlas.Plugin.Lsp.WorkspaceEdits;

type
  TAtlasOutlineInheritedMember = record
    Name: string;
    /// <summary>method, constructor, property, field.</summary>
    Kind: string;
    /// <summary>Schlüsselwort der Sichtbarkeit (protected, public …).</summary>
    Visibility: string;
    /// <summary>Kopf der Deklaration im Vorfahr.</summary>
    Signature: string;
    FileName: string;
    Line: Integer;
    Character: Integer;
    IsAbstract: Boolean;
    Overridden: Boolean;
  end;

  TAtlasOutlineInheritedAncestor = record
    Name: string;
    UnitName: string;
    Library_: Boolean;
    Members: TArray<TAtlasOutlineInheritedMember>;
  end;

  /// <summary>Antwort des Servers für einen Typ der Gliederung.</summary>
  TAtlasOutlineInherited = record
    /// <summary>Name wie TypeName (ohne Typparameter).</summary>
    TypeName: string;
    /// <summary>Vorfahr, an dem die Kette abbrach; leer, wenn vollständig.</summary>
    Missing: string;
    Ancestors: TArray<TAtlasOutlineInheritedAncestor>;
  end;

  TAtlasOutlineInheritedSet = TArray<TAtlasOutlineInherited>;

{$SCOPEDENUMS ON}
  /// <summary>Group: „geerbt von …“; Member: geerbtes Mitglied; Open: abstrakt und nicht überschrieben;
  /// Overridden: hier überschrieben; Missing: Vorfahr nicht gefunden; Deleted: „Zeilen gelöscht“ (#2576).</summary>
  TAtlasOutlineExtraStyle = (Group, Member, Open, Overridden, Missing, Deleted);
{$SCOPEDENUMS OFF}

  /// <summary>Beschreibung einer Zeile ohne eigenen Knoten (Art Extra).</summary>
  TAtlasOutlineExtraRow = record
    Style: TAtlasOutlineExtraStyle;
    /// <summary>Hauptteil: Zeichen der Sichtbarkeit und Name bzw. Kopfzeile.</summary>
    Text: string;
    /// <summary>Gedämpft dahinter (Unit, „überschrieben“ …).</summary>
    Detail: string;
    /// <summary>Schlüssel zum Auf- und Zuklappen; leer bei Zeilen ohne Kinder.</summary>
    Path: string;
    /// <summary>Ohne Eingriff zugeklappt (Vorfahren aus Bibliotheken).</summary>
    StartsCollapsed: Boolean;
    /// <summary>Deklaration im Vorfahr; FileName leer ohne Ziel.</summary>
    FileName: string;
    Line: Integer;
    Character: Integer;
    /// <summary>Für „Überschreiben“: Kopf und Sichtbarkeit im Vorfahr.</summary>
    Signature: string;
    Visibility: string;
    /// <summary>Typ der Gliederung, unter dem die Zeile steht.</summary>
    TypeNode: Integer;
  end;

  TAtlasOutlineExtraRows = TArray<TAtlasOutlineExtraRow>;

  TAtlasOutlineInheritedPlan = class
  public
    /// <summary>Klassen und Interfaces der Gliederung, die einen Vorfahr haben können, in Baumreihenfolge.
    /// </summary>
    class function TypesOf(const ANodes: TAtlasOutlineNodes): TArray<Integer>; static;
    /// <summary>Namen der Typen aus TypesOf ohne Typparameter, wie der Server sie erwartet.</summary>
    class function TypeNames(const ANodes: TAtlasOutlineNodes): TArray<string>; static;
    /// <summary>Antwort von atlas.server.inheritedMembers für ATypeName; False ohne gültige Antwort.</summary>
    class function FromJson(const ATypeName, AText: string; out AResult: TAtlasOutlineInherited): Boolean; static;
    /// <summary>ARows mit den geerbten Zeilen aus AInherited unter ihren Typen; AExtras beschreibt sie.</summary>
    class function Rows(const ANodes: TAtlasOutlineNodes; const ARows: TArray<TAtlasOutlineRow>;
      const AInherited: TAtlasOutlineInheritedSet; out AExtras: TAtlasOutlineExtraRows): TArray<TAtlasOutlineRow>;
      static;
    /// <summary>Deklaration der Überschreibung aus dem Kopf im Vorfahr: ohne virtual, dynamic, abstract und
    /// reintroduce, dafür override (overload bleibt).</summary>
    class function OverrideDeclaration(const ASignature: string): string; static;
    /// <summary>Text, den „Überschreiben“ vor das end des Typs setzt: Sichtbarkeit und Deklaration, je eine
    /// Zeile mit ALineBreak; AIndent: Einzug des Typs.</summary>
    class function OverrideText(const AExtra: TAtlasOutlineExtraRow; const AIndent, ALineBreak: string): string;
      static;
    /// <summary>Änderung für „Überschreiben“ in AFileName mit dem Text AText: Sichtbarkeit und Deklaration vor dem
    /// end des Typs AExtra.TypeNode; ADeclarationLine: Zeile (0-basiert) der neuen Deklaration. False, wenn das end
    /// nicht in AText steht.</summary>
    class function OverrideEdit(const ANodes: TAtlasOutlineNodes; const AExtra: TAtlasOutlineExtraRow;
      const AFileName, AText: string; out AEdit: TLspWorkspaceEdit; out ADeclarationLine: Integer): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Names,
  Atlas.IDE.Editor.Outline.Hosting.Texts;

const
  /// <summary>Direktive der Überschreibung; Delphi-Syntax, nicht übersetzt.</summary>
  cOverride = 'override;';
  cDroppedDirectives: array [0 .. 4] of string = ('virtual', 'dynamic', 'abstract', 'reintroduce', 'override');

/// <summary>Stelle des ersten Semikolons außerhalb von Klammern in AText; 0 ohne.</summary>
function HeadEnd(const AText: string): Integer;
var
  mIndex, mDepth: Integer;
begin
  mDepth := 0;
  for mIndex := 1 to Length(AText) do
  begin
    case AText[mIndex] of
      '(': Inc(mDepth);
      ')': Dec(mDepth);
      ';':
        if mDepth <= 0 then
        begin
          Exit(mIndex);
        end;
    end;
  end;
  Result := 0;
end;

function MemberFromJson(AValue: TJSONObject): TAtlasOutlineInheritedMember;
begin
  Result := Default(TAtlasOutlineInheritedMember);
  Result.Name := AValue.GetValue<string>('name', '');
  Result.Kind := AValue.GetValue<string>('kind', '');
  Result.Visibility := AValue.GetValue<string>('visibility', '');
  Result.Signature := AValue.GetValue<string>('signature', '');
  Result.FileName := AValue.GetValue<string>('uri', '');
  Result.Line := AValue.GetValue<Integer>('line', 0);
  Result.Character := AValue.GetValue<Integer>('character', 0);
  Result.IsAbstract := AValue.GetValue<Boolean>('abstract', False);
  Result.Overridden := AValue.GetValue<Boolean>('overridden', False);
end;

function AncestorFromJson(AValue: TJSONObject): TAtlasOutlineInheritedAncestor;
var
  mMembers: TJSONArray;
  mItem: TJSONValue;
begin
  Result := Default(TAtlasOutlineInheritedAncestor);
  Result.Name := AValue.GetValue<string>('name', '');
  Result.UnitName := AValue.GetValue<string>('unit', '');
  Result.Library_ := AValue.GetValue<Boolean>('library', False);
  if AValue.TryGetValue<TJSONArray>('members', mMembers) then
  begin
    for mItem in mMembers do
    begin
      if mItem is TJSONObject then
      begin
        Result.Members := Result.Members + [MemberFromJson(TJSONObject(mItem))];
      end;
    end;
  end;
end;

/// <summary>Ist ANode ein Typ, dessen Vorfahren die Gliederung zeigen kann (Klasse, Interface)?</summary>
function HasAncestors(const ANode: TAtlasOutlineNode): Boolean;
begin
  Result := (ANode.Category = TAtlasOutlineCategory.TypeDecl) and not ANode.Hidden and
    (SameText(ANode.Detail, 'class') or SameText(ANode.Detail, 'interface'));
end;

/// <summary>Beschreibung der Zeile eines geerbten Mitglieds.</summary>
function MemberRow(const AMember: TAtlasOutlineInheritedMember; ATypeNode: Integer): TAtlasOutlineExtraRow;
var
  mMark: string;
begin
  Result := Default(TAtlasOutlineExtraRow);
  Result.Style := TAtlasOutlineExtraStyle.Member;
  if AMember.IsAbstract and not AMember.Overridden then
  begin
    Result.Style := TAtlasOutlineExtraStyle.Open;
    Result.Detail := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineInheritedOpen);
  end
  else if AMember.Overridden then
  begin
    Result.Style := TAtlasOutlineExtraStyle.Overridden;
    Result.Detail := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineInheritedOverridden);
  end;
  mMark := TAtlasOutline.VisibilityMark(TAtlasOutline.VisibilityOf(AMember.Visibility));
  Result.Text := Trim(mMark + ' ' + AMember.Name);
  Result.FileName := AMember.FileName;
  Result.Line := AMember.Line;
  Result.Character := AMember.Character;
  Result.Signature := AMember.Signature;
  Result.Visibility := AMember.Visibility;
  Result.TypeNode := ATypeNode;
end;

type
  /// <summary>Sammelt die Zeilen der Gliederung und die Beschreibungen der geerbten.</summary>
  TInheritedRowsBuilder = class
  private
    FRows: TList<TAtlasOutlineRow>;
    FExtras: TList<TAtlasOutlineExtraRow>;
    procedure Add(ATypeNode, ADepth: Integer; const AExtra: TAtlasOutlineExtraRow);
    procedure AddMembers(const AAncestor: TAtlasOutlineInheritedAncestor; ATypeNode, ADepth: Integer;
      AOpen: Boolean);
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddRow(const ARow: TAtlasOutlineRow);
    procedure AddType(const AInherited: TAtlasOutlineInherited; ATypeNode, ADepth: Integer);
  end;

constructor TInheritedRowsBuilder.Create;
begin
  inherited Create;
  FRows := TList<TAtlasOutlineRow>.Create;
  FExtras := TList<TAtlasOutlineExtraRow>.Create;
end;

destructor TInheritedRowsBuilder.Destroy;
begin
  FExtras.Free;
  FRows.Free;
  inherited Destroy;
end;

procedure TInheritedRowsBuilder.AddRow(const ARow: TAtlasOutlineRow);
begin
  FRows.Add(ARow);
end;

procedure TInheritedRowsBuilder.Add(ATypeNode, ADepth: Integer; const AExtra: TAtlasOutlineExtraRow);
var
  mRow: TAtlasOutlineRow;
begin
  mRow := Default(TAtlasOutlineRow);
  mRow.Node := ATypeNode;
  mRow.Depth := ADepth;
  mRow.Matched := True;
  mRow.Kind := TAtlasOutlineRowKind.Extra;
  mRow.Extra := FExtras.Count;
  FExtras.Add(AExtra);
  FRows.Add(mRow);
end;

procedure TInheritedRowsBuilder.AddMembers(const AAncestor: TAtlasOutlineInheritedAncestor;
  ATypeNode, ADepth: Integer; AOpen: Boolean);
var
  mMember: TAtlasOutlineInheritedMember;
begin
  for mMember in AAncestor.Members do
  begin
    if (mMember.IsAbstract and not mMember.Overridden) = AOpen then
    begin
      Add(ATypeNode, ADepth, MemberRow(mMember, ATypeNode));
    end;
  end;
end;

procedure TInheritedRowsBuilder.AddType(const AInherited: TAtlasOutlineInherited; ATypeNode, ADepth: Integer);
var
  mAncestor: TAtlasOutlineInheritedAncestor;
  mGroup: TAtlasOutlineExtraRow;
begin
  for mAncestor in AInherited.Ancestors do
  begin
    mGroup := Default(TAtlasOutlineExtraRow);
    mGroup.Style := TAtlasOutlineExtraStyle.Group;
    mGroup.Text := TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineInheritedFrom, [mAncestor.Name]);
    mGroup.Detail := mAncestor.UnitName;
    if mAncestor.Library_ then
    begin
      mGroup.Detail := mGroup.Detail + ' · ' +
        TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineInheritedLibrary);
    end;
    mGroup.Path := '#inherited/' + AInherited.TypeName + '/' + mAncestor.Name;
    mGroup.StartsCollapsed := mAncestor.Library_;
    mGroup.TypeNode := ATypeNode;
    Add(ATypeNode, ADepth, mGroup);
    // Abstrakte, die niemand überschreibt, oben im Block.
    AddMembers(mAncestor, ATypeNode, ADepth + 1, True);
    AddMembers(mAncestor, ATypeNode, ADepth + 1, False);
  end;
  if AInherited.Missing <> '' then
  begin
    mGroup := Default(TAtlasOutlineExtraRow);
    mGroup.Style := TAtlasOutlineExtraStyle.Missing;
    mGroup.Text := TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineInheritedMissing,
      [AInherited.Missing]);
    mGroup.TypeNode := ATypeNode;
    Add(ATypeNode, ADepth, mGroup);
  end;
end;

/// <summary>Geerbtes zum Typ ATypeName in AInherited; False ohne.</summary>
function InheritedOf(const AInherited: TAtlasOutlineInheritedSet; const ATypeName: string;
  out AResult: TAtlasOutlineInherited): Boolean;
var
  mItem: TAtlasOutlineInherited;
begin
  for mItem in AInherited do
  begin
    if SameText(mItem.TypeName, ATypeName) then
    begin
      AResult := mItem;
      Exit(True);
    end;
  end;
  AResult := Default(TAtlasOutlineInherited);
  Result := False;
end;

/// <summary>Index hinter dem Teilbaum der Zeile AIndex in ARows.</summary>
function SubtreeEnd(const ARows: TArray<TAtlasOutlineRow>; AIndex: Integer): Integer;
begin
  Result := AIndex + 1;
  while (Result <= High(ARows)) and (ARows[Result].Depth > ARows[AIndex].Depth) do
  begin
    Inc(Result);
  end;
end;

{ TAtlasOutlineInheritedPlan }

class function TAtlasOutlineInheritedPlan.TypesOf(const ANodes: TAtlasOutlineNodes): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(ANodes) do
  begin
    if HasAncestors(ANodes[mIndex]) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

class function TAtlasOutlineInheritedPlan.TypeNames(const ANodes: TAtlasOutlineNodes): TArray<string>;
var
  mTypes: TArray<Integer>;
  mIndex: Integer;
begin
  mTypes := TypesOf(ANodes);
  Result := nil;
  SetLength(Result, Length(mTypes));
  for mIndex := 0 to High(mTypes) do
  begin
    Result[mIndex] := TTextNames.WithoutGenerics(ANodes[mTypes[mIndex]].Name);
  end;
end;

class function TAtlasOutlineInheritedPlan.FromJson(const ATypeName, AText: string;
  out AResult: TAtlasOutlineInherited): Boolean;
var
  mValue: TJSONValue;
  mAncestors: TJSONArray;
  mItem: TJSONValue;
begin
  AResult := Default(TAtlasOutlineInherited);
  AResult.TypeName := ATypeName;
  mValue := TJSONObject.ParseJSONValue(AText);
  try
    Result := (mValue is TJSONObject) and TJSONObject(mValue).GetValue<Boolean>('found', False);
    if not Result then
    begin
      Exit;
    end;
    AResult.Missing := TJSONObject(mValue).GetValue<string>('missing', '');
    if TJSONObject(mValue).TryGetValue<TJSONArray>('ancestors', mAncestors) then
    begin
      for mItem in mAncestors do
      begin
        if mItem is TJSONObject then
        begin
          AResult.Ancestors := AResult.Ancestors + [AncestorFromJson(TJSONObject(mItem))];
        end;
      end;
    end;
  finally
    mValue.Free;
  end;
end;

class function TAtlasOutlineInheritedPlan.Rows(const ANodes: TAtlasOutlineNodes;
  const ARows: TArray<TAtlasOutlineRow>; const AInherited: TAtlasOutlineInheritedSet;
  out AExtras: TAtlasOutlineExtraRows): TArray<TAtlasOutlineRow>;
var
  mBuilder: TInheritedRowsBuilder;
  mIndex, mEnd, mRow: Integer;
  mInherited: TAtlasOutlineInherited;
begin
  mBuilder := TInheritedRowsBuilder.Create;
  try
    mIndex := 0;
    while mIndex <= High(ARows) do
    begin
      mBuilder.AddRow(ARows[mIndex]);
      if (ARows[mIndex].Kind <> TAtlasOutlineRowKind.Node) or not HasAncestors(ANodes[ARows[mIndex].Node]) or
        not InheritedOf(AInherited, TTextNames.WithoutGenerics(ANodes[ARows[mIndex].Node].Name), mInherited) then
      begin
        Inc(mIndex);
        Continue;
      end;
      // Nach den eigenen Mitgliedern des Typs, eine Ebene tiefer als er.
      mEnd := SubtreeEnd(ARows, mIndex);
      for mRow := mIndex + 1 to mEnd - 1 do
      begin
        mBuilder.AddRow(ARows[mRow]);
      end;
      mBuilder.AddType(mInherited, ARows[mIndex].Node, ARows[mIndex].Depth + 1);
      mIndex := mEnd;
    end;
    AExtras := mBuilder.FExtras.ToArray;
    Result := mBuilder.FRows.ToArray;
  finally
    mBuilder.Free;
  end;
end;

class function TAtlasOutlineInheritedPlan.OverrideDeclaration(const ASignature: string): string;
var
  mHeadEnd: Integer;
  mPart: string;
begin
  // "procedure Speichern(A: Integer; B: string); virtual; abstract;": Der Kopf endet am ersten Semikolon außerhalb
  // der Klammern, dahinter stehen die Direktiven.
  mHeadEnd := HeadEnd(ASignature);
  if mHeadEnd = 0 then
  begin
    Exit(Trim(ASignature) + '; ' + cOverride);
  end;
  Result := Trim(Copy(ASignature, 1, mHeadEnd)) + ' ';
  for mPart in Copy(ASignature, mHeadEnd + 1, MaxInt).Split([';']) do
  begin
    if (Trim(mPart) <> '') and not MatchText(Trim(mPart), cDroppedDirectives) then
    begin
      Result := Result + Trim(mPart) + '; ';
    end;
  end;
  Result := Result + cOverride;
end;

class function TAtlasOutlineInheritedPlan.OverrideEdit(const ANodes: TAtlasOutlineNodes;
  const AExtra: TAtlasOutlineExtraRow; const AFileName, AText: string; out AEdit: TLspWorkspaceEdit;
  out ADeclarationLine: Integer): Boolean;
var
  mLines: TArray<string>;
  mType: TAtlasOutlineNode;
  mTextEdit: TLspTextEdit;
  mLineBreak: string;
begin
  AEdit := Default(TLspWorkspaceEdit);
  ADeclarationLine := -1;
  mType := Default(TAtlasOutlineNode);
  mLineBreak := #13#10;
  if Pos(#13#10, AText) = 0 then
  begin
    mLineBreak := #10;
  end;
  mLines := AText.Replace(#13#10, #10).Split([#10]);
  Result := (AExtra.TypeNode >= 0) and (AExtra.TypeNode <= High(ANodes));
  if Result then
  begin
    mType := ANodes[AExtra.TypeNode];
    Result := (mType.EndLine > mType.StartLine) and (mType.EndLine <= High(mLines)) and
      StartsText('end', TrimLeft(mLines[mType.EndLine]));
  end;
  if not Result then
  begin
    Exit;
  end;
  mTextEdit := Default(TLspTextEdit);
  mTextEdit.StartPos.Line := mType.EndLine;
  mTextEdit.EndPos.Line := mType.EndLine;
  mTextEdit.NewText := OverrideText(AExtra, Copy(mLines[mType.EndLine], 1,
    Length(mLines[mType.EndLine]) - Length(TrimLeft(mLines[mType.EndLine]))), mLineBreak);
  AEdit.Files := [Default(TLspFileEdits)];
  AEdit.Files[0].FileName := AFileName;
  AEdit.Files[0].Edits := [mTextEdit];
  ADeclarationLine := mType.EndLine + 1;
end;

class function TAtlasOutlineInheritedPlan.OverrideText(const AExtra: TAtlasOutlineExtraRow;
  const AIndent, ALineBreak: string): string;
begin
  Result := AIndent + AExtra.Visibility + ALineBreak + AIndent + '  ' + OverrideDeclaration(AExtra.Signature) +
    ALineBreak;
end;

end.
