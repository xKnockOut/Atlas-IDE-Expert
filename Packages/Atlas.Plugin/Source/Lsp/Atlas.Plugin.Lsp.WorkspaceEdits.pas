/// <summary>Textänderungen des Servers für mehrere Dateien: WorkspaceEdit lesen und auf Texte anwenden.</summary>
/// <remarks>
/// Textänderungen des Servers für mehrere Dateien (#397): WorkspaceEdit aus
/// Antworten wie textDocument/rename oder Code-Aktionen lesen und auf Texte
/// anwenden. Gelesen werden "changes" (uri → TextEdit[]) und, falls vorhanden,
/// "documentChanges" (TextDocumentEdit, auch mit AnnotatedTextEdit).
/// Dateioperationen in documentChanges (create, rename, delete mit ihren
/// Optionen) liest es in Operations (#721); die IDE-Schicht führt sie aus und
/// protokolliert sie. Unbekannte oder unvollständige Operationen werden nur
/// gezählt (Unsupported), damit die IDE-Schicht darauf hinweisen kann.
/// Trägt ein Edit eine neue Unit selbst in ein Projekt ein (.dproj und .dpr,
/// etwa die Testunit aus #274), nennt ProjectFile dieses Projekt; ist es in
/// der IDE geladen, entfernt WithoutProject diese Änderungen, und die IDE
/// trägt die Unit über ihr Projekt ein.
/// Positionen sind 0-basiert in UTF-16-Einheiten wie im LSP. Mehrere
/// Änderungen gelten alle für den Text vor der ersten; überlappende sind ein
/// Fehler. Gleicher Anfang: in der Reihenfolge der Liste (LSP 3.17).
/// Beim Umbenennen nennt der Atlas-Server erschlossene Stellen, die er nicht
/// ändert, in atlasUnchanged (#1119); sie stehen in Unchanged.
/// </remarks>
unit Atlas.Plugin.Lsp.WorkspaceEdits;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits;

type
  /// <summary>Textänderung des Servers; liegt in Atlas.Plugin.Lsp.Contract.</summary>
  TLspTextEdit = Atlas.Plugin.Lsp.Contract.TLspTextEdit;

  /// <summary>Die Werttypen liegen in Atlas.Plugin.Lsp.Contract.WorkspaceEdits.</summary>
  TLspTextRange = Atlas.Plugin.Lsp.Contract.WorkspaceEdits.TLspTextRange;
  TLspFileEdits = Atlas.Plugin.Lsp.Contract.WorkspaceEdits.TLspFileEdits;
  TLspFileOperationKind = Atlas.Plugin.Lsp.Contract.WorkspaceEdits.TLspFileOperationKind;
  TLspFileOperation = Atlas.Plugin.Lsp.Contract.WorkspaceEdits.TLspFileOperation;
  TLspUnchangedPlace = Atlas.Plugin.Lsp.Contract.WorkspaceEdits.TLspUnchangedPlace;
  TLspWorkspaceEdit = Atlas.Plugin.Lsp.Contract.WorkspaceEdits.TLspWorkspaceEdit;

  TLspWorkspaceEditReader = class
  public
    /// <summary>Aus einem WorkspaceEdit; nil oder null ergibt eine leere Änderung.</summary>
    class function FromJson(const AValue: TJSONValue): TLspWorkspaceEdit; static;
  end;

  ELspEditError = class(Exception);

  TLspEdits = class
  public
    /// <summary>Bereiche zu AEdits in AText, aufsteigend; ELspEditError bei Überlappung oder
    /// einer Position außerhalb des Textes.</summary>
    class function Ordered(const AText: string; const AEdits: TArray<TLspTextEdit>): TArray<TLspTextRange>; static;
    /// <summary>AText mit allen Änderungen.</summary>
    class function Apply(const AText: string; const AEdits: TArray<TLspTextEdit>): string; static;
    /// <summary>Änderungen AEdits an der einen Datei AFileName.</summary>
    class function ForFile(const AFileName: string; const AEdits: TArray<TLspTextEdit>): TLspWorkspaceEdit; static;
    /// <summary>Kleinste Änderung einer Datei, die ihren Text AOld in ANew überführt (ein Bereich); bei gleichen Texten
    /// ein leerer Bereich am Textende.</summary>
    class function Between(const AFileName, AOld, ANew: string): TLspWorkspaceEdit; static;
    /// <summary>AEdit ohne die Änderungen an AProject (.dproj) und seiner Hauptdatei (.dpr, .dpk).</summary>
    class function WithoutProject(const AEdit: TLspWorkspaceEdit; const AProject: string): TLspWorkspaceEdit; static;
    /// <summary>Eintrag von AFileName in den Kodierungen von AEdit; False ohne.</summary>
    class function TryEncodingOf(const AEdit: TLspWorkspaceEdit; const AFileName: string;
      out AEncoding: TAtlasTextFileContent): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Plugin.Lsp.Uris,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TWorkspaceEditsText = (ChangeInLineTheText, ChangeEndsBeforeItsStart, ChangesOverlap);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TWorkspaceEditsText] of TAtlasUiText = (
    (De: 'Änderung in Zeile %d, der Text hat nur %d Zeilen'; En: 'Change in line %d, the text has only %d lines'),
    (De: 'Änderung %d endet vor ihrem Anfang'; En: 'Change %d ends before its start'),
    (De: 'Änderungen überlappen sich'; En: 'Changes overlap'));

