/// <summary>Befehl atlas.server.methodOrder: Methodenrümpfe im implementation-Teil ordnen.</summary>
/// <remarks>
/// Befehl atlas.server.methodOrder (#660): Methodenrümpfe im
/// implementation-Teil in Deklarationsreihenfolge.
/// Argumente: [uri, {mode: "grouped"|"declaration"|"alphabetical"|"off",
///                   scope: "all"|"new", before: "…"}]
///   - scope "all" ordnet alle Rümpfe der Unit (Befehl im Plugin),
///   - scope "new" setzt nur die gegenüber "before" neuen Rümpfe an ihre
///     Stelle (nach der Klassenvervollständigung der IDE oder einer
///     Atlas-Aktion).
/// Antwort (Zeilen und Zeichen ab 0 wie im Protokoll):
///   {"edits": [{"range": …, "newText": "…"}],
///    "moves": [{"type": "TKunde", "name": "Speichern", "line": 40,
///               "newLine": 22, "size": 4, "delta": -3, "fixed": false,
///               "reason": ""}, …]}
/// "line"/"newLine" ist die Kopfzeile vorher/nachher (-1 bei stehen
/// bleibenden), "size" die Zahl der Zeilen bis zum end; "delta" zählt Rümpfe
/// (negativ = nach oben); "fixed" mit "reason" region, ifdef oder line
/// markiert Rümpfe, die stehen bleiben.
/// Lebenszyklus zuerst und Form des Typkommentars (classCompletion.*, #1834)
/// liefert die Komposition je Datei.</remarks>
unit Editing.Internals.MethodOrder.Protocol;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Editing.Internals.MethodOrder;

type
  /// <summary>Einstellungen zum Ordnen je Datei (#1834); die Ordnung selbst kommt aus "mode".</summary>
  TMethodOrderOptionsFunc = reference to function(const AUri: string): TMethodOrderOptions;

  TMethodOrderProtocol = class
  public const
    cCommand = 'atlas.server.methodOrder';
  public
    /// <summary>Antwort für AResult (siehe Kopf der Unit); der Aufrufer übernimmt das Objekt.</summary>
    class function Json(const AResult: TMethodOrderResult): TJSONObject; static;
    /// <summary>Führt den Befehl aus; EJsonRpcError, wenn das Dokument Merge-Konflikte enthält. Der Aufrufer
    /// übernimmt das Ergebnis.</summary>
    class function Execute(const AStore: IDocumentStore; const AArguments: TJSONArray): TJSONValue; overload;
      static;
    /// <summary>Wie oben mit den Einstellungen AOptionsFor der Datei; nil = ohne Vorziehen und neuen Kommentar.
    /// </summary>
    class function Execute(const AStore: IDocumentStore; const AOptionsFor: TMethodOrderOptionsFunc;
      const AArguments: TJSONArray): TJSONValue; overload; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.ConflictGuard,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TMethodOrderText = (TheURIIsExpected, DocumentIsNotOpen);

const
  cTexts: array[TMethodOrderText] of TAtlasText = (
    (De: 'Erwartet wird die URI'; En: 'The URI is expected'),
    (De: 'Dokument ist nicht geöffnet: '; En: 'Document is not open: '));

{$SCOPEDENUMS OFF}

{ TMethodOrderProtocol }

class function TMethodOrderProtocol.Json(const AResult: TMethodOrderResult): TJSONObject;
var
  mEdits, mMoves: TJSONArray;
  mEdit: TTextEdit;
  mMove: TMethodMove;
  mItem: TJSONObject;
begin
  Result := TJSONObject.Create;
  mEdits := TJSONArray.Create;
  Result.AddPair('edits', mEdits);
  for mEdit in AResult.Edits do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('range', TLspPositions.RangeToJson(mEdit.Range));
    mItem.AddPair('newText', mEdit.NewText);
    mEdits.AddElement(mItem);
  end;
  mMoves := TJSONArray.Create;
  Result.AddPair('moves', mMoves);
  for mMove in AResult.Moves do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('type', mMove.TypeName);
    mItem.AddPair('name', mMove.Name);
    mItem.AddPair('line', TJSONNumber.Create(mMove.Line));
    mItem.AddPair('newLine', TJSONNumber.Create(mMove.NewLine));
    mItem.AddPair('size', TJSONNumber.Create(mMove.Size));
    mItem.AddPair('delta', TJSONNumber.Create(mMove.Delta));
    mItem.AddPair('fixed', TJSONBool.Create(mMove.Fixed));
    mItem.AddPair('reason', TMethodOrder.ReasonName(mMove.Reason));
    mMoves.AddElement(mItem);
  end;
