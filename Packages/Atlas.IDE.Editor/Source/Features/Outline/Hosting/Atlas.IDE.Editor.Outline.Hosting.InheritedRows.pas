/// <summary>Zeilen der geerbten Mitglieder in der Liste der Gliederung.</summary>
/// <remarks>
/// Build hängt unter jeden Typ, zu dem Geerbtes vorliegt (#2581), nach seinen eigenen Mitgliedern je Vorfahr eine
/// Gruppenzeile „geerbt von TBasis“ und darunter dessen Mitglieder: abstrakte, die bis hierher niemand überschreibt,
/// zuerst, dann die übrigen in Quelltextreihenfolge, überschriebene gekennzeichnet. Vorfahren aus Bibliotheken (RTL,
/// VCL) sind zugeklappt. Bricht die Kette ab, steht darunter „Vorfahr TFoo nicht gefunden“. Die Zeilen tragen die Art
/// Extra und zeigen auf die Beschreibungen in AExtras.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.InheritedRows;

interface

uses
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Contract.Ancestors,
  Atlas.IDE.Editor.Outline.Hosting.ExtraRows;

type
  /// <summary>Baut die Zeilen der geerbten Mitglieder.</summary>
  TAtlasOutlineInheritedRows = class
  public
    /// <summary>ARows mit den geerbten Zeilen aus AInherited unter den Typen ATypes
    /// (IAtlasOutlineInheritedPlan.TypesOf); AExtras beschreibt sie.</summary>
    class function Build(const ANodes: TAtlasOutlineNodes; const ARows: TArray<TAtlasOutlineRow>;
      const ATypes: TArray<Integer>; const AInherited: TAtlasOutlineInheritedSet;
      out AExtras: TAtlasOutlineExtraRows): TArray<TAtlasOutlineRow>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Names,
  Atlas.IDE.Editor.Outline.Hosting.Texts;

/// <summary>Je Knoten (ACount), ob er in ATypes steht.</summary>
function TypeFlags(const ATypes: TArray<Integer>; ACount: Integer): TArray<Boolean>;
var
  mType: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mType in ATypes do
  begin
    Result[mType] := True;
  end;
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

{ TAtlasOutlineInheritedRows }

class function TAtlasOutlineInheritedRows.Build(const ANodes: TAtlasOutlineNodes;
  const ARows: TArray<TAtlasOutlineRow>; const ATypes: TArray<Integer>; const AInherited: TAtlasOutlineInheritedSet;
  out AExtras: TAtlasOutlineExtraRows): TArray<TAtlasOutlineRow>;
var
  mBuilder: TInheritedRowsBuilder;
  mIndex, mEnd, mRow: Integer;
  mInherited: TAtlasOutlineInherited;
  mIsType: TArray<Boolean>;
begin
  mIsType := TypeFlags(ATypes, Length(ANodes));
  mBuilder := TInheritedRowsBuilder.Create;
  try
    mIndex := 0;
    while mIndex <= High(ARows) do
    begin
      mBuilder.AddRow(ARows[mIndex]);
      if (ARows[mIndex].Kind <> TAtlasOutlineRowKind.Node) or not mIsType[ARows[mIndex].Node] or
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

end.
