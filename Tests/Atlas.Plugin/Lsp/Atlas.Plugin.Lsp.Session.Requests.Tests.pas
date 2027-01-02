unit Atlas.Plugin.Lsp.Session.Requests.Tests;

// Vorfahren der LSP-Sitzung allein (Aufteilung von Atlas.Plugin.Lsp.Session in Json, Base, Requests): Abgleich in
// TLspSessionBase und eine Anfrage in TLspSessionRequests mit einem Client, der feste Antworten gibt.

interface

uses
  System.Classes,
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspSessionPartsTests = class
  public
    /// <summary>TLspSessionBase: didOpen, didChange nur bei geändertem Text, didClose.</summary>
    [Test]
    procedure BaseClassSyncsDocuments;
    /// <summary>TLspSessionRequests: Referenzen mit Ort; Einträge ohne Datei fallen weg.</summary>
    [Test]
    procedure RequestsClassReadsReferences;
  end;

  /// <summary>Jede Anfrage von TLspSessionRequests: Methode und Parameter an den Server, gelesene Antwort.</summary>
  [TestFixture]
  TLspSessionRequestsTests = class
  private
    FSeen: TStrings;
    FClient: TObject;
    FSession: TObject;
    procedure Answer(const AResult: string);
    function LastSent: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>didSave nur für abgeglichene Dateien: Nur dort prüft der Server mit dcc.</summary>
    [Test]
    procedure SavedOnlyForSyncedFiles;
    /// <summary>Geänderte abgeglichene Dateien entfallen (es gilt der Editortext), neue und gelöschte nicht; ohne
    /// verbliebene Änderung keine Nachricht.</summary>
    [Test]
    procedure FilesChangedLeavesSyncedEditsToEditor;
    /// <summary>Hover gleicht den Text zuerst ab und liest contents.value.</summary>
    [Test]
    procedure HoverSyncsFirstAndReadsContents;
    /// <summary>Benachrichtigung ohne Antwort mit den Parametern des Aufrufers.</summary>
    [Test]
    procedure NotifyPassesParams;
    /// <summary>Symbole ohne Name oder Ort fallen weg; keine Liste ergibt keine Symbole.</summary>
    [Test]
    procedure WorkspaceSymbolsNeedNameAndLocation;
    /// <summary>Gliederung der Datei über textDocument/documentSymbol.</summary>
    [Test]
    procedure DocumentSymbolsOfFile;
    /// <summary>Automatisch (Glühbirne) triggerKind 2, ausdrücklich 1; Bereich geht mit; Einträge ohne Titel
    /// fallen weg.</summary>
    [Test]
    procedure CodeActionsTellHowTheyWereAsked;
    /// <summary>Argumente eines Befehls immer als Array; kein Array wird zu [].</summary>
    [Test]
    procedure CommandArgumentsAreArray;
    /// <summary>Parameter einer freien Anfrage immer als Objekt; kein Objekt wird zu {}.</summary>
    [Test]
    procedure RunRequestParamsAreObject;
    /// <summary>Formatieren (ganz, Bereich, beim Tippen) mit Optionen; nur vollständige TextEdits zählen.</summary>
    [Test]
    procedure FormattingReadsCompleteEdits;
    /// <summary>Auswahlbereiche von innen nach außen über parent; leere Antwort ohne Bereiche.</summary>
    [Test]
    procedure SelectionRangesFollowParents;
    /// <summary>Definition aus Location[], LocationLink oder nichts; ohne Datei kein Ziel.</summary>
    [Test]
    procedure DefinitionReadsLocationOrLink;
    /// <summary>Implementierung, Typ, Definitionen und Deklaration fragen je ihre Methode.</summary>
    [Test]
    procedure LocationRequestsUseTheirMethod;
    /// <summary>Mit Triggerzeichen geht ein CompletionContext mit, sonst nicht.</summary>
    [Test]
    procedure CompletionSendsTriggerContext;
    /// <summary>Parameterhilfe, Auflösen, Umbenennen und verknüpfte lokale Variablen.</summary>
    [Test]
    procedure EditorRequestsSendTheirParams;
    /// <summary>prepareRename: Platzhalter des Servers, sonst Text des Bereichs; null heißt „hier nicht“.</summary>
    [Test]
    procedure PrepareRenameTakesPlaceholderOrRange;
    /// <summary>Fundorte tragen die Art des Zugriffs (atlasAccess) (#4592).</summary>
    [Test]
    procedure ReferencesCarryTheirAccess;
    /// <summary>Auch eine Fehlerantwort mit leerer Meldung ist ein Fehler (#4633).</summary>
    [Test]
    procedure ErrorWithoutMessageRaises;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Files.WatchedChanges,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.Plugin.Lsp.Session.Base,
  Atlas.Plugin.Lsp.Session.Requests,
  Atlas.Plugin.Lsp.Internals.Framing,
  Atlas.Tests.LspSessionFake;

