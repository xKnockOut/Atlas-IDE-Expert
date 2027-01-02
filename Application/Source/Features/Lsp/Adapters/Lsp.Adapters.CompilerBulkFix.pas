/// <summary>Sichere Korrekturen für Compilermeldungen über alle Dateien (atlas.server.fixCompilerMessages, #2631) für
/// das IDE-Plugin.</summary>
/// <remarks>
/// Sichere Korrekturen für Compilermeldungen über alle Dateien (#2631) für das IDE-Plugin: der Befehl
/// atlas.server.fixCompilerMessages über workspace/executeCommand.
///   Argumente [{"messages": [{"code", "message", "file", "line", "column"}, …], "scan": true | false,
///   "language": "de" | "en" (optional)}]: die Meldungen des letzten Builds (Datei als Pfad, Zeile und Spalte ab 1).
///   Antwort im Format von atlas.server.fixFindings, damit die Vorschau der Sammelkorrektur sie zeigt: {"summary":
///   Text, "files": [{"file": Pfad, "fixes": n, "moved": n, "rules": [{"rule": Meldungsnummer, "count"}],
///   "rejected": false, "diff": vereinigter Diff, "edit": WorkspaceEdit}] nur mit Dateien, die sich ändern oder
///   verworfen wurden, "safe": [{"file", "line", "column", "code"}] alle Meldungen mit sicherer Korrektur (für die
///   Glühbirne), "skipped": [{"file", "line", "code", "reason": "noFix" | "choice" | "overlap" | "unreadable"}]}. Mit
///   "scan" fehlen files und der Diff: nur die Liste der Meldungen mit sicherer Korrektur.
///   „Sicher“ heißt genau eine Korrektur ohne Wahl (Lsp.Internals.CompilerBulkFix); der Server schreibt nichts, das
///   Plugin zeigt die Vorschau und wendet die gewählten Dateien an, ein Rückgängig-Schritt je Datei.
/// Dieselbe Erklär-Funktion (TCompilerExplainer) liefert die Korrekturen wie bei „Erklären“; Quelltext und
/// Korrekturen bringt der Host als Methodenreferenzen mit (TLspCompilerExplainServices); Tests ohne Platte und Server.
/// </remarks>
unit Lsp.Adapters.CompilerBulkFix;

interface

uses
  System.JSON,
  Lsp.Internals.CompilerMessages,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TLspCompilerBulkFix = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.fixCompilerMessages';
  private
    FServices: TLspCompilerExplainServices;
  public
    /// <summary>Meldet den Befehl an; er läuft in der Reihenfolge der Nachrichten.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Befehl über die Dienste AServices (Dateien lesen, Korrekturen); der Record wird kopiert.</summary>
    constructor Create(const AServices: TLspCompilerExplainServices);
    /// <summary>Befehl atlas.server.fixCompilerMessages; der Aufrufer übernimmt das Ergebnis. EJsonRpcError
    /// (InvalidParams) ohne Meldung.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.ApplyEdit,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Localization.Texts,
  Atlas.Text.PathKeys,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.ExplainJson,
  Lsp.Internals.CompilerBulkFix;

type
{$SCOPEDENUMS ON}
  TCompilerBulkFixText = (NoMessage, Summary);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCompilerBulkFixText] of TAtlasText = (
    (De: 'Argumente: [{"messages": [{"code": "H2443", "file": "...", "line": 12}], "scan": false}]';
     En: 'Arguments: [{"messages": [{"code": "H2443", "file": "...", "line": 12}], "scan": false}]'),
    (De: '%d Korrekturen in %d Dateien, %d Meldungen ohne sichere Korrektur (Auswahl nötig, keine Korrektur oder ' +
      'überlappende Änderung)';
     En: '%d fixes in %d files, %d messages without a safe fix (a choice is needed, no fix, or an overlapping change)'));
  cReasons: array[TCompilerBulkSkip] of string = ('noFix', 'choice', 'overlap', 'unreadable');

function PlaceJson(const AMessage: TCompilerExplainMessage): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', AMessage.FileName);
  Result.AddPair('line', TJSONNumber.Create(AMessage.Line));
  Result.AddPair('column', TJSONNumber.Create(AMessage.Column));
  Result.AddPair('code', AMessage.Code);
end;

function FileJson(const AFile: TCompilerBulkFile): TJSONObject;
var
  mCount: TCompilerBulkCount;
  mRule: TJSONObject;
  mRules: TJSONArray;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', AFile.FileName);
  Result.AddPair('fixes', TJSONNumber.Create(AFile.Fixes));
  Result.AddPair('moved', TJSONNumber.Create(AFile.Moved));
  Result.AddPair('rejected', TJSONBool.Create(AFile.Rejected));
  mRules := TJSONArray.Create;
  Result.AddPair('rules', mRules);
  for mCount in AFile.Counts do
  begin
    mRule := TJSONObject.Create;
    mRule.AddPair('rule', mCount.Code);
    mRule.AddPair('count', TJSONNumber.Create(mCount.Count));
    mRules.AddElement(mRule);
  end;
  if AFile.Changed then
  begin
    Result.AddPair('diff', AFile.Diff);
    Result.AddPair('edit', TApplyEdit.TextEdits(AFile.FileName, TTextChanges.Diff(AFile.OldText, AFile.NewText)));
  end;
