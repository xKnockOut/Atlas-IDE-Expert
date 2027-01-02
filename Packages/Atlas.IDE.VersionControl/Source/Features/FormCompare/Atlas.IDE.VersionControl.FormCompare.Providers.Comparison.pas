/// <summary>Austausch des Formularvergleichs mit dem Server (atlas.server.compareForms), Fassungen als Text.</summary>
/// <remarks>
/// Formularvergleich (#2583) ohne IDE und Texte der Oberfläche: Argumente bauen, Antwort lesen, Pfad einer Komponente
/// im Designer und Umwandlung binärer Formulare. Ohne Zustand.</remarks>
unit Atlas.IDE.VersionControl.FormCompare.Providers.Comparison;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.FormCompare.Contract;

type
  /// <summary>IAtlasFormComparison über JSON und die Formatumwandlung der RTL.</summary>
  TAtlasFormComparison = class(TInterfacedObject, IAtlasFormComparison)
  public
    /// <inheritdoc/>
    function Command: string;
    /// <inheritdoc/>
    function Arguments(const AOld, ANew: TBytes): string;
    /// <inheritdoc/>
    function Parse(const AText: string; out AChanges: TAtlasFormChanges): Boolean;
    /// <inheritdoc/>
    function IsUnreadable(const AText: string): Boolean;
    /// <inheritdoc/>
    function DesignerPath(const AChange: TAtlasFormChange; out APath: string): Boolean;
    /// <inheritdoc/>
    function TryText(const AContent: TBytes; out AText, AReason: string): Boolean;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  System.NetEncoding,
  Atlas.Text.Json,
  Atlas.Plugin.Files.TextFile;

const
  /// <summary>Serverbefehl für den Vergleich.</summary>
  cCommand = 'atlas.server.compareForms';
  /// <summary>Namen der Änderungsarten in der Antwort des Servers.</summary>
  cKinds: array[TAtlasFormChangeKind] of string = ('added', 'removed', 'renamed', 'moved', 'typeChanged',
    'propertyAdded', 'propertyRemoved', 'propertyChanged');

/// <summary>Eine Änderung aus der Antwort; eine unbekannte Art zählt als geänderte Eigenschaft.</summary>
function ChangeOf(AItem: TJSONObject): TAtlasFormChange;
var
  mKind: TAtlasFormChangeKind;
  mName: string;
begin
  Result := Default(TAtlasFormChange);
  Result.Kind := TAtlasFormChangeKind.PropertyChanged;
  mName := TJsonRead.Text(AItem, 'kind');
  for mKind := Low(TAtlasFormChangeKind) to High(TAtlasFormChangeKind) do
  begin
    if mName = cKinds[mKind] then
    begin
      Result.Kind := mKind;
    end;
  end;
  Result.Component := TJsonRead.Text(AItem, 'component');
  Result.TypeName := TJsonRead.Text(AItem, 'type');
  Result.Parent := TJsonRead.Text(AItem, 'parent');
  Result.PropertyName := TJsonRead.Text(AItem, 'property');
  Result.OldValue := TJsonRead.Text(AItem, 'old');
  Result.NewValue := TJsonRead.Text(AItem, 'new');
  Result.IsInherited := TJsonRead.Text(AItem, 'object') = 'inherited';
  Result.IsPosition := TJsonRead.Flag(AItem, 'position');
  Result.IsData := TJsonRead.Flag(AItem, 'data');
  Result.OldSize := TJsonRead.Int64Or(AItem, 'oldSize', 0);
  Result.NewSize := TJsonRead.Int64Or(AItem, 'newSize', 0);
end;

/// <summary>Binäres Formular AContent als Text; EStreamError bei beschädigten Daten.</summary>
function BinaryFormText(const AContent: TBytes): string;
const
  /// <summary>Erstes Byte des Ressourcenkopfs, den die IDE vor binäre Formulare schreibt.</summary>
  cResourceMark = $FF;
var
  mInput: TBytesStream;
  mOutput: TStringStream;