/// <summary>Methode und Parameter der gerahmten Nachricht ABytes.</summary>
function MessageOf(const ABytes: TBytes; out AId: Integer; out AParams: string): string;
var
  mText: string;
  mMessage: TJSONValue;
begin
  mText := TEncoding.UTF8.GetString(ABytes);
  mMessage := TJSONObject.ParseJSONValue(mText.Substring(mText.IndexOf(#13#10#13#10) + 4));
  try
    Result := mMessage.GetValue<string>('method', '');
    AId := mMessage.GetValue<Integer>('id', 0);
    AParams := '';
    if mMessage.FindValue('params') <> nil then
    begin
      AParams := mMessage.FindValue('params').ToJSON;
    end;
  finally
    mMessage.Free;
  end;
end;

/// <summary>Client, der jede Nachricht in ASeen notiert und Anfragen mit AAnswer beantwortet.</summary>
function AnsweringClient(ASeen: TStrings; const AAnswer: string): TLspClient;
var
  mClient: TLspClient;
begin
  mClient := nil;
  mClient := TLspClient.Create(
    procedure(const ABytes: TBytes)
    var
      Id: Integer;
      Params, Method: string;
      Reply: TBytes;
    begin
      Method := MessageOf(ABytes, Id, Params);
      ASeen.Add(Method + ' ' + Params);
      if Id > 0 then
      begin
        Reply := TLspFrameReader.Frame(Format('{"jsonrpc":"2.0","id":%d,"result":%s}', [Id, AAnswer]));
        mClient.Receive(Reply, Length(Reply));
      end;
    end);
  Result := mClient;
end;

{ TLspSessionPartsTests }

procedure TLspSessionPartsTests.BaseClassSyncsDocuments;
var
  mSeen: TStringList;
  mClient: TLspClient;
  mSession: TLspSessionBase;
  mText: string;
begin
  mSeen := nil;
  mSession := nil;
  mClient := nil;
  try
    mSeen := TStringList.Create;
    mClient := AnsweringClient(mSeen, 'null');
    mSession := TLspSessionBase.Create(mClient);
    mSession.Sync('C:\P\A.pas', 'unit A;');
    mSession.Sync('C:\P\A.pas', 'unit A;');
    mSession.Sync('C:\P\A.pas', 'unit A2;');
    Assert.IsTrue(mSession.SyncedText('c:\p\a.pas', mText));
    Assert.AreEqual('unit A2;', mText);
    mSession.Close('C:\P\A.pas');
    Assert.AreEqual(3, Integer(mSeen.Count), 'gleicher Text ohne didChange');
    Assert.StartsWith('textDocument/didOpen ', mSeen[0]);
    Assert.StartsWith('textDocument/didChange ', mSeen[1]);
    Assert.StartsWith('textDocument/didClose ', mSeen[2]);
    Assert.AreEqual(0, Integer(Length(mSession.SyncedFiles)));
  finally
    mSession.Free;
    mClient.Free;
    mSeen.Free;
  end;
end;

procedure TLspSessionPartsTests.RequestsClassReadsReferences;
var
  mSeen: TStringList;
  mClient: TLspClient;
  mSession: TLspSessionRequests;
  mLocations: TArray<TLspLocation>;
begin
  mSeen := nil;
  mSession := nil;
  mClient := nil;
  try
    mSeen := TStringList.Create;
    mClient := AnsweringClient(mSeen, '[{"uri":"file:///c:/p/kunde.pas","range":{"start":{"line":3,"character":4},' +
      '"end":{"line":3,"character":9}}},{"uri":"","range":{"start":{"line":1,"character":0}}},' +
      '{"uri":"file:///c:/p/kunde.pas","range":{"start":{"line":8,"character":2}},' +
      '"atlasConfidence":{"level":"inferred","reason":"text"}}]');
    mSession := TLspSessionRequests.Create(mClient);
    mLocations := mSession.References('C:\P\A.pas', 2, 5);
    Assert.AreEqual(2, Integer(Length(mLocations)), 'ohne Datei fällt weg');
    Assert.AreEqual(3, mLocations[0].Line);
    Assert.AreEqual(4, mLocations[0].Character);
    Assert.IsFalse(mLocations[0].Confidence.Inferred, 'sicherer Fundort');
    Assert.IsTrue(mLocations[1].Confidence.Inferred, 'erschlossener Fundort');
    Assert.Contains(mSeen.Text, '"includeDeclaration":false');
  finally
    mSession.Free;
    mClient.Free;
    mSeen.Free;
  end;
end;

const
  cFile = 'C:\P\A.pas';
  cKunde = 'file:///c:/p/kunde.pas';
  /// <summary>Location in kunde.pas, Zeile 3, Zeichen 4.</summary>
  cLocation = '{"uri":"file:///c:/p/kunde.pas","range":{"start":{"line":3,"character":4},' +
    '"end":{"line":3,"character":9}}}';

{ TLspSessionRequestsTests }

procedure TLspSessionRequestsTests.Setup;
begin
  FSeen := TStringList.Create;
end;

procedure TLspSessionRequestsTests.TearDown;
begin
  FreeAndNil(FSession);
  FreeAndNil(FClient);
  FreeAndNil(FSeen);
end;

procedure TLspSessionRequestsTests.Answer(const AResult: string);
begin
  FreeAndNil(FSession);
  FreeAndNil(FClient);
  FSeen.Clear;
  FClient := AnsweringClient(FSeen, AResult);
  FSession := TLspSessionRequests.Create(TLspClient(FClient));
end;

function TLspSessionRequestsTests.LastSent: string;
begin
  Result := '';
  if FSeen.Count > 0 then
  begin
    Result := FSeen[FSeen.Count - 1];
  end;
end;

procedure TLspSessionRequestsTests.SavedOnlyForSyncedFiles;
var
  mSession: TLspSessionRequests;
begin
  Answer('null');
  mSession := TLspSessionRequests(FSession);
  mSession.Saved(cFile);
  Assert.AreEqual(0, Integer(FSeen.Count), 'nicht abgeglichen');
  mSession.Sync(cFile, 'unit A;');
  mSession.Saved(cFile);
  Assert.AreEqual(2, Integer(FSeen.Count));
  Assert.StartsWith('textDocument/didSave ', LastSent);
end;

procedure TLspSessionRequestsTests.FilesChangedLeavesSyncedEditsToEditor;
var
  mSession: TLspSessionRequests;
begin
  Answer('null');
  mSession := TLspSessionRequests(FSession);
  mSession.Sync(cFile, 'unit A;');
  mSession.FilesChanged([TAtlasFileChange.Create(cFile, TAtlasFileChangeKind.Changed)]);
  Assert.AreEqual(1, Integer(FSeen.Count), 'nur didOpen');
  mSession.FilesChanged([TAtlasFileChange.Create(cFile, TAtlasFileChangeKind.Changed),
    TAtlasFileChange.Create('C:\P\B.pas', TAtlasFileChangeKind.Created),
    TAtlasFileChange.Create(cFile, TAtlasFileChangeKind.Deleted)]);
  Assert.StartsWith('workspace/didChangeWatchedFiles ', LastSent);
  Assert.Contains(LastSent, '"type":1');
  Assert.Contains(LastSent, '"type":3');
  Assert.DoesNotContain(LastSent, '"type":2');
end;

procedure TLspSessionRequestsTests.HoverSyncsFirstAndReadsContents;
var
  mSession: TLspSessionRequests;
  mResponse: TJSONValue;
begin
  Answer('{"contents":{"kind":"markdown","value":"**TKunde**"}}');
  mSession := TLspSessionRequests(FSession);
  Assert.AreEqual('**TKunde**', mSession.Hover(cFile, 'unit A;', 0, 5, 0));
  Assert.StartsWith('textDocument/didOpen ', FSeen[0]);
  Assert.StartsWith('textDocument/hover ', FSeen[1]);
  Assert.Contains(FSeen[1], '"position":{"line":0,"character":5}');
  mResponse := mSession.HoverResponseAt(cFile, 2, 1, 100);
  try
    Assert.AreEqual('**TKunde**', TLspSessionJson.HoverText(mResponse));
  finally
    mResponse.Free;
  end;
end;

procedure TLspSessionRequestsTests.NotifyPassesParams;
begin
  Answer('null');
  TLspSessionRequests(FSession).Notify('atlas/compileStarted',
    TJSONObject.Create(TJSONPair.Create('project', 'App')));
  Assert.AreEqual('atlas/compileStarted {"project":"App"}', LastSent);
end;

procedure TLspSessionRequestsTests.WorkspaceSymbolsNeedNameAndLocation;
var
  mSymbols: TArray<TAtlasSymbol>;
begin
  Answer('[{"name":"TKunde","containerName":"Kunden","kind":5,"location":' + cLocation + '},' +
    '{"name":"","location":' + cLocation + '},{"name":"OhneOrt","kind":12},7]');
  mSymbols := TLspSessionRequests(FSession).WorkspaceSymbols('Kun', 1000);
  Assert.AreEqual(1, Integer(Length(mSymbols)));
  Assert.AreEqual('TKunde', mSymbols[0].Name);
  Assert.AreEqual('Kunden', mSymbols[0].Container);
  Assert.AreEqual(5, mSymbols[0].Kind);
  Assert.AreEqual(TLspSessionJson.UriToPath(cKunde), mSymbols[0].FileName);
  Assert.AreEqual(3, mSymbols[0].Line);
  Assert.AreEqual(4, mSymbols[0].Character);
  Assert.IsFalse(mSymbols[0].Library_);
  Assert.AreEqual('workspace/symbol {"query":"Kun"}', LastSent);
  Answer('[{"name":"ShellExecute","kind":12,"location":' + cLocation + ',"atlasLibrary":true}]');
  Assert.IsTrue(TLspSessionRequests(FSession).WorkspaceSymbols('Shell', 1000)[0].Library_);
  Answer('null');
  Assert.AreEqual(0, Integer(Length(TLspSessionRequests(FSession).WorkspaceSymbols('Kun', 1000))));
end;

procedure TLspSessionRequestsTests.DocumentSymbolsOfFile;
var
  mSymbols: TArray<TAtlasSymbol>;
begin
  Answer('[{"name":"TKunde","kind":5,"location":' + cLocation + '}]');
  mSymbols := TLspSessionRequests(FSession).DocumentSymbols(cFile, 1000);
  Assert.AreEqual(1, Integer(Length(mSymbols)));
  Assert.AreEqual('TKunde', mSymbols[0].Name);
  Assert.AreEqual(3, mSymbols[0].Line);
  Assert.StartsWith('textDocument/documentSymbol {"textDocument":{"uri":', LastSent);
end;

procedure TLspSessionRequestsTests.CodeActionsTellHowTheyWereAsked;
var
  mSession: TLspSessionRequests;
  mActions: TArray<TLspCodeAction>;
begin
  Answer('[{"title":"Uses entfernen","kind":"quickfix"},{"kind":"quickfix"}]');
  mSession := TLspSessionRequests(FSession);
  mActions := mSession.CodeActions(cFile, TLspRange.Create(1, 2, 1, 6));
  Assert.AreEqual(1, Integer(Length(mActions)), 'ohne Titel fällt weg');
  Assert.AreEqual('Uses entfernen', mActions[0].Title);
  Assert.StartsWith('textDocument/codeAction {"textDocument":{"uri":', LastSent);
  Assert.Contains(LastSent, '"range":{"start":{"line":1,"character":2},"end":{"line":1,"character":6}}');
  Assert.Contains(LastSent, '"context":{"diagnostics":[],"triggerKind":2}', 'Befunde ermittelt der Server');
  mSession.InvokedCodeActions(cFile, TLspRange.Create(1, 2, 1, 6));
  Assert.Contains(LastSent, '"triggerKind":1');
end;

procedure TLspSessionRequestsTests.CommandArgumentsAreArray;
var
  mSession: TLspSessionRequests;
begin
  Answer('[{"title":"Ausführen"}]');
  mSession := TLspSessionRequests(FSession);
  Assert.AreEqual(1, Integer(Length(mSession.CommandActions('atlas.run', '[1,"b"]', 1000))));
  Assert.AreEqual('workspace/executeCommand {"command":"atlas.run","arguments":[1,"b"]}', LastSent);
  mSession.RunCommand('atlas.run', '{"kein":"Array"}', 1000).Free;
  Assert.AreEqual('workspace/executeCommand {"command":"atlas.run","arguments":[]}', LastSent);
  mSession.RunCommand('atlas.run', '  ', 1000).Free;
  Assert.AreEqual('workspace/executeCommand {"command":"atlas.run","arguments":[]}', LastSent);
end;

procedure TLspSessionRequestsTests.RunRequestParamsAreObject;
var
  mSession: TLspSessionRequests;
  mNever: TFunc<Boolean>;
begin
  Answer('{"ok":true}');
  mSession := TLspSessionRequests(FSession);
  mNever :=
    function: Boolean
    begin
      Result := False;
    end;
  mSession.RunRequest('atlas/x', '{"a":1}', 1000, mNever).Free;
  Assert.AreEqual('atlas/x {"a":1}', LastSent);
  mSession.RunRequest('atlas/x', '[1]', 1000, mNever).Free;
  Assert.AreEqual('atlas/x {}', LastSent);
  mSession.RunRequest('atlas/x', '', 1000, mNever).Free;
  Assert.AreEqual('atlas/x {}', LastSent);
end;

procedure TLspSessionRequestsTests.FormattingReadsCompleteEdits;
var
  mSession: TLspSessionRequests;
  mEdits: TArray<TLspTextEdit>;
begin
  Answer('[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":2}},"newText":"  "},' +
    '{"newText":"ohne Bereich"}]');
  mSession := TLspSessionRequests(FSession);
  mEdits := mSession.Formatting(cFile, 2, True, 1000);
  Assert.AreEqual(1, Integer(Length(mEdits)));
  Assert.AreEqual('  ', mEdits[0].NewText);
  Assert.AreEqual(2, mEdits[0].EndPos.Character);
  Assert.StartsWith('textDocument/formatting ', LastSent);
  Assert.Contains(LastSent, '"options":{"tabSize":2,"insertSpaces":true}');
  mSession.Formatting(cFile, TLspRange.Create(4, 0, 6, 0), 4, False, 1000);
  Assert.StartsWith('textDocument/rangeFormatting ', LastSent);
  Assert.Contains(LastSent, '"options":{"tabSize":4,"insertSpaces":false}');
  Assert.Contains(LastSent, '"range":{"start":{"line":4,"character":0},"end":{"line":6,"character":0}}');
  mSession.OnTypeFormatting(cFile, 3, 7, ';', TLspFormatOptions.Create(2, True), 1000);
  Assert.StartsWith('textDocument/onTypeFormatting ', LastSent);
  Assert.Contains(LastSent, '"ch":";","options":{"tabSize":2,"insertSpaces":true}');
  Answer('null');
  Assert.AreEqual(0, Integer(Length(TLspSessionRequests(FSession).Formatting(cFile, 2, True, 1000))));
end;

procedure TLspSessionRequestsTests.SelectionRangesFollowParents;
var
  mRanges: TArray<TLspRange>;
begin
  Answer('[{"range":{"start":{"line":2,"character":4},"end":{"line":2,"character":9}},"parent":' +
    '{"range":{"start":{"line":2,"character":0},"end":{"line":2,"character":20}},"parent":' +
    '{"range":{"start":{"line":1,"character":0},"end":{"line":5,"character":4}}}}}]');
  mRanges := TLspSessionRequests(FSession).SelectionRanges(cFile, 2, 5);
  Assert.AreEqual(3, Integer(Length(mRanges)));
  Assert.IsTrue(mRanges[0].Same(TLspRange.Create(2, 4, 2, 9)));
  Assert.IsTrue(mRanges[1].Same(TLspRange.Create(2, 0, 2, 20)));
  Assert.IsTrue(mRanges[2].Same(TLspRange.Create(1, 0, 5, 4)));
  Assert.Contains(LastSent, '"positions":[{"line":2,"character":5}]');
  Answer('[]');
  Assert.AreEqual(0, Integer(Length(TLspSessionRequests(FSession).SelectionRanges(cFile, 2, 5))));
end;

procedure TLspSessionRequestsTests.DefinitionReadsLocationOrLink;
var
  mLocation: TLspLocation;
begin
  Answer('[' + cLocation + ']');
  Assert.IsTrue(TLspSessionRequests(FSession).Definition(cFile, 'unit A;', 0, 1, mLocation));
  Assert.AreEqual(TLspSessionJson.UriToPath(cKunde), mLocation.FileName);
  Assert.AreEqual(3, mLocation.Line);
  Assert.AreEqual(4, mLocation.Character);
  Answer('{"targetUri":"file:///c:/p/kunde.pas","targetSelectionRange":{"start":{"line":7,"character":2},' +
    '"end":{"line":7,"character":5}}}');
  Assert.IsTrue(TLspSessionRequests(FSession).Definition(cFile, 'unit A;', 0, 1, mLocation));
  Assert.AreEqual(7, mLocation.Line);
  Assert.AreEqual(2, mLocation.Character);
  Answer('null');
  Assert.IsFalse(TLspSessionRequests(FSession).Definition(cFile, 'unit A;', 0, 1, mLocation));
  Assert.AreEqual('', mLocation.FileName);
  Answer('{"uri":"","range":{"start":{"line":1,"character":0}}}');
  Assert.IsFalse(TLspSessionRequests(FSession).Definition(cFile, 'unit A;', 0, 1, mLocation), 'ohne Datei');
  Answer('{"uri":"file:///c:/p/kunde.pas"}');
  Assert.IsFalse(TLspSessionRequests(FSession).Definition(cFile, 'unit A;', 0, 1, mLocation), 'ohne Bereich');
end;

procedure TLspSessionRequestsTests.LocationRequestsUseTheirMethod;
var
  mSession: TLspSessionRequests;
begin
  Answer('[' + cLocation + ']');
  mSession := TLspSessionRequests(FSession);
  Assert.AreEqual(3, mSession.Implementations(cFile, 1, 2)[0].Line);
  Assert.StartsWith('textDocument/implementation ', LastSent);
  Assert.AreEqual(3, mSession.TypeDefinition(cFile, 1, 2)[0].Line);
  Assert.StartsWith('textDocument/typeDefinition ', LastSent);
  Assert.AreEqual(3, mSession.Definitions(cFile, 1, 2)[0].Line);
  Assert.StartsWith('textDocument/definition ', LastSent);
  Assert.AreEqual(3, mSession.Declarations(cFile, 1, 2)[0].Line);
  Assert.StartsWith('textDocument/declaration ', LastSent);
end;

procedure TLspSessionRequestsTests.CompletionSendsTriggerContext;
var
  mSession: TLspSessionRequests;
begin
  Answer('{"isIncomplete":false,"items":[]}');
  mSession := TLspSessionRequests(FSession);
  mSession.Completion(cFile, 1, 2, 1000, '.', nil).Free;
  Assert.StartsWith('textDocument/completion ', LastSent);
  Assert.Contains(LastSent, '"context":{"triggerKind":2,"triggerCharacter":"."}');
  mSession.Completion(cFile, 1, 2, 1000, '', nil).Free;
  Assert.DoesNotContain(LastSent, '"context"');
  mSession.Completion(cFile, 1, 2, 1000).Free;
  Assert.StartsWith('textDocument/completion ', LastSent);
  Assert.DoesNotContain(LastSent, '"context"');
end;

procedure TLspSessionRequestsTests.EditorRequestsSendTheirParams;
var
  mSession: TLspSessionRequests;
begin
  Answer('{}');
  mSession := TLspSessionRequests(FSession);
  mSession.SignatureHelp(cFile, 1, 2, 1000).Free;
  Assert.StartsWith('textDocument/signatureHelp ', LastSent);
  mSession.ResolveCompletion(TJSONObject.Create(TJSONPair.Create('label', 'Kunde')), 1000).Free;
  Assert.AreEqual('completionItem/resolve {"label":"Kunde"}', LastSent);
  mSession.Rename(cFile, 1, 2, 'TKundeNeu', 1000).Free;
  Assert.StartsWith('textDocument/rename ', LastSent);
  Assert.Contains(LastSent, '"newName":"TKundeNeu"');
  mSession.LinkedLocals(cFile, 1, 2).Free;
  Assert.StartsWith('textDocument/linkedEditingRange ', LastSent);
  Assert.Contains(LastSent, '"atlasLocals":true');
end;

procedure TLspSessionRequestsTests.PrepareRenameTakesPlaceholderOrRange;
const
  cText = 'unit A;'#10'var Kunde: Integer;';
var
  mPlaceholder: string;
begin
  Answer('{"start":{"line":1,"character":4},"end":{"line":1,"character":9}}');
  Assert.IsTrue(TLspSessionRequests(FSession).PrepareRename(cFile, cText, 1, 5, mPlaceholder));
  Assert.AreEqual('Kunde', mPlaceholder, 'Text des Bereichs');
  Assert.StartsWith('textDocument/didOpen ', FSeen[0], 'erst abgleichen');
  Assert.StartsWith('textDocument/prepareRename ', LastSent);
  Answer('{"start":{"line":0,"character":5},"end":{"line":1,"character":3}}');
  Assert.IsTrue(TLspSessionRequests(FSession).PrepareRename(cFile, cText, 1, 5, mPlaceholder));
  Assert.AreEqual('A;'#10'var', mPlaceholder, 'Bereich über zwei Zeilen');
  Answer('{"range":{"start":{"line":1,"character":4},"end":{"line":1,"character":9}},"placeholder":"Kd"}');
  Assert.IsTrue(TLspSessionRequests(FSession).PrepareRename(cFile, cText, 1, 5, mPlaceholder));
  Assert.AreEqual('Kd', mPlaceholder);
  Answer('{"range":{"start":{"line":1,"character":4},"end":{"line":1,"character":9}}}');
  Assert.IsTrue(TLspSessionRequests(FSession).PrepareRename(cFile, cText, 1, 5, mPlaceholder));
  Assert.AreEqual('Kunde', mPlaceholder, 'Bereich in range');
  Answer('{"defaultBehavior":true}');
  Assert.IsTrue(TLspSessionRequests(FSession).PrepareRename(cFile, cText, 1, 5, mPlaceholder));
  Assert.AreEqual('', mPlaceholder);
  Answer('null');
  Assert.IsFalse(TLspSessionRequests(FSession).PrepareRename(cFile, cText, 1, 5, mPlaceholder));
end;

procedure TLspSessionRequestsTests.ReferencesCarryTheirAccess;
var
  mLocations: TArray<TLspLocation>;
begin
  Answer('[{"uri":"file:///c:/p/kunde.pas","range":{"start":{"line":3,"character":4}},"atlasAccess":"write"}]');
  mLocations := TLspSessionRequests(FSession).References(cFile, 2, 5);
  Assert.AreEqual(1, Integer(Length(mLocations)));
  Assert.AreEqual<TAtlasAccess>(TAtlasAccess.Write, mLocations[0].Access);
end;

procedure TLspSessionRequestsTests.ErrorWithoutMessageRaises;
var
  mFake: TAtlasLspSessionFake;
begin
  mFake := TAtlasLspSessionFake.Create('"error":{"code":-32603,"message":""}');
  try
    Assert.WillRaise(
      procedure
      begin
        mFake.Session.Impact('C:\P\U.pas', 1, 1, 1);
      end, ELspResponseError);
  finally
    mFake.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspSessionPartsTests);
  TDUnitX.RegisterTestFixture(TLspSessionRequestsTests);

end.
