/// <summary>Geerbte Mitglieder in der Gliederung: welche Typen gefragt werden, die Antwort und
/// „Überschreiben“.</summary>
/// <remarks>
/// Geerbte Mitglieder in der Gliederung (#2581), ohne VCL und Open Tools API:
/// - TypesOf nennt die Klassen und Interfaces, für die das Fenster atlas.server.inheritedMembers fragt;
///   FromJson liest die Antwort.
/// - OverrideEdit baut für „Überschreiben“ die Deklaration mit override vor dem end des Typs; den Rumpf legt
///   danach die Code-Aktion „Methodenrümpfe erzeugen“ an.</remarks>
unit Atlas.IDE.Editor.Outline.Internals.InheritedPlan;

interface

uses
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Outline.Contract,
  Atlas.IDE.Editor.Outline.Contract.Ancestors;

type
  /// <summary>Rechnung der geerbten Mitglieder; ohne Zustand.</summary>
  TAtlasOutlineInheritedPlan = class(TInterfacedObject, IAtlasOutlineInheritedPlan)
  public
    /// <inheritdoc/>
    function TypesOf(const ANodes: TAtlasOutlineNodes): TArray<Integer>;
    /// <inheritdoc/>
    function TypeNames(const ANodes: TAtlasOutlineNodes): TArray<string>;
    /// <inheritdoc/>
    function FromJson(const ATypeName, AText: string; out AResult: TAtlasOutlineInherited): Boolean;
    /// <inheritdoc/>
    function OverrideEdit(const ANodes: TAtlasOutlineNodes; const ATarget: TAtlasOutlineOverride;
      const AFileName, AText: string; out AEdit: TLspWorkspaceEdit; out ADeclarationLine: Integer): Boolean;
    /// <summary>Deklaration der Überschreibung aus dem Kopf im Vorfahr: ohne virtual, dynamic, abstract und
    /// reintroduce, dafür override (overload bleibt).</summary>
    class function OverrideDeclaration(const ASignature: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Text.Names,
  Atlas.Plugin.Lsp.Contract;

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

{ TAtlasOutlineInheritedPlan }

function TAtlasOutlineInheritedPlan.TypesOf(const ANodes: TAtlasOutlineNodes): TArray<Integer>;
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

function TAtlasOutlineInheritedPlan.TypeNames(const ANodes: TAtlasOutlineNodes): TArray<string>;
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

function TAtlasOutlineInheritedPlan.FromJson(const ATypeName, AText: string;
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

/// <summary>Text, den „Überschreiben“ vor das end des Typs setzt: Sichtbarkeit und Deklaration, je eine Zeile mit
/// ALineBreak; AIndent: Einzug des Typs.</summary>
function OverrideText(const ATarget: TAtlasOutlineOverride; const AIndent, ALineBreak: string): string;
begin
  Result := AIndent + ATarget.Visibility + ALineBreak + AIndent + '  ' +
    TAtlasOutlineInheritedPlan.OverrideDeclaration(ATarget.Signature) + ALineBreak;
end;

function TAtlasOutlineInheritedPlan.OverrideEdit(const ANodes: TAtlasOutlineNodes;
  const ATarget: TAtlasOutlineOverride; const AFileName, AText: string; out AEdit: TLspWorkspaceEdit;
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
  mLineBreak := TTextLines.LineBreakOf(AText);
  mLines := TTextLines.SplitAtLineFeed(AText);
  Result := (ATarget.TypeNode >= 0) and (ATarget.TypeNode <= High(ANodes));
  if Result then
  begin
    mType := ANodes[ATarget.TypeNode];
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
  mTextEdit.NewText := OverrideText(ATarget, Copy(mLines[mType.EndLine], 1,
    Length(mLines[mType.EndLine]) - Length(TrimLeft(mLines[mType.EndLine]))), mLineBreak);
  AEdit.Files := [Default(TLspFileEdits)];
  AEdit.Files[0].FileName := AFileName;
  AEdit.Files[0].Edits := [mTextEdit];
  ADeclarationLine := mType.EndLine + 1;
end;

end.