{ TLspFileOperation }

/// <summary>Art einer Dateioperation aus kind; False für Unbekanntes.</summary>
function FileOperationKindOf(const AKind: string; out AResult: TLspFileOperationKind): Boolean;
begin
  Result := True;
  AResult := TLspFileOperationKind.Create;
  if AKind = 'rename' then
  begin
    AResult := TLspFileOperationKind.Rename;
  end
  else if AKind = 'delete' then
  begin
    AResult := TLspFileOperationKind.Delete;
  end
  else
  begin
    Result := AKind = 'create';
  end;
end;

/// <summary>Liest die Datei (uri bzw. oldUri) und beim Umbenennen das Ziel (newUri); False, wenn eine fehlt oder
/// kein Pfad ist.</summary>
function ReadFileOperationFiles(const AValue: TJSONObject; var AResult: TLspFileOperation): Boolean;
var
  mUri, mNewUri: string;
begin
  if AResult.Kind = TLspFileOperationKind.Rename then
  begin
    Result := AValue.TryGetValue<string>('oldUri', mUri) and AValue.TryGetValue<string>('newUri', mNewUri);
    if Result then
    begin
      AResult.NewFileName := TLspUris.ToPath(mNewUri);
      Result := AResult.NewFileName <> '';
    end;
  end
  else
  begin
    Result := AValue.TryGetValue<string>('uri', mUri);
  end;
  if Result then
  begin
    AResult.FileName := TLspUris.ToPath(mUri);
    Result := AResult.FileName <> '';
  end;
end;

/// <summary>Liest options; overwrite gewinnt über ignoreIfExists (LSP 3.17).</summary>
procedure ReadFileOperationOptions(const AValue: TJSONObject; var AResult: TLspFileOperation);
var
  mOptions: TJSONObject;
begin
  if AValue.TryGetValue<TJSONObject>('options', mOptions) then
  begin
    mOptions.TryGetValue<Boolean>('overwrite', AResult.Overwrite);
    mOptions.TryGetValue<Boolean>('ignoreIfExists', AResult.IgnoreIfExists);
    mOptions.TryGetValue<Boolean>('ignoreIfNotExists', AResult.IgnoreIfNotExists);
    mOptions.TryGetValue<Boolean>('recursive', AResult.Recursive);
  end;
  if AResult.Overwrite then
  begin
    AResult.IgnoreIfExists := False;
  end;
end;

function ReadFileOperation(const AValue: TJSONObject; out AResult: TLspFileOperation): Boolean;
var
  mKind: string;
begin
  AResult := Default(TLspFileOperation);
  Result := AValue.TryGetValue<string>('kind', mKind) and FileOperationKindOf(mKind, AResult.Kind) and
    ReadFileOperationFiles(AValue, AResult);
  if Result then
  begin
    ReadFileOperationOptions(AValue, AResult);
  end;
end;

function ReadEdits(const AUri: string; const AEdits: TJSONArray; out AFile: TLspFileEdits): Boolean;
var
  mItem: TJSONValue;
  mEdit: TLspTextEdit;
begin
  AFile.FileName := TLspUris.ToPath(AUri);
  AFile.Edits := nil;
  if (AFile.FileName = '') or (AEdits = nil) then
  begin
    Exit(False);
  end;
  for mItem in AEdits do
  begin
    if TLspTextEdit.FromJson(mItem, mEdit) then
    begin
      AFile.Edits := AFile.Edits + [mEdit];
    end;
  end;
  Result := Length(AFile.Edits) > 0;
end;

