/// <summary>Strukturierter Vergleich zweier Fassungen für das IDE-Plugin: Formulare nach Komponenten
/// (atlas.server.compareForms, #2583), Units nach Klassen und Methoden (atlas.server.compareUnits, #3954).</summary>
/// <remarks>
/// Strukturierter Vergleich zweier Fassungen einer Datei für das IDE-Plugin. Das Plugin liest beide Fassungen (aus
/// der Versionsverwaltung, von der Platte oder aus dem Designer) und schickt sie als Base64, weil der Server die
/// Vergleichsbasis nicht kennt und Bytes auch binäre Formulare und ANSI-Dateien unverändert tragen.
///
/// Befehl atlas.server.compareForms über workspace/executeCommand (#2583):
///   Argumente [{"old": Base64, "new": Base64}]; leer = die Fassung gibt es nicht.
///   Antwort {"changes": [{"kind": added, removed, renamed, moved, typeChanged, propertyAdded, propertyRemoved oder
///   propertyChanged, "component", "type", "object": object, inherited oder inline, "parent", "property", "old", "new",
///   "position": true bei reiner Position, "event": true bei Ereignissen, "data": true mit "oldSize" und "newSize" in
///   Bytes bei Binärdaten}], "unreadable": true ohne Änderungen, wenn sich eine Fassung nicht als Formular lesen
///   lässt}; leere Texte und false fehlen. Werte stehen lesbar da: 'Löschen' statt 'L'#246'schen', Listen mit einer
///   Zeile je Eintrag.
/// Befehl atlas.server.compareUnits (#3954):
///   Argumente [{"old": Base64, "new": Base64, "units": [{"file", "old": Base64, "new": Base64}]}]; units (darf
///   fehlen) sind die anderen Units desselben Commits, damit „entfernt“ von „in eine andere Unit verschoben“ zu
///   unterscheiden ist.
///   Antwort {"parsed": false, wenn sich ein Stand nicht parsen lässt (dann ohne Zeilen), "unchanged": Zahl der
///   unveränderten Einträge, "changes": [{"kind": changed, added, removed, moved, movedToUnit, renamed oder
///   identifierRenamed, "name" mit Typ und Parametertypen ("uses X" bei Units, ein Text bei allem, was zu keinem Teil
///   gehört, etwa Direktiven), "added" und "removed" in Zeilen, "relocated" bei changed und renamed: zugleich in der
///   Datei verschoben, "place" und "oldPlace", wenn sich Sichtbarkeit oder Abschnitt geändert haben, "targetUnit",
///   "targetName", "targetLine" (ab 1) und "bodyChanged" bei movedToUnit, "oldName", "newName" und "places" beim
///   umbenannten Bezeichner, "oldName" auch bei renamed und bei anderen Parametern, "old" und "new": alle Zeilenblöcke
///   [von, bis, …] ab 1, "oldFrom"/"oldTo" und "newFrom"/"newTo": der Block, an dem man den Eintrag liest (bei einer
///   Routine der Rumpf)}]}; leere Texte, 0 und false fehlen.
///   Mit "tree": true (#2055) stattdessen {"tree": alle Einträge beider Stände, siehe Lsp.Internals.VersionTree}.
///   Beide Formen stammen aus demselben Vergleich (TStructuredTree).
/// Die Befehle lesen und schreiben keine Dateien.</remarks>
unit Lsp.Adapters.VersionCompare;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  /// <summary>Vergleicht zwei Stände einer Formulardatei oder Unit für die Serverbefehle.</summary>
  TLspVersionCompare = class(TInterfacedObject, IServerCommandFeature)
  public const
    cFormsCommand = 'atlas.server.compareForms';
    cUnitsCommand = 'atlas.server.compareUnits';
  public
    /// <summary>Meldet die Befehle nebenläufig an; sie lesen nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Befehl atlas.server.compareForms; der Aufrufer übernimmt das Ergebnis.</summary>
    class function Forms(const AArguments: TJSONArray): TJSONValue; static;
    /// <summary>Befehl atlas.server.compareUnits; der Aufrufer übernimmt das Ergebnis.</summary>
    class function Units(const AArguments: TJSONArray): TJSONValue; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.NetEncoding,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.BinaryForm,
  Atlas.Common.Dfm.FormCompare,
  Atlas.Common.History.StructuredChanges,
  Atlas.Common.History.StructuredParts,
  Atlas.Common.History.StructuredTargets,
  Atlas.Common.History.StructuredTree,
  Atlas.Common.Localization.Texts,
  Lsp.Internals.VersionTree;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Vergleichsbefehle.</summary>
  TVersionCompareText = (Arguments, Rest);

