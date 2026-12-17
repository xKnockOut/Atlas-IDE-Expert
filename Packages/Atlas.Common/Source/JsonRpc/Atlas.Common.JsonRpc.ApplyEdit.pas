/// <summary>workspace/applyEdit an den Client (#397): Fähigkeitsprüfung, Aufbau der Anfrage und Lesen der Antwort ohne
/// Transport.</summary>
/// <remarks>
/// workspace/applyEdit an den Client (#397): Änderungen des Servers an Dateien
/// (etwa die .dproj bei /define) gehen in die Puffer der IDE statt auf die
/// Platte, sonst überschreibt die IDE sie beim nächsten Speichern. Hier stehen
/// Fähigkeitsprüfung, Aufbau der Anfrage und Lesen der Antwort ohne Transport.</remarks>
unit Atlas.Common.JsonRpc.ApplyEdit;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Eine Datei in einem WorkspaceEdit mit mehreren Dateien (#297).</summary>
  TApplyEditChange = record
    FileName: string;
    /// <summary>Bisheriger Inhalt; bei New leer.</summary>
    OldText: string;
    NewText: string;
    /// <summary>Datei neu anlegen (documentChanges kind create).</summary>
    New: Boolean;
    /// <summary>Änderung an AFileName von AOldText zu ANewText; ANew legt die Datei neu an.</summary>
    class function Create(const AFileName, AOldText, ANewText: string; ANew: Boolean): TApplyEditChange; static;
  end;

  TApplyEdit = class
  public const
    cMethod = 'workspace/applyEdit';
  public
    /// <summary>Kündigt der Client in initialize capabilities.workspace.applyEdit an?</summary>
    class function ClientSupports(const AInitializeParams: TJSONObject): Boolean; static;
    /// <summary>WorkspaceEdit, das den ganzen Text AOldText der Datei AFileName durch ANewText ersetzt.
    /// Der Aufrufer übernimmt das Objekt.</summary>
    class function ReplaceAll(const AFileName, AOldText, ANewText: string): TJSONObject; static;
    /// <summary>WorkspaceEdit mit documentChanges: neue Dateien anlegen und füllen, vorhandene ganz ersetzen,
    /// in der Reihenfolge von AChanges. Der Aufrufer übernimmt das Objekt.</summary>
    class function Files(const AChanges: TArray<TApplyEditChange>): TJSONObject; static;
    /// <summary>WorkspaceEdit mit den Änderungen AEdits in einer Datei (changes). Der Aufrufer übernimmt das
    /// Objekt.</summary>
    class function TextEdits(const AFileName: string; const AEdits: TArray<TTextEdit>): TJSONObject; static;
    /// <summary>Hängt alle Einträge aus changes von ASource an changes von ATarget an (Kopien). Liest die URIs
    /// als Paare, nicht über GetValue&lt;T&gt;, das den Namen als JSON-Pfad an '.' trennt (F-18). Fehlt changes,
    /// gibt es EJSONException mit Meldung statt einer Zugriffsverletzung.</summary>
    class procedure MergeChanges(ATarget, ASource: TJSONObject); static;
    /// <summary>Vollständige Anfrage mit id AId; übernimmt AEdit. Der Aufrufer übernimmt das Ergebnis.</summary>
    class function Request(const AId, ALabel: string; AEdit: TJSONObject): TJSONObject; static;
    /// <summary>Antwort des Clients: True bei applied; sonst AReason (failureReason bzw. Fehlermeldung).</summary>
    class function ReadResult(const AResponse: TJSONObject; out AReason: string): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TApplyEditText = (NoAnswer, NotApplied, Error, NoChanges);

const
  cTexts: array[TApplyEditText] of TAtlasText = (
    (De: 'keine Antwort'; En: 'no answer'),
    (De: 'nicht übernommen'; En: 'not applied'),
    (De: 'Fehler'; En: 'error'),
    (De: 'WorkspaceEdit ohne Objekt „changes“'; En: 'WorkspaceEdit without object "changes"'));

{$SCOPEDENUMS OFF}

{ TApplyEdit }

class function TApplyEdit.ClientSupports(const AInitializeParams: TJSONObject): Boolean;
var
  mValue: Boolean;
begin
  Result := (AInitializeParams <> nil) and
    AInitializeParams.TryGetValue<Boolean>('capabilities.workspace.applyEdit', mValue) and mValue;
end;

{ TApplyEditChange }

class function TApplyEditChange.Create(const AFileName, AOldText, ANewText: string; ANew: Boolean): TApplyEditChange;
begin
  Result.FileName := AFileName;
  Result.OldText := AOldText;
  Result.NewText := ANewText;
  Result.New := ANew;
end;

{ TApplyEdit }

/// <summary>Bereich über den ganzen Text AText, Länge in UTF-16-Einheiten wie im LSP üblich.</summary>
function WholeRange(const AText: string): TTextRange;
var
  mLines: TArray<string>;
begin
  mLines := AText.Split([#10]);
  if Length(mLines) = 0 then
  begin
    mLines := [''];
  end;
  Result := TTextRange.Create(0, 0, High(mLines), Length(mLines[High(mLines)]));
end;

class function TApplyEdit.ReplaceAll(const AFileName, AOldText, ANewText: string): TJSONObject;
var
  mLines: TArray<string>;
  mLast: string;
  mEdit: TJSONObject;
  mEdits: TJSONArray;
  mChanges: TJSONObject;
begin
  // Ende des alten Texts: letzte Zeile, Länge in UTF-16-Einheiten wie im LSP üblich.
  mLines := AOldText.Split([#10]);
  if Length(mLines) = 0 then
  begin
    mLines := [''];
  end;
  mLast := mLines[High(mLines)];
  mEdit := TJSONObject.Create;
  mEdit.AddPair('range', TLspPositions.RangeToJson(TTextRange.Create(0, 0, High(mLines), Length(mLast))));
  mEdit.AddPair('newText', ANewText);
  mEdits := TJSONArray.Create;
  mEdits.AddElement(mEdit);
  mChanges := TJSONObject.Create;
  mChanges.AddPair(TDocumentUris.FromPath(AFileName), mEdits);
  Result := TJSONObject.Create;
  Result.AddPair('changes', mChanges);
end;

class function TApplyEdit.Files(const AChanges: TArray<TApplyEditChange>): TJSONObject;
var
  mChanges, mEdits: TJSONArray;
  mCreation, mOptions, mDocument, mEdit, mItem: TJSONObject;
  mChange: TApplyEditChange;
  mUri: string;
  mRange: TTextRange;
begin
  mChanges := TJSONArray.Create;
  for mChange in AChanges do
  begin
    mUri := TDocumentUris.FromPath(mChange.FileName);
    if mChange.New then
    begin
      mCreation := TJSONObject.Create;
      mCreation.AddPair('kind', 'create');
      mCreation.AddPair('uri', mUri);
      mOptions := TJSONObject.Create;
      mOptions.AddPair('ignoreIfExists', TJSONBool.Create(False));
      mCreation.AddPair('options', mOptions);
      mChanges.AddElement(mCreation);
      mRange := TTextRange.Create(0, 0, 0, 0);
    end
    else
    begin
      mRange := WholeRange(mChange.OldText);
    end;
    mDocument := TJSONObject.Create;
    mDocument.AddPair('uri', mUri);
    mDocument.AddPair('version', TJSONNull.Create);
    mEdit := TJSONObject.Create;
    mEdit.AddPair('range', TLspPositions.RangeToJson(mRange));
    mEdit.AddPair('newText', mChange.NewText);
    mEdits := TJSONArray.Create;
    mEdits.AddElement(mEdit);
    mItem := TJSONObject.Create;
    mItem.AddPair('textDocument', mDocument);
    mItem.AddPair('edits', mEdits);
    mChanges.AddElement(mItem);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('documentChanges', mChanges);
end;

class function TApplyEdit.TextEdits(const AFileName: string; const AEdits: TArray<TTextEdit>): TJSONObject;
var
  mEdits: TJSONArray;
  mEdit: TJSONObject;
  mItem: TTextEdit;
  mChanges: TJSONObject;
begin
  mEdits := TJSONArray.Create;
  for mItem in AEdits do
  begin
    mEdit := TJSONObject.Create;
    mEdit.AddPair('range', TLspPositions.RangeToJson(mItem.Range));
    mEdit.AddPair('newText', mItem.NewText);
    mEdits.AddElement(mEdit);
  end;
  mChanges := TJSONObject.Create;
  mChanges.AddPair(TDocumentUris.FromPath(AFileName), mEdits);
  Result := TJSONObject.Create;
  Result.AddPair('changes', mChanges);
end;

function ChangesOf(AEdit: TJSONObject): TJSONObject;
var
  mValue: TJSONValue;
begin
  mValue := nil;
  if AEdit <> nil then
  begin
    mValue := AEdit.Values['changes'];
  end;
  if not (mValue is TJSONObject) then
  begin
    raise EJSONException.Create(cTexts[TApplyEditText.NoChanges].Text);
  end;
  Result := TJSONObject(mValue);
end;

class procedure TApplyEdit.MergeChanges(ATarget, ASource: TJSONObject);
var
  mTarget: TJSONObject;
  mPair: TJSONPair;
begin
  mTarget := ChangesOf(ATarget);
  for mPair in ChangesOf(ASource) do
  begin
    mTarget.AddPair(mPair.JsonString.Value, mPair.JsonValue.Clone as TJSONValue);
  end;
end;

class function TApplyEdit.Request(const AId, ALabel: string; AEdit: TJSONObject): TJSONObject;
var
  mParams: TJSONObject;
begin
  mParams := TJSONObject.Create;
  if ALabel <> '' then
  begin
    mParams.AddPair('label', ALabel);
  end;
  mParams.AddPair('edit', AEdit);
  Result := TJSONObject.Create;
  Result.AddPair('jsonrpc', '2.0');
  Result.AddPair('id', AId);
  Result.AddPair('method', cMethod);
  Result.AddPair('params', mParams);
end;

class function TApplyEdit.ReadResult(const AResponse: TJSONObject; out AReason: string): Boolean;
var
  mApplied: Boolean;
begin
  AReason := '';
  Result := False;
  if AResponse = nil then
  begin
    AReason := cTexts[TApplyEditText.NoAnswer].Text;
    Exit;
  end;
  if AResponse.GetValue('error') <> nil then
  begin
    if not AResponse.TryGetValue<string>('error.message', AReason) then
    begin
      AReason := cTexts[TApplyEditText.Error].Text;
    end;
    Exit;
  end;
  Result := AResponse.TryGetValue<Boolean>('result.applied', mApplied) and mApplied;
  if not Result and not AResponse.TryGetValue<string>('result.failureReason', AReason) then
  begin
    AReason := cTexts[TApplyEditText.NotApplied].Text;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.JsonRpc.ApplyEdit', cTexts);

end.