/// <summary>Stellen aus atlasUnchanged, die die Änderung nicht anpasst (mit Sicherheit).</summary>
function UnchangedPlacesOf(const AEdit: TJSONObject): TArray<TLspUnchangedPlace>;
var
  mUnchanged: TJSONArray;
  mItem: TJSONValue;
  mUri: string;
  mPlace: TLspUnchangedPlace;
begin
  Result := nil;
  if not AEdit.TryGetValue<TJSONArray>('atlasUnchanged', mUnchanged) then
  begin
    Exit;
  end;
  for mItem in mUnchanged do
  begin
    if (mItem is TJSONObject) and TJSONObject(mItem).TryGetValue<string>('uri', mUri) then
    begin
      mPlace.FileName := TLspUris.ToPath(mUri);
      mPlace.Line := TJSONObject(mItem).GetValue<Integer>('range.start.line', 0);
      mPlace.Character := TJSONObject(mItem).GetValue<Integer>('range.start.character', 0);
      mPlace.Confidence := TAtlasConfidence.FromJson(mItem);
      Result := Result + [mPlace];
    end;
  end;
end;

/// <summary>Ein Eintrag aus documentChanges: Dateioperation (mit kind) oder Textänderungen einer Datei.</summary>
procedure ReadDocumentChange(const AItem: TJSONObject; var AResult: TLspWorkspaceEdit);
var
  mDocument: TJSONObject;
  mEdits: TJSONArray;
  mUri: string;
  mFileEdits: TLspFileEdits;
  mOperation: TLspFileOperation;
begin
  if AItem.GetValue('kind') <> nil then
  begin
    if ReadFileOperation(AItem, mOperation) then
    begin
      AResult.Operations := AResult.Operations + [mOperation];
    end
    else
    begin
      Inc(AResult.Unsupported);
    end;
  end
  else if AItem.TryGetValue<TJSONObject>('textDocument', mDocument) and mDocument.TryGetValue<string>('uri', mUri) and
    AItem.TryGetValue<TJSONArray>('edits', mEdits) and ReadEdits(mUri, mEdits, mFileEdits) then
  begin
    AResult.Files := AResult.Files + [mFileEdits];
  end;
end;

/// <summary>Textänderungen aus changes (URI auf Liste von Änderungen).</summary>
procedure ReadChanges(const AChanges: TJSONObject; var AResult: TLspWorkspaceEdit);
var
  mPair: TJSONPair;
  mFileEdits: TLspFileEdits;
begin
  for mPair in AChanges do
  begin
    if (mPair.JsonValue is TJSONArray) and ReadEdits(mPair.JsonString.Value, TJSONArray(mPair.JsonValue),
      mFileEdits) then
    begin
      AResult.Files := AResult.Files + [mFileEdits];
    end;
  end;
end;

{ TLspWorkspaceEditReader }

class function TLspWorkspaceEditReader.FromJson(const AValue: TJSONValue): TLspWorkspaceEdit;
var
  mEdit, mChanges: TJSONObject;
  mDocumentChanges: TJSONArray;
  mItem: TJSONValue;
begin
  Result := Default(TLspWorkspaceEdit);
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mEdit := TJSONObject(AValue);
  Result.Unchanged := UnchangedPlacesOf(mEdit);
  // documentChanges hat Vorrang, wenn der Server beides schickt.
  if mEdit.TryGetValue<TJSONArray>('documentChanges', mDocumentChanges) then
  begin
    for mItem in mDocumentChanges do
    begin
      if mItem is TJSONObject then
      begin
        ReadDocumentChange(TJSONObject(mItem), Result);
      end;
    end;
  end
  else if mEdit.TryGetValue<TJSONObject>('changes', mChanges) then
  begin
    ReadChanges(mChanges, Result);
  end;
end;

{ TLspEdits }

type
  TIndexedRange = record
    Range: TLspTextRange;
    Index: Integer;
  end;

{ TLspEdits }

class function TLspEdits.Ordered(const AText: string; const AEdits: TArray<TLspTextEdit>): TArray<TLspTextRange>;
var
  mItems: TArray<TIndexedRange>;
  mIndex: Integer;
  mLastLine: Integer;
  mLines: TLineTable;