begin
  mOutput := nil;
  mInput := TBytesStream.Create(AContent);
  try
    mOutput := TStringStream.Create('', TEncoding.UTF8);
    if AContent[0] = cResourceMark then
    begin
      ObjectResourceToText(mInput, mOutput);
    end
    else
    begin
      ObjectBinaryToText(mInput, mOutput);
    end;
    Result := mOutput.DataString;
  finally
    mOutput.Free;
    mInput.Free;
  end;
end;

{ TAtlasFormComparison }

function TAtlasFormComparison.Command: string;
begin
  Result := cCommand;
end;

function TAtlasFormComparison.Arguments(const AOld, ANew: TBytes): string;
var
  mItem: TJSONObject;
  mBase64: TBase64Encoding;
  mList: TJSONArray;
begin
  mItem := TJSONObject.Create;
  mList := TJSONArray.Create;
  mList.AddElement(mItem);
  // Ohne Zeilenumbrüche: TNetEncoding.Base64 bricht nach 76 Zeichen um.
  mBase64 := TBase64Encoding.Create(0);
  try
    mItem.AddPair('old', mBase64.EncodeBytesToString(AOld));
    mItem.AddPair('new', mBase64.EncodeBytesToString(ANew));
  finally
    mBase64.Free;
  end;
  Result := TJsonBuild.TextAndFree(mList);
end;

function TAtlasFormComparison.Parse(const AText: string; out AChanges: TAtlasFormChanges): Boolean;
var
  mAnswer: TJSONObject;
  mItems: TArray<TJSONObject>;
  mIndex: Integer;
begin
  AChanges := nil;
  mAnswer := TJsonRead.ParseObject(AText);
  try
    Result := TJsonRead.Items(mAnswer, 'changes') <> nil;
    mItems := TJsonRead.Objects(mAnswer, 'changes');
    SetLength(AChanges, Length(mItems));
    for mIndex := 0 to High(mItems) do
    begin
      AChanges[mIndex] := ChangeOf(mItems[mIndex]);
    end;
  finally
    mAnswer.Free;
  end;
end;

function TAtlasFormComparison.IsUnreadable(const AText: string): Boolean;
var
  mAnswer: TJSONObject;
begin
  mAnswer := TJsonRead.ParseObject(AText);
  try
    Result := TJsonRead.Flag(mAnswer, 'unreadable');
  finally
    mAnswer.Free;
  end;
end;

function TAtlasFormComparison.DesignerPath(const AChange: TAtlasFormChange; out APath: string): Boolean;
begin
  // Das Formular selbst hat keine Eltern: leerer Pfad.
  APath := AChange.Component;
  if AChange.Parent = '' then
  begin
    APath := '';
  end;
  Result := AChange.Kind <> TAtlasFormChangeKind.Removed;
end;

/// <summary>AContent als Text. Folgt auf die BOM kein gültiges UTF-8, gilt der Rest als ANSI, statt dass der Vergleich
/// mit einer Ausnahme endet (#4352).</summary>
function PlainText(const AContent: TBytes): string;
var
  mBom: TBytes;
  mContent: TBytes;
begin
  mContent := AContent;
  mBom := TEncoding.UTF8.GetPreamble;
  if (Length(AContent) > Length(mBom)) and CompareMem(@AContent[0], @mBom[0], Length(mBom)) and
    not TAtlasTextFile.IsUtf8(AContent, Length(mBom)) then
  begin
    mContent := Copy(AContent, Length(mBom), Length(AContent) - Length(mBom));
  end;
  Result := TAtlasTextFile.Decode(mContent).Text;
end;

function TAtlasFormComparison.TryText(const AContent: TBytes; out AText, AReason: string): Boolean;
begin
  Result := True;
  AText := '';
  AReason := '';
  if not TAtlasTextFile.IsBinaryForm(AContent) then
  begin
    AText := PlainText(AContent);
    Exit;
  end;
  try
    AText := BinaryFormText(AContent);
  except
    on E: EStreamError do
    begin
      AReason := E.Message;
      Result := False;
    end;
  end;
end;

end.
