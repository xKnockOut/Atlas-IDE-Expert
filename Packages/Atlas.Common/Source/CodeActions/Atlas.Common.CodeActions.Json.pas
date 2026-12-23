/// <summary>Schreibt Code-Aktionen als LSP-CodeAction und Änderungen als WorkspaceEdit (JSON), ohne den Sprachserver
/// einzubinden.</summary>
/// <remarks>
/// Code-Aktionen als LSP-CodeAction und Änderungen als WorkspaceEdit (JSON). Sprachserver, Refactorings und
/// MCP schreiben Aktionen über diese Unit, ohne den Sprachserver einzubinden.
/// Abwählbare Teile einer Aktion (#2054) stehen in data.choices ([{title, range}]) und data.editChoices (je Edit
/// des Dokuments die Indizes der Teile, die alle gewählt sein müssen; [] gilt immer).</remarks>
unit Atlas.Common.CodeActions.Json;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.CodeActions.Contract;

type
  TCodeActionsJson = class
  public const
    /// <summary>Quelle der Diagnosen von Atlas (Feld "source").</summary>
    cDiagnosticSource = 'Atlas';
  public
    /// <summary>Eine Aktion als LSP-CodeAction. Der Aufrufer übernimmt das Objekt.</summary>
    class function ActionToJson(const AUri: string; const AAction: TCodeAction): TJSONObject; static;
    /// <summary>WorkspaceEdit {"changes": {AUri: [...]}} für Befehle, die Änderungen liefern (#668). Der Aufrufer
    /// übernimmt das Objekt.</summary>
    class function WorkspaceEditJson(const AUri: string; const AEdits: TArray<TTextEdit>): TJSONObject; static;
    /// <summary>Bestehende Dateien, die das WorkspaceEdit AEdit ändert, umbenennt oder löscht (changes und
    /// documentChanges), je Eintrag mit seinen Änderungen; neu angelegte nennt nur ihr eigener Eintrag mit dem Inhalt.
    /// nil ohne AEdit oder ohne Änderungen.</summary>
    class function FileEdits(AEdit: TJSONObject): TArray<TFileTextEdits>; static;
    /// <summary>Namen der Dateien aus FileEdits.</summary>
    class function FileNames(AEdit: TJSONObject): TArray<string>; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions;

function CommandJson(const AAction: TCodeAction): TJSONObject;
var
  mArguments: TJSONArray;
  mArgument: string;
begin
  Result := TJSONObject.Create;
  Result.AddPair('title', AAction.Title);
  Result.AddPair('command', AAction.Command);
  mArguments := TJSONArray.Create;
  for mArgument in AAction.CommandArguments do
  begin
    mArguments.Add(mArgument);
  end;
  Result.AddPair('arguments', mArguments);
end;

/// <summary>Abwählbare Teile (#2054): {"title", "range"} je Teil.</summary>
function ChoicesJson(const AAction: TCodeAction): TJSONArray;
var
  mChoice: TCodeActionChoice;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mChoice in AAction.Choices do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('title', mChoice.Title);
    mItem.AddPair('range', TLspPositions.RangeToJson(mChoice.Range));
    Result.AddElement(mItem);
  end;
end;

/// <summary>Je Edit des Dokuments die Teile, die alle gewählt sein müssen (#2054); [] gilt immer.</summary>
function EditChoicesJson(const AAction: TCodeAction): TJSONArray;
var
  mIndex, mChoice: Integer;
  mItem: TJSONArray;
begin
  Result := TJSONArray.Create;
  for mIndex := 0 to High(AAction.Edits) do
  begin
    mItem := TJSONArray.Create;
    if mIndex <= High(AAction.EditChoices) then
    begin
      for mChoice in AAction.EditChoices[mIndex] do
      begin
        mItem.Add(mChoice);
      end;
    end;
    Result.AddElement(mItem);
  end;
end;

/// <summary>Kennung für Clients, die eine bestimmte Aktion suchen (#621), Vorschau vor dem Übernehmen (#663),
/// abwählbare Teile (#2054).</summary>
function DataJson(const AAction: TCodeAction): TJSONObject;
begin
  Result := TJSONObject.Create;
  if AAction.Choices <> nil then
  begin
    Result.AddPair('choices', ChoicesJson(AAction));
    Result.AddPair('editChoices', EditChoicesJson(AAction));
  end;
  if AAction.Tag <> '' then
  begin
    Result.AddPair('tag', AAction.Tag);
  end;
  if AAction.Preview <> '' then
  begin
    Result.AddPair('preview', AAction.Preview);
  end;
end;

function DiagnosticsJson(const AAction: TCodeAction): TJSONArray;
var
  mDiagnostic: TJSONObject;
begin
  mDiagnostic := TJSONObject.Create;
  mDiagnostic.AddPair('range', TLspPositions.RangeToJson(AAction.DiagnosticRange));
  mDiagnostic.AddPair('code', AAction.RuleId);
  mDiagnostic.AddPair('source', TCodeActionsJson.cDiagnosticSource);
  mDiagnostic.AddPair('message', '');
  Result := TJSONArray.Create;
  Result.AddElement(mDiagnostic);