end;

procedure AddFiles(AAnswer: TJSONObject; const AResult: TCompilerBulkResult);
var
  mFile: TCompilerBulkFile;
  mItems: TJSONArray;
begin
  mItems := TJSONArray.Create;
  AAnswer.AddPair('files', mItems);
  for mFile in AResult.Files do
  begin
    if mFile.Changed or mFile.Rejected then
    begin
      mItems.AddElement(FileJson(mFile));
    end;
  end;
end;

procedure AddLists(AAnswer: TJSONObject; const AResult: TCompilerBulkResult);
var
  mMessage: TCompilerExplainMessage;
  mSkipped: TCompilerBulkSkipped;
  mSafe, mItems: TJSONArray;
  mItem: TJSONObject;
begin
  mSafe := TJSONArray.Create;
  AAnswer.AddPair('safe', mSafe);
  for mMessage in AResult.Safe do
  begin
    mSafe.AddElement(PlaceJson(mMessage));
  end;
  mItems := TJSONArray.Create;
  AAnswer.AddPair('skipped', mItems);
  for mSkipped in AResult.Skipped do
  begin
    mItem := PlaceJson(mSkipped.Message);
    mItem.AddPair('reason', cReasons[mSkipped.Reason]);
    mItems.AddElement(mItem);
  end;
end;

/// <summary>Zahl der verschiedenen Dateien, in denen die Meldungen AMessages stehen.</summary>
function FileCount(const AMessages: TArray<TCompilerExplainMessage>): Integer;
var
  mFiles: TDictionary<string, Boolean>;
  mMessage: TCompilerExplainMessage;
begin
  mFiles := TDictionary<string, Boolean>.Create;
  try
    for mMessage in AMessages do
    begin
      mFiles.AddOrSetValue(TPathKeys.KeyOf(mMessage.FileName), True);
    end;
    Result := mFiles.Count;
  finally
    mFiles.Free;
  end;
end;

function AnswerJson(const AResult: TCompilerBulkResult; AScanOnly: Boolean; ALanguage: TTextLanguage): TJSONObject;
var
  mFile: TCompilerBulkFile;
  mFixes, mFiles: Integer;
begin
  mFixes := 0;
  mFiles := 0;
  for mFile in AResult.Files do
  begin
    if mFile.Changed then
    begin
      Inc(mFiles);
      Inc(mFixes, mFile.Fixes);
    end;
  end;
  Result := TJSONObject.Create;
  try
    if AScanOnly then
    begin
      mFixes := Length(AResult.Safe);
      mFiles := FileCount(AResult.Safe);
    end;
    Result.AddPair('summary', Format(cTexts[TCompilerBulkFixText.Summary].TextIn(ALanguage), [mFixes, mFiles,
      Length(AResult.Skipped)]));
    if not AScanOnly then
    begin
      AddFiles(Result, AResult);
    end;
    AddLists(Result, AResult);
  except
    Result.Free;
    raise;
  end;
end;

{ TLspCompilerBulkFix }

procedure TLspCompilerBulkFix.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.Register(cCommand, Execute);
end;

constructor TLspCompilerBulkFix.Create(const AServices: TLspCompilerExplainServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TLspCompilerBulkFix.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mArguments: TJSONObject;
  mMessages: TArray<TCompilerExplainMessage>;
  mRequest: TCompilerExplainRequest;
  mScan: Boolean;
begin
  if (AArguments = nil) or (AArguments.Count = 0) or not (AArguments.Items[0] is TJSONObject) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TCompilerBulkFixText.NoMessage].Text);
  end;
  mArguments := TJSONObject(AArguments.Items[0]);
  mMessages := TCompilerExplainJson.MessagesOf(mArguments);
  if mMessages = nil then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TCompilerBulkFixText.NoMessage].Text);
  end;
  mRequest := TCompilerExplainRequest.Create(mMessages, TCompilerMessageLanguage.LanguageOf(mArguments));
  mRequest.ReadText := FServices.ReadText;
  mRequest.Fixes := FServices.Fixes;
  mScan := mArguments.GetValue<Boolean>('scan', False);
  Result := AnswerJson(TCompilerBulkFix.Run(mRequest, mScan), mScan, mRequest.Language);
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.CompilerBulkFix', cTexts);

end.