const
  cTexts: array[TVersionCompareText] of TAtlasText = (
    (De: 'Argumente: [{"old": Base64, "new": Base64}]';
     En: 'Arguments: [{"old": Base64, "new": Base64}]'),
    (De: 'Übriges (Direktiven, lose Kommentare)';
     En: 'Everything else (directives, loose comments)'));
  /// <summary>Namen der Änderungsarten in der Antwort.</summary>
  cFormKinds: array[TFormChangeKind] of string = ('added', 'removed', 'renamed', 'moved', 'typeChanged',
    'propertyAdded', 'propertyRemoved', 'propertyChanged');
  /// <summary>Schlüsselwort der Objektart in der Antwort.</summary>
  cObjectKinds: array[TDfmObjectKind] of string = ('object', 'inherited', 'inline', 'item');
  /// <summary>Namen der Änderungsarten einer Unit in der Antwort.</summary>
  cUnitKinds: array[TStructuredChangeKind] of string = ('changed', 'added', 'removed', 'moved', 'movedToUnit',
    'renamed', 'identifierRenamed');
  cOld = 'old';
  cNew = 'new';
  /// <summary>Argument und Teil der Antwort: alle Einträge statt der Änderungen (#2055).</summary>
  cTree = 'tree';

{$SCOPEDENUMS OFF}

/// <summary>Fehler „ungültige Argumente“ mit der erwarteten Form.</summary>
function ArgumentError: EJsonRpcError;
begin
  Result := EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TVersionCompareText.Arguments].Text);
end;

/// <summary>Besteht AText nur aus Zeichen von Base64?</summary>
function IsBase64(const AText: string): Boolean;
var
  mChar: Char;
begin
  Result := True;
  for mChar in AText do
  begin
    if not CharInSet(mChar, ['A'..'Z', 'a'..'z', '0'..'9', '+', '/', '=']) then
    begin
      Result := False;
      Break;
    end;
  end;
end;

/// <summary>Bytes der Fassung AName; wirft, wenn sie fehlt oder kein Base64 ist.</summary>
function VersionOf(AVersions: TJSONObject; const AName: string): TBytes;
var
  mText: string;
begin
  if not TJsonRead.TryText(AVersions, AName, mText) or not IsBase64(mText) then
  begin
    raise ArgumentError;
  end;
  Result := TNetEncoding.Base64.DecodeStringToBytes(mText);
end;

/// <summary>Alte und neue Fassung aus den Argumenten; wirft bei fehlenden Angaben.</summary>
procedure ReadVersions(const AArguments: TJSONArray; out AOld, ANew: TBytes);
begin
  if (AArguments = nil) or (AArguments.Count < 1) or not (AArguments.Items[0] is TJSONObject) then
  begin
    raise ArgumentError;
  end;
  AOld := VersionOf(TJSONObject(AArguments.Items[0]), cOld);
  ANew := VersionOf(TJSONObject(AArguments.Items[0]), cNew);
end;

/// <summary>Text zu den Bytes einer Unit in ihrer Kodierung.</summary>
function UnitText(const ABytes: TBytes): string;
var
  mFormat: TFileFormat;
begin
  Result := TFileEncoding.Decode(ABytes, mFormat);
end;