end;

function ChangesJson(const AUri: string; const AAction: TCodeAction): TJSONObject;
var
  mFileEdits: TFileTextEdits;
begin
  Result := TJSONObject.Create;
  // Nur Edits in anderen Dateien (Formulardatei, #309): das Dokument bleibt unverändert.
  if (AAction.Edits <> nil) or (AAction.FileEdits = nil) then
  begin
    Result.AddPair(AUri, TLspPositions.EditsToJson(AAction.Edits));
  end;
  for mFileEdits in AAction.FileEdits do
  begin
    Result.AddPair(TDocumentUris.FromPath(mFileEdits.FileName), TLspPositions.EditsToJson(mFileEdits.Edits));
  end;
end;

class function TCodeActionsJson.ActionToJson(const AUri: string; const AAction: TCodeAction): TJSONObject;
var
  mWorkspaceEdit: TJSONObject;
begin
  mWorkspaceEdit := TJSONObject.Create;
  mWorkspaceEdit.AddPair('changes', ChangesJson(AUri, AAction));
  Result := TJSONObject.Create;
  Result.AddPair('title', AAction.Title);
  Result.AddPair('kind', AAction.Kind);
  if AAction.Command <> '' then
  begin
    Result.AddPair('command', CommandJson(AAction));
  end;
  if AAction.IsPreferred then
  begin
    Result.AddPair('isPreferred', TJSONBool.Create(True));
  end;
  if (AAction.Tag <> '') or (AAction.Preview <> '') or (AAction.Choices <> nil) then
  begin
    Result.AddPair('data', DataJson(AAction));
  end;
  // Hinweis statt Aktion (LSP 3.16 disabled).
  if AAction.Disabled <> '' then
  begin
    Result.AddPair('disabled', TJSONObject.Create(TJSONPair.Create('reason', AAction.Disabled)));
  end;
  if AAction.RuleId <> '' then
  begin
    Result.AddPair('diagnostics', DiagnosticsJson(AAction));
  end;
  Result.AddPair('edit', mWorkspaceEdit);
end;

class function TCodeActionsJson.WorkspaceEditJson(const AUri: string; const AEdits: TArray<TTextEdit>): TJSONObject;
var
  mChanges: TJSONObject;
begin
  mChanges := TJSONObject.Create;
  mChanges.AddPair(AUri, TLspPositions.EditsToJson(AEdits));
  Result := TJSONObject.Create;
  Result.AddPair('changes', mChanges);
end;

/// <summary>Datei AUri mit den Änderungen AEdits; ohne Array ohne Änderungen.</summary>
function FileEdit(const AUri: string; AEdits: TJSONValue): TFileTextEdits;
var
  mItem: TJSONValue;
begin
  Result.FileName := TDocumentUris.ToPath(AUri);
  Result.Edits := nil;
  if AEdits is TJSONArray then
  begin
    for mItem in TJSONArray(AEdits) do
    begin
      Result.Edits := Result.Edits + [TTextEdit.Create(TLspPositions.ReadRange(mItem.GetValue<TJSONValue>('range')),
        mItem.GetValue<string>('newText', ''))];
    end;
  end;
end;

/// <summary>Datei des Eintrags AChange aus documentChanges: geändert, gelöscht (uri) oder umbenannt (oldUri); False
/// bei neuen Dateien.</summary>
function DocumentChange(AChange: TJSONValue; out AFile: TFileTextEdits): Boolean;
var
  mUri: string;
begin
  AFile := Default(TFileTextEdits);
  if AChange.GetValue<string>('kind', '') = 'create' then
  begin
    Exit(False);
  end;
  Result := AChange.TryGetValue<string>('textDocument.uri', mUri) or AChange.TryGetValue<string>('oldUri', mUri) or
    AChange.TryGetValue<string>('uri', mUri);
  if Result then
  begin
    AFile := FileEdit(mUri, TJSONObject(AChange).GetValue('edits'));
  end;
end;

class function TCodeActionsJson.FileEdits(AEdit: TJSONObject): TArray<TFileTextEdits>;
var
  mPair: TJSONPair;
  mItem: TJSONValue;
  mFile: TFileTextEdits;
begin
  Result := nil;
  if AEdit = nil then
  begin
    Exit;
  end;
  if AEdit.Values['changes'] is TJSONObject then
  begin
    for mPair in TJSONObject(AEdit.Values['changes']) do
    begin
      Result := Result + [FileEdit(mPair.JsonString.Value, mPair.JsonValue)];
    end;
  end;
  if AEdit.Values['documentChanges'] is TJSONArray then
  begin
    for mItem in TJSONArray(AEdit.Values['documentChanges']) do
    begin
      if (mItem is TJSONObject) and DocumentChange(mItem, mFile) then
      begin
        Result := Result + [mFile];
      end;
    end;
  end;
end;

class function TCodeActionsJson.FileNames(AEdit: TJSONObject): TArray<string>;
var
  mFile: TFileTextEdits;
begin
  Result := nil;
  for mFile in FileEdits(AEdit) do
  begin
    Result := Result + [mFile.FileName];
  end;
end;

end.
