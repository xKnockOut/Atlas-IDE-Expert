/// <summary>Austausch des Strukturvergleichs mit dem Server (atlas.server.compareUnits).</summary>
/// <remarks>
/// Strukturvergleich (#3954) ohne IDE und Texte der Oberfläche: Argumente aus beiden Ständen und den anderen Units der
/// Änderung bauen und die Antwort lesen. Ohne Zustand.</remarks>
unit Atlas.IDE.VersionControl.StructureView.Providers.Comparison;

interface

uses
  Atlas.IDE.VersionControl.StructureView.Contract;

type
  /// <summary>IAtlasStructureComparison über JSON.</summary>
  TAtlasStructureComparison = class(TInterfacedObject, IAtlasStructureComparison)
  public
    /// <inheritdoc/>
    function Command: string;
    /// <inheritdoc/>
    function Arguments(const AVersions: TAtlasStructureVersions; const AUnits: TArray<TAtlasStructureUnit>): string;
    /// <inheritdoc/>
    function Parse(const AText: string; out AAnswer: TAtlasStructureAnswer): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  System.JSON,
  System.NetEncoding,
  Atlas.Text.Json;

const
  /// <summary>Serverbefehl für den Vergleich.</summary>
  cCommand = 'atlas.server.compareUnits';
  /// <summary>Namen der Änderungsarten in der Antwort des Servers.</summary>
  cKinds: array[TAtlasStructureChangeKind] of string = ('changed', 'added', 'removed', 'moved', 'movedToUnit',
    'renamed', 'identifierRenamed');
  /// <summary>Alter und neuer Stand: Texte in den Argumenten, Zeilen in der Antwort.</summary>
  cOld = 'old';
  cNew = 'new';

/// <summary>Zeilenblöcke aus dem Feld AName: [von, bis, …].</summary>
function LinesFrom(AItem: TJSONObject; const AName: string): TArray<TAtlasStructureLines>;
var
  mItems: TArray<Integer>;
  mIndex: Integer;
begin
  mItems := TJsonRead.Ints(AItem, AName);
  Result := nil;
  SetLength(Result, Length(mItems) div 2);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].First := mItems[2 * mIndex];
    Result[mIndex].Last := mItems[2 * mIndex + 1];
  end;
end;

/// <summary>Eine Änderung aus der Antwort; eine unbekannte Art zählt als geändert.</summary>
function ChangeFrom(AItem: TJSONObject): TAtlasStructureChange;
begin
  Result := Default(TAtlasStructureChange);
  Result.Kind := TAtlasStructureChangeKind(Max(0, IndexStr(TJsonRead.Text(AItem, 'kind'), cKinds)));
  Result.Name := TJsonRead.Text(AItem, 'name');
  Result.OldName := TJsonRead.Text(AItem, 'oldName');
  Result.NewName := TJsonRead.Text(AItem, 'newName');
  Result.AddedLines := TJsonRead.IntOr(AItem, 'added', 0);
  Result.RemovedLines := TJsonRead.IntOr(AItem, 'removed', 0);
  Result.Relocated := TJsonRead.Flag(AItem, 'relocated');
  Result.Place := TJsonRead.Text(AItem, 'place');
  Result.OldPlace := TJsonRead.Text(AItem, 'oldPlace');
  Result.TargetUnit := TJsonRead.Text(AItem, 'targetUnit');
  Result.TargetName := TJsonRead.Text(AItem, 'targetName');
  Result.TargetLine := TJsonRead.IntOr(AItem, 'targetLine', 0);
  Result.BodyChanged := TJsonRead.Flag(AItem, 'bodyChanged');
  Result.Places := TJsonRead.IntOr(AItem, 'places', 0);
  Result.OldLines := LinesFrom(AItem, cOld);
  Result.NewLines := LinesFrom(AItem, cNew);
  Result.OldLine := TJsonRead.IntOr(AItem, 'oldFrom', 0);
  Result.NewLine := TJsonRead.IntOr(AItem, 'newFrom', 0);
end;

/// <summary>Beide Fassungen als Base64 in AItem; mit BOM, damit der Server Umlaute nicht in der ANSI-Codepage liest.
/// </summary>
procedure AddTexts(AItem: TJSONObject; const AOld, ANew: string);
var
  mBase64: TBase64Encoding;
begin
  // Ohne Zeilenumbrüche: TNetEncoding.Base64 bricht nach 76 Zeichen um.
  mBase64 := TBase64Encoding.Create(0);
  try
    AItem.AddPair(cOld, mBase64.EncodeBytesToString(TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(AOld)));
    AItem.AddPair(cNew, mBase64.EncodeBytesToString(TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(ANew)));
  finally
    mBase64.Free;
  end;
end;

{ TAtlasStructureComparison }

function TAtlasStructureComparison.Command: string;
begin
  Result := cCommand;
end;

function TAtlasStructureComparison.Arguments(const AVersions: TAtlasStructureVersions;
  const AUnits: TArray<TAtlasStructureUnit>): string;
var
  mList: TJSONArray;
  mItem: TJSONObject;
  mUnits: TJSONArray;
  mUnitItem: TJSONObject;
  mUnit: TAtlasStructureUnit;
begin
  mList := TJSONArray.Create;
  mItem := TJSONObject.Create;
  mList.AddElement(mItem);
  AddTexts(mItem, AVersions.Old.Text, AVersions.New.Text);
  mUnits := TJSONArray.Create;
  mItem.AddPair('units', mUnits);
  for mUnit in AUnits do
  begin
    mUnitItem := TJSONObject.Create;
    mUnits.AddElement(mUnitItem);
    mUnitItem.AddPair('file', mUnit.FileName);
    AddTexts(mUnitItem, mUnit.OldText, mUnit.NewText);
  end;
  Result := TJsonBuild.TextAndFree(mList);
end;

function TAtlasStructureComparison.Parse(const AText: string; out AAnswer: TAtlasStructureAnswer): Boolean;
var
  mAnswer: TJSONObject;
  mItems: TArray<TJSONObject>;
  mIndex: Integer;
begin
  AAnswer := Default(TAtlasStructureAnswer);
  mAnswer := TJsonRead.ParseObject(AText);
  try
    Result := TJsonRead.Items(mAnswer, 'changes') <> nil;
    AAnswer.Parsed := TJsonRead.Flag(mAnswer, 'parsed');
    AAnswer.Unchanged := TJsonRead.IntOr(mAnswer, 'unchanged', 0);
    mItems := TJsonRead.Objects(mAnswer, 'changes');
    SetLength(AAnswer.Changes, Length(mItems));
    for mIndex := 0 to High(mItems) do
    begin
      AAnswer.Changes[mIndex] := ChangeFrom(mItems[mIndex]);
    end;
  finally
    mAnswer.Free;
  end;
end;

end.