/// <summary>Andere Units desselben Commits aus den Argumenten; wirft bei fehlenden Angaben.</summary>
function CommitUnits(const AArguments: TJSONArray): TArray<TStructuredUnitText>;
var
  mItems: TArray<TJSONObject>;
  mIndex: Integer;
begin
  mItems := TJsonRead.Objects(TJSONObject(AArguments.Items[0]), 'units');
  Result := nil;
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex].FileName := TJsonRead.Text(mItems[mIndex], 'file');
    Result[mIndex].OldText := UnitText(VersionOf(mItems[mIndex], cOld));
    Result[mIndex].NewText := UnitText(VersionOf(mItems[mIndex], cNew));
  end;
end;

/// <summary>Formulartext zu den Bytes einer .dfm/.fmx, auch binär.</summary>
function FormText(const ABytes: TBytes): string;
var
  mFormat: TFileFormat;
begin
  if not TDfmBinary.IsBinary(ABytes) or not TDfmBinary.ToText(ABytes, Result) then
  begin
    Result := TFileEncoding.Decode(ABytes, mFormat);
  end;
end;

/// <summary>Zeile der Antwort zu AChange; leere Texte und false fehlen.</summary>
function FormChangeJson(const AChange: TFormChange): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'kind', cFormKinds[AChange.Kind]);
  TJsonBuild.AddText(Result, 'component', AChange.Component);
  TJsonBuild.AddText(Result, 'type', AChange.TypeName);
  TJsonBuild.AddText(Result, 'object', cObjectKinds[AChange.ObjectKind]);
  TJsonBuild.AddText(Result, 'parent', AChange.Parent);
  TJsonBuild.AddText(Result, 'property', AChange.PropertyName);
  TJsonBuild.AddText(Result, cOld, AChange.OldValue);
  TJsonBuild.AddText(Result, cNew, AChange.NewValue);
  TJsonBuild.AddFlag(Result, 'position', AChange.IsPosition);
  TJsonBuild.AddFlag(Result, 'event', AChange.IsEvent);
  if AChange.IsData then
  begin
    TJsonBuild.AddFlag(Result, 'data', True);
    TJsonBuild.AddNumber(Result, 'oldSize', AChange.OldDataSize);
    TJsonBuild.AddNumber(Result, 'newSize', AChange.NewDataSize);
  end;
end;

/// <summary>Zeilenblöcke ABlocks ab 1: alle als AName, der Block AMain als AFrom und ATo; ohne Blöcke fehlen sie.
/// </summary>
procedure AddLines(AObject: TJSONObject; const ABlocks: TArray<TStructuredLines>; AMain: Integer;
  const AName, AFrom, ATo: string);
var
  mArray: TJSONArray;
  mBlock: TStructuredLines;
begin
  if AMain < 0 then
  begin
    Exit;
  end;
  TJsonBuild.AddNumber(AObject, AFrom, ABlocks[AMain].First + 1);
  TJsonBuild.AddNumber(AObject, ATo, ABlocks[AMain].Last + 1);
  mArray := TJSONArray.Create;
  AObject.AddPair(AName, mArray);
  for mBlock in ABlocks do
  begin
    mArray.Add(mBlock.First + 1);
    mArray.Add(mBlock.Last + 1);
  end;
end;

/// <summary>Name von AChange für die Antwort: Units mit uses davor, das Übrige als Text.</summary>
function UnitChangeName(const AChange: TStructuredChange): string;
begin
  Result := AChange.Name;
  if AChange.Part = TStructuredPartKind.UsedUnit then
  begin
    Result := 'uses ' + Result;
  end
  else if AChange.Part = TStructuredPartKind.Rest then
  begin
    Result := cTexts[TVersionCompareText.Rest].Text;
  end;
end;

