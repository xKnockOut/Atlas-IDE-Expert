/// <summary>Strukturierter Vergleich zweier Fassungen für das IDE-Plugin: Formulare nach Komponenten
/// (atlas.server.compareForms, #2583).</summary>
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
///   lässt}; leere Texte und false fehlen.
/// Der Befehl liest und schreibt keine Dateien.</remarks>
unit Lsp.VersionCompare;

interface

uses
  System.SysUtils,
  System.JSON;

type
  /// <summary>Vergleicht zwei Stände einer Formulardatei oder Unit für die Serverbefehle.</summary>
  TLspVersionCompare = class
  public const
    cFormsCommand = 'atlas.server.compareForms';
  public
    /// <summary>Befehl atlas.server.compareForms; der Aufrufer übernimmt das Ergebnis.</summary>
    class function Forms(const AArguments: TJSONArray): TJSONValue; static;
  end;

implementation

uses
  System.NetEncoding,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.BinaryForm,
  Atlas.Common.Dfm.FormCompare,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Meldungen der Vergleichsbefehle.</summary>
  TVersionCompareText = (Arguments);

const
  cTexts: array[TVersionCompareText] of TAtlasText = (
    (De: 'Argumente: [{"old": Base64, "new": Base64}]';
     En: 'Arguments: [{"old": Base64, "new": Base64}]'));
  /// <summary>Namen der Änderungsarten in der Antwort.</summary>
  cFormKinds: array[TFormChangeKind] of string = ('added', 'removed', 'renamed', 'moved', 'typeChanged',
    'propertyAdded', 'propertyRemoved', 'propertyChanged');
  /// <summary>Schlüsselwort der Objektart in der Antwort.</summary>
  cObjectKinds: array[TDfmObjectKind] of string = ('object', 'inherited', 'inline', 'item');
  cOld = 'old';
  cNew = 'new';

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

{ TLspVersionCompare }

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

initialization
  TAtlasTextTables.Add('Lsp.VersionCompare', cTexts);

end.
