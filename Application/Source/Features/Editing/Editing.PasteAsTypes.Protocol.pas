/// <summary>Einfügen als Delphi-Typen über das Protokoll: Befehl atlas.server.pasteAs.</summary>
/// <remarks>
/// Einfügen als Delphi-Typen (#2558) über das Protokoll: Befehl atlas.server.pasteAs.
///   [uri, line, text, {"rootName": "TRoot", "objectKind": "record"|"class"}, options?]
///   line (0-basiert) ist die Zeile der Einfügestelle in uri (Dokument vorher geschickt); text der Inhalt der
///   Zwischenablage; options die FormattingOptions des Editors ({tabSize, insertSpaces}), darüber gelten
///   .editorconfig und "format". Antwort {"kind": "json"|"table", "code": "…"} mit ganzen Zeilen samt Zeilenende,
///   {"kind": "none"} ohne erkannten Inhalt, {"kind": "tooLarge"} bei mehr als TPasteAsTypes.cMaxLength Zeichen.
/// Die Logik liegt in Editing.PasteAsTypes.</remarks>
unit Editing.PasteAsTypes.Protocol;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Editing.PasteAsTypes.Code;

type
  /// <summary>Optionen für AUri mit den Editor-Optionen AEditorOptions (nil = keine): Präfixe aus naming-prefix,
  /// Einrückung aus dem Formatstil.</summary>
  TPasteAsOptionsFunc = reference to function(const AUri: string; const AEditorOptions: TJSONValue):
    TPasteAsOptions;

  TPasteAsProtocol = class
  public const
    cCommand = 'atlas.server.pasteAs';
  public
    /// <summary>Antwort auf AArguments (siehe oben); der Aufrufer übernimmt sie. Ungültige Argumente ergeben
    /// EArgumentException.</summary>
    class function Execute(const AStore: IDocumentStore; const AOptionsFor: TPasteAsOptionsFunc;
      const AArguments: TJSONArray): TJSONValue; static;
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.Common.Localization.Texts,
  Editing.PasteAsTypes,
  System.Generics.Collections;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TPasteAsText = (ArgumentsMissing, DocumentNotOpen);

const
  cTexts: array[TPasteAsText] of TAtlasText = (
    (De: 'Argumente "uri", "line" und "text" fehlen'; En: 'Arguments "uri", "line" and "text" missing'),
    (De: 'Dokument ist nicht geöffnet: %s'; En: 'Document is not open: %s'));

  cKindNames: array[TPasteAsKind] of string = ('none', 'json', 'table', 'tooLarge');

{$SCOPEDENUMS OFF}

/// <summary>Wurzelname und Art der Objekte aus AValue (nil oder kein Objekt: Vorgaben).</summary>
procedure ReadChoice(const AValue: TJSONValue; var AOptions: TPasteAsOptions);
var
  mObject: TJSONObject;
  mItem: TJSONValue;
begin
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mObject := TJSONObject(AValue);
  mItem := mObject.GetValue('rootName');
  if (mItem is TJSONString) and not (mItem is TJSONNumber) then
  begin
    AOptions.RootName := TPasteAsCode.RootTypeName(mItem.Value);
  end;
  mItem := mObject.GetValue('objectKind');
  if (mItem <> nil) and SameText(mItem.Value, 'class') then
  begin
    AOptions.ObjectKind := TPasteAsObjectKind.ClassType;
  end;
end;

{ TPasteAsProtocol }

class function TPasteAsProtocol.Execute(const AStore: IDocumentStore; const AOptionsFor: TPasteAsOptionsFunc;
  const AArguments: TJSONArray): TJSONValue;
var
  mUri, mCode: string;
  mLine: Integer;
  mDocument: ITextDocument;
  mEditorOptions, mChoice: TJSONValue;
  mOptions: TPasteAsOptions;
  mKind: TPasteAsKind;
  mResult: TJSONObject;
begin
  if (AArguments = nil) or (AArguments.Count < 3) or not (AArguments.Items[1] is TJSONNumber) or
    not (AArguments.Items[2] is TJSONString) or (AArguments.Items[2] is TJSONNumber) then
  begin
    raise EArgumentException.Create(cTexts[TPasteAsText.ArgumentsMissing].Text);
  end;
  mUri := AArguments.Items[0].Value;
  mLine := TJSONNumber(AArguments.Items[1]).AsInt;
  if not AStore.TryGet(mUri, mDocument) then
  begin
    raise EArgumentException.Create(cTexts[TPasteAsText.DocumentNotOpen].Fmt([mUri]));
  end;
  mChoice := nil;
  mEditorOptions := nil;
  if AArguments.Count > 3 then
  begin
    mChoice := AArguments.Items[3];
  end;
  if AArguments.Count > 4 then
  begin
    mEditorOptions := AArguments.Items[4];
  end;
  mOptions := AOptionsFor(mUri, mEditorOptions);
  ReadChoice(mChoice, mOptions);
  mOptions.LineBreak := TTextLines.LineBreakOf(mDocument.Text);
  mOptions.InTypeSection := TPasteAsTypes.InTypeSection(mDocument.Text, mLine);
  mKind := TPasteAsTypes.Convert(AArguments.Items[2].Value, mOptions, mCode);
  mResult := TJSONObject.Create;
  mResult.AddPair('kind', cKindNames[mKind]);
  if mCode <> '' then
  begin
    mResult.AddPair('code', mCode);
  end;
  Result := mResult;
end;

initialization
  TAtlasTextTables.Add('Editing.PasteAsTypes.Protocol', cTexts);

end.