end;

const
  /// <summary>scope: nur neue Methoden einordnen.</summary>
  cScopeNew = 'new';

type
  /// <summary>Argumente hinter der URI.</summary>
  TMethodOrderArguments = record
    Mode, Scope, Before: string;
    class function Read(const AArguments: TJSONArray): TMethodOrderArguments; static;
  end;

{ TMethodOrderArguments }

class function TMethodOrderArguments.Read(const AArguments: TJSONArray): TMethodOrderArguments;
var
  mOptions: TJSONObject;
begin
  Result.Mode := '';
  Result.Scope := 'all';
  Result.Before := '';
  if (AArguments.Count > 1) and (AArguments.Items[1] is TJSONObject) then
  begin
    mOptions := TJSONObject(AArguments.Items[1]);
    if not mOptions.TryGetValue<string>('mode', Result.Mode) then
    begin
      Result.Mode := '';
    end;
    if not mOptions.TryGetValue<string>('scope', Result.Scope) then
    begin
      Result.Scope := 'all';
    end;
    if not mOptions.TryGetValue<string>('before', Result.Before) then
    begin
      Result.Before := '';
    end;
  end;
end;

/// <summary>Enthält AText Merge-Konflikte? Der Befehl „Methoden ordnen“ lehnt dann mit Meldung ab; das Einordnen neuer
/// Methoden beim Vervollständigen (scope new) entfällt nur.</summary>
function InConflict(const AText: string; const AArguments: TMethodOrderArguments): Boolean;
var
  mReason: string;
begin
  Result := TConflictGuard.Blocks(AText, mReason);
  if Result and not SameText(AArguments.Scope, cScopeNew) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, mReason);
  end;
end;

class function TMethodOrderProtocol.Execute(const AStore: IDocumentStore; const AArguments: TJSONArray): TJSONValue;
begin
  Result := Execute(AStore, nil, AArguments);
end;

class function TMethodOrderProtocol.Execute(const AStore: IDocumentStore; const AOptionsFor: TMethodOrderOptionsFunc;
  const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mArguments: TMethodOrderArguments;
  mOptions: TMethodOrderOptions;
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mAnswer: TMethodOrderResult;
begin
  if (AArguments = nil) or (AArguments.Count < 1) or not (AArguments.Items[0] is TJSONString) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TMethodOrderText.TheURIIsExpected].Text);
  end;
  mUri := AArguments.Items[0].Value;
  if not AStore.TryGet(mUri, mDocument) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TMethodOrderText.DocumentIsNotOpen].Text + mUri);
  end;
  mArguments := TMethodOrderArguments.Read(AArguments);
  mOptions := TMethodOrderOptions.Create(TMethodOrder.PlacementOf(mArguments.Mode));
  if Assigned(AOptionsFor) then
  begin
    mOptions := AOptionsFor(mUri);
    mOptions.Placement := TMethodOrder.PlacementOf(mArguments.Mode);
  end;
  mAnswer := Default(TMethodOrderResult);
  if (mOptions.Placement <> TMethodPlacement.Off) and not InConflict(mDocument.Text, mArguments) then
  begin
    mShared := TSyntaxTreeCache.Get(mDocument);
    if SameText(mArguments.Scope, cScopeNew) then
    begin
      mAnswer := TMethodOrder.PlaceNew(mShared.Tree, mDocument.Text, mArguments.Before, mOptions);
    end
    else
    begin
      mAnswer := TMethodOrder.Arrange(mShared.Tree, mDocument.Text, mOptions);
    end;
  end;
  Result := Json(mAnswer);
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.MethodOrder.Protocol', cTexts);

end.
