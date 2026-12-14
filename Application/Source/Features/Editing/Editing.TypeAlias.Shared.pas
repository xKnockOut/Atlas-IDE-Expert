unit Editing.TypeAlias.Shared;

// Gemeinsames von „Typ-Alias einführen und auflösen“ (#681): Hilfen für Knoten, Abschnitte und generische
// Parameter, die Zielsuche, Einführen und Auflösen brauchen, und das Sammeln der Änderungen je Datei.

interface

uses
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.TypeAlias;

/// <summary>Setzt AOut auf AReason; immer False.</summary>
function Fail(const AReason: string; out AOut: string): Boolean;

/// <summary>„Datei, Zeile n“ für Vorschau und Warnungen.</summary>
function Where(const AFileName: string; ALine: Integer): string;

/// <summary>Quelltext von ANode.</summary>
function NodeText(const AText: string; ANode: TSyntaxNode): string;

/// <summary>Darf ANode ein Alias werden? Nicht als ganze Typdeklaration (das ist schon einer) und nicht als offenes
/// Array eines Parameters (array of X wäre danach ein dynamisches Array).</summary>
function Allowed(ANode: TSyntaxNode): Boolean;

/// <summary>Generische Parameter der umgebenden Typen und Routinen von ANode.</summary>
function GenericParamsAround(ANode: TSyntaxNode): TArray<string>;

/// <summary>Die Namen aus AParams, die ANode als Typ nutzt, durch Komma getrennt.</summary>
function UsedParams(ANode: TSyntaxNode; const AParams: TArray<string>): string;

/// <summary>Abschnitt (interface, implementation) bzw. Wurzel, in dem ANode steht.</summary>
function SectionOf(ANode: TSyntaxNode): TSyntaxNode;

/// <summary>Steht ANode im interface-Teil?</summary>
function InInterface(ANode: TSyntaxNode): Boolean;

/// <summary>Typnamen in ANode (auch in Typargumenten und Elementen).</summary>
function NamesIn(ANode: TSyntaxNode): TArray<TSyntaxNode>;

type
  TFileChange = record
    FileName: string;
    Text: string;
    Tree: TSyntaxTree;
    Edits: TArray<TTextEdit>;
  end;

/// <summary>Prüft, dass jede Datei nach den Änderungen so fehlerfrei parst wie vorher, und baut das Ergebnis.
/// </summary>
function Finish(const AChanges: TArray<TFileChange>; var AResult: TTypeAliasResult; out AReason: string): Boolean;

/// <summary>Ersetzt den Bereich AStart..AStop durch AText.</summary>
function Edit(const ALines: TLineTable; AStart, AStop: Integer; const AText: string): TTextEdit;

/// <summary>Änderung an der Datei ASource, noch ohne Edits.</summary>
function FileChange(const ASource: TTypeAliasSource): TFileChange;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Documents.TextChanges,
  Editing.TypeAlias.Texts,
  Editing.TypeAlias.Names;

function Fail(const AReason: string; out AOut: string): Boolean;
begin
  AOut := AReason;
  Result := False;
end;

function Where(const AFileName: string; ALine: Integer): string;
begin
  Result := cTexts[TEditingTypeAliasText.Line].Fmt([ExtractFileName(AFileName), ALine + 1]);
end;