begin
  // Letzte gültige Zeile: Positionen dahinter sind ein Fehler, nicht still das Textende.
  mLines := TLineTable.Build(AText);
  mLastLine := mLines.LineCount - 1;
  SetLength(mItems, Length(AEdits));
  for mIndex := 0 to High(AEdits) do
  begin
    if (AEdits[mIndex].StartPos.Line > mLastLine) or (AEdits[mIndex].EndPos.Line > mLastLine) then
    begin
      raise ELspEditError.CreateFmt(cTexts[TWorkspaceEditsText.ChangeInLineTheText].Text,
        [AEdits[mIndex].EndPos.Line + 1, mLastLine + 1]);
    end;
    mItems[mIndex].Range.StartOffset := TLspTextChanges.OffsetOf(mLines, AEdits[mIndex].StartPos);
    mItems[mIndex].Range.EndOffset := TLspTextChanges.OffsetOf(mLines, AEdits[mIndex].EndPos);
    mItems[mIndex].Range.NewText := AEdits[mIndex].NewText;
    mItems[mIndex].Index := mIndex;
    if mItems[mIndex].Range.EndOffset < mItems[mIndex].Range.StartOffset then
    begin
      raise ELspEditError.CreateFmt(cTexts[TWorkspaceEditsText.ChangeEndsBeforeItsStart].Text, [mIndex + 1]);
    end;
  end;
  TArray.Sort<TIndexedRange>(mItems, TComparer<TIndexedRange>.Construct(
    function(const A, B: TIndexedRange): Integer
    begin
      Result := A.Range.StartOffset - B.Range.StartOffset;
      if Result = 0 then
      begin
        Result := A.Index - B.Index;
      end;
    end));
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    if (mIndex > 0) and (mItems[mIndex].Range.StartOffset < mItems[mIndex - 1].Range.EndOffset) then
    begin
      raise ELspEditError.Create(cTexts[TWorkspaceEditsText.ChangesOverlap].Text);
    end;
    Result[mIndex] := mItems[mIndex].Range;
  end;
end;

class function TLspEdits.Apply(const AText: string; const AEdits: TArray<TLspTextEdit>): string;
var
  mRanges: TArray<TLspTextRange>;
  mRange: TLspTextRange;
  mBuilder: TStringBuilder;
  mPosition: Integer;
begin
  mRanges := Ordered(AText, AEdits);
  mBuilder := TStringBuilder.Create(Length(AText));
  try
    mPosition := 0;
    for mRange in mRanges do
    begin
      mBuilder.Append(AText, mPosition, mRange.StartOffset - mPosition);
      mBuilder.Append(mRange.NewText);
      mPosition := mRange.EndOffset;
    end;
    mBuilder.Append(AText, mPosition, Length(AText) - mPosition);
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TLspEdits.ForFile(const AFileName: string; const AEdits: TArray<TLspTextEdit>): TLspWorkspaceEdit;
begin
  Result := Default(TLspWorkspaceEdit);
  Result.Files := [Default(TLspFileEdits)];
  Result.Files[0].FileName := AFileName;
  Result.Files[0].Edits := AEdits;
end;

class function TLspEdits.Between(const AFileName, AOld, ANew: string): TLspWorkspaceEdit;
var
  mChange: TLspTextChange;
  mTextEdit: TLspTextEdit;
begin
  mChange := TLspTextChanges.Between(AOld, ANew);
  mTextEdit.StartPos := mChange.StartPos;
  mTextEdit.EndPos := mChange.EndPos;
  mTextEdit.NewText := mChange.Text;
  Result := ForFile(AFileName, TArray<TLspTextEdit>.Create(mTextEdit));
end;

class function TLspEdits.WithoutProject(const AEdit: TLspWorkspaceEdit; const AProject: string): TLspWorkspaceEdit;
var
  mFileEdits: TLspFileEdits;
begin
  Result := AEdit;
  Result.Files := nil;
  for mFileEdits in AEdit.Files do
  begin
    if not TPathKeys.Same(mFileEdits.FileName, AProject) and
      not TPathKeys.Same(mFileEdits.FileName, ChangeFileExt(AProject, '.dpr')) and
      not TPathKeys.Same(mFileEdits.FileName, ChangeFileExt(AProject, '.dpk')) then
    begin
      Result.Files := Result.Files + [mFileEdits];
    end;
  end;
end;

class function TLspEdits.TryEncodingOf(const AEdit: TLspWorkspaceEdit; const AFileName: string;
  out AEncoding: TAtlasTextFileContent): Boolean;
var
  mEncoding: TLspFileEncoding;
begin
  AEncoding := Default(TAtlasTextFileContent);
  Result := False;
  for mEncoding in AEdit.Encodings do
  begin
    if TPathKeys.Same(mEncoding.FileName, AFileName) then
    begin
      AEncoding := mEncoding.Encoding;
      Result := True;
    end;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Lsp.WorkspaceEdits', cTexts);

end.