/// <summary>Zeile der Antwort zu AChange; leere Texte, 0 und false fehlen.</summary>
function UnitChangeJson(const AChange: TStructuredChange): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'kind', cUnitKinds[AChange.Kind]);
  TJsonBuild.AddText(Result, 'name', UnitChangeName(AChange));
  TJsonBuild.AddNumber(Result, 'added', AChange.AddedLines);
  TJsonBuild.AddNumber(Result, 'removed', AChange.RemovedLines);
  TJsonBuild.AddFlag(Result, 'relocated', AChange.Relocated);
  TJsonBuild.AddText(Result, 'place', AChange.Place);
  TJsonBuild.AddText(Result, 'oldPlace', AChange.OldPlace);
  if AChange.Target.FileName <> '' then
  begin
    TJsonBuild.AddText(Result, 'targetUnit', AChange.Target.FileName);
    TJsonBuild.AddText(Result, 'targetName', AChange.Target.Name);
    TJsonBuild.AddNumber(Result, 'targetLine', AChange.Target.Line + 1);
    TJsonBuild.AddFlag(Result, 'bodyChanged', AChange.Target.BodyChanged);
  end;
  TJsonBuild.AddText(Result, 'oldName', AChange.OldName);
  TJsonBuild.AddText(Result, 'newName', AChange.NewName);
  TJsonBuild.AddNumber(Result, 'places', AChange.Places);
  AddLines(Result, AChange.OldLines, AChange.OldMain, cOld, 'oldFrom', 'oldTo');
  AddLines(Result, AChange.NewLines, AChange.NewMain, cNew, 'newFrom', 'newTo');
end;

{ TLspVersionCompare }

procedure TLspVersionCompare.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cFormsCommand, Forms);
  ARegistrar.RegisterConcurrent(cUnitsCommand, Units);
end;

class function TLspVersionCompare.Forms(const AArguments: TJSONArray): TJSONValue;
var
  mOld, mNew: TBytes;
  mAnswer: TJSONObject;
  mChanges: TJSONArray;
  mFound: TArray<TFormChange>;
  mChange: TFormChange;
  mReadable: Boolean;
begin
  ReadVersions(AArguments, mOld, mNew);
  mAnswer := TJSONObject.Create;
  mChanges := TJSONArray.Create;
  mAnswer.AddPair('changes', mChanges);
  mReadable := TFormCompare.TryCompare(FormText(mOld), FormText(mNew), mFound);
  for mChange in mFound do
  begin
    mChanges.AddElement(FormChangeJson(mChange));
  end;
  TJsonBuild.AddFlag(mAnswer, 'unreadable', not mReadable);
  Result := mAnswer;
end;

/// <summary>Antwort mit allen Einträgen beider Stände AOld und ANew.</summary>
function TreeJson(const AOld, ANew: TBytes): TJSONObject;
var
  mTree: TJSONObject;
begin
  mTree := TLspVersionTree.Compare(UnitText(AOld), UnitText(ANew));
  Result := TJSONObject.Create;
  Result.AddPair(cTree, mTree);
end;

class function TLspVersionCompare.Units(const AArguments: TJSONArray): TJSONValue;
var
  mOld, mNew: TBytes;
  mFound: TStructuredChanges;
  mChange: TStructuredChange;
  mAnswer: TJSONObject;
  mChanges: TJSONArray;
begin
  ReadVersions(AArguments, mOld, mNew);
  if TJsonRead.Flag(TJSONObject(AArguments.Items[0]), cTree) then
  begin
    Exit(TreeJson(mOld, mNew));
  end;
  mFound := TStructuredChangeList.Build(UnitText(mOld), UnitText(mNew), CommitUnits(AArguments));
  mAnswer := TJSONObject.Create;
  mAnswer.AddPair('parsed', TJSONBool.Create(mFound.Parsed));
  mAnswer.AddPair('unchanged', TJSONNumber.Create(mFound.Unchanged));
  mChanges := TJSONArray.Create;
  mAnswer.AddPair('changes', mChanges);
  for mChange in mFound.Changes do
  begin
    mChanges.AddElement(UnitChangeJson(mChange));
  end;
  Result := mAnswer;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.VersionCompare', cTexts);

end.