function NodeText(const AText: string; ANode: TSyntaxNode): string;
begin
  Result := Copy(AText, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

function Allowed(ANode: TSyntaxNode): Boolean;
var
  mParent: TSyntaxNode;
begin
  mParent := ANode.Parent;
  Result := (mParent <> nil) and (mParent.Kind <> TSyntaxKind.TypeDecl) and
    not ((ANode.Kind = TSyntaxKind.ArrayType) and (mParent.Kind = TSyntaxKind.Parameter));
  if Result and not TTypeAliasNames.IsTypeNode(mParent) and (mParent.Kind <> TSyntaxKind.GenericArgs) then
  begin
    Result := mParent.Kind in TTypeAliasNames.cDeclarationContexts;
  end;
end;

function GenericParamsAround(ANode: TSyntaxNode): TArray<string>;
var
  mCurrent, mParams: TSyntaxNode;
  mIndex: Integer;
begin
  Result := nil;
  mCurrent := ANode.Parent;
  while mCurrent <> nil do
  begin
    mParams := nil;
    if mCurrent.Kind in [TSyntaxKind.TypeDecl, TSyntaxKind.RoutineHeader] then
    begin
      mParams := mCurrent.FindChild(TSyntaxKind.GenericParams);
    end;
    if (mParams = nil) and (mCurrent.Kind = TSyntaxKind.RoutineDecl) and
      (mCurrent.FindChild(TSyntaxKind.RoutineHeader) <> nil) then
    begin
      mParams := mCurrent.FindChild(TSyntaxKind.RoutineHeader).FindChild(TSyntaxKind.GenericParams);
    end;
    if mParams <> nil then
    begin
      for mIndex := 0 to mParams.ChildCount - 1 do
      begin
        Result := Result + [mParams[mIndex].Name];
      end;
    end;
    mCurrent := mCurrent.Parent;
  end;
end;

function UsedParams(ANode: TSyntaxNode; const AParams: TArray<string>): string;
var
  mUsed: TArray<string>;
  mName: string;
begin
  Result := '';
  if AParams = nil then
  begin
    Exit;
  end;
  mUsed := nil;
  ANode.Walk(
    function(AChild: TSyntaxNode): Boolean
    begin
      if (AChild.Kind = TSyntaxKind.TypeReference) and (Pos('.', AChild.Name) = 0) and
        (IndexText(AChild.Name, AParams) >= 0) and (IndexText(AChild.Name, mUsed) < 0) then
      begin
        mUsed := mUsed + [AChild.Name];
      end;
      Result := True;
    end);
  for mName in mUsed do
  begin
    if Result = '' then
    begin
      Result := mName;
    end
    else
    begin
      Result := Result + ', ' + mName;
    end;
  end;
end;

function SectionOf(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := ANode;
  while (Result.Parent <> nil) and not (Result.Kind in [TSyntaxKind.InterfaceSection,
    TSyntaxKind.ImplementationSection]) do
  begin
    Result := Result.Parent;
  end;
end;

function InInterface(ANode: TSyntaxNode): Boolean;
begin
  Result := SectionOf(ANode).Kind = TSyntaxKind.InterfaceSection;
end;

function NamesIn(ANode: TSyntaxNode): TArray<TSyntaxNode>;
var
  mNames: TArray<TSyntaxNode>;
begin
  mNames := nil;
  ANode.Walk(
    function(AChild: TSyntaxNode): Boolean
    begin
      if AChild.Kind = TSyntaxKind.TypeReference then
      begin
        mNames := mNames + [AChild];
      end;
      Result := True;
    end);
  Result := mNames;
end;

function Finish(const AChanges: TArray<TFileChange>; var AResult: TTypeAliasResult; out AReason: string): Boolean;
var
  mChange: TFileChange;
  mItem: TTypeAliasFileEdits;
  mDiagnostic: TSyntaxDiagnostic;
begin
  for mChange in AChanges do
  begin
    if mChange.Edits = nil then
    begin
      Continue;
    end;
    // Vorher und nachher aus allen Zweigen (#3136): der Baum der eigenen Datei ist der aktive.
    if TSyntaxTreeCache.MoreErrors(mChange.Text, TTextChanges.Apply(mChange.Text, mChange.Edits), mDiagnostic) then
    begin
      Exit(Fail(cTexts[TEditingTypeAliasText.AfterTheChangeNoLonger].Fmt([ExtractFileName(mChange.FileName),
        mDiagnostic.StartPos.Line + 1, mDiagnostic.Message]), AReason));
    end;
    mItem.FileName := mChange.FileName;
    mItem.Edits := mChange.Edits;
    AResult.Files := AResult.Files + [mItem];
  end;
  Result := True;
end;

function Edit(const ALines: TLineTable; AStart, AStop: Integer; const AText: string): TTextEdit;
begin
  Result := TTextEdit.Create(TTextRange.Create(ALines.PositionAt(AStart), ALines.PositionAt(AStop)), AText);
end;

function FileChange(const ASource: TTypeAliasSource): TFileChange;
begin
  Result := Default(TFileChange);
  Result.FileName := ASource.FileName;
  Result.Text := ASource.Text;
  Result.Tree := ASource.Tree;
end;

end.
