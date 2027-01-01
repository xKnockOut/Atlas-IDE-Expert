unit Atlas.Plugin.Lsp.Session.Tests;

// Parameter von initialize und Antwort auf workspace/applyEdit (S-03a): Klassenfunktionen von TLspSession
// ohne Server und ohne Windows. Die Tests mit Client und Server stehen in Atlas.Plugin.Lsp.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspInitializeParamsTests = class
  public
    [Test]
    procedure InitializeParamsAnnouncesApplyEditOnlyWithHandler;
    [Test]
    procedure InitializeParamsHasPlainTextHoverAndSnippets;
    [Test]
    procedure InitializeParamsCarriesWorkspaceFolders;
    [Test]
    procedure InitializeParamsMergesSettingsAndContexts;
    [Test]
    procedure InitializeParamsWithoutOptionsHasNoInitializationOptions;
    /// <summary>#1458: Sprache der Oberfläche als initializationOptions.locale und locale.</summary>
    [Test]
    procedure InitializeParamsCarriesLocale;
    /// <summary>#1458: Angaben nur mit Sprache, ohne Einstellungen.</summary>
    [Test]
    procedure InitializeOptionsForLocale;
    [Test]
    procedure ApplyEditAnswerOmitsEmptyReason;
    /// <summary>#621: data.tag einer CodeAction landet in Tag.</summary>
    [Test]
    procedure CodeActionCarriesTag;
    /// <summary>#2054: data.choices lesen; abgewählte Teile entfernen ihre Edits.</summary>
    [Test]
    procedure CodeActionChoicesFilterEdits;
    /// <summary>#503: Gliederung flach, Container = Elternsymbol; SymbolInformation ebenso.</summary>
    [Test]
    procedure DocumentSymbolsAreFlattened;
    [Test]
    procedure InlineValueRefsAreVariableLookups;
  end;

  /// <summary>Antwort von atlas/impact (#1120): Ebenen, Ursachen, Formulare, Tests, Grenzen.</summary>
  [TestFixture]
  TLspImpactResponseTests = class
  public
    [Test]
    procedure ImpactFromJson;
    [Test]
    procedure ImpactWithoutSymbol;
    /// <summary>Antwort von atlas/affectedTests (#1353): Tests mit Gründen, alle nötig, ohne Objekt.</summary>
    [Test]
    procedure AffectedTestsFromJson;
    /// <summary>Vorfahr TLspSessionJson allein: ohne Objekt leere Ergebnisse; Einrückung für Formatieren.</summary>
    [Test]
    procedure JsonClassWithoutObject;
  end;

  /// <summary>Anfragen von TLspSession an einen Client mit fester Antwort: gesendete Parameter und gelesenes
  /// Ergebnis.</summary>
  [TestFixture]
  TLspSessionRequestTests = class
  private
    FFake: TObject;
    procedure Reply(const AReply: string);
    function Sent: string;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Parameternamen, Typmarken, Endmarken mit Blockanfang, Include-Symbole, Steuerzeichen und Methode
    /// ohne Self; andere Arten, Einträge ohne Position oder Beschriftung und Kommentare ohne „//“ fallen weg.</summary>
    [Test]
    procedure InlayHintsReadEveryKind;
    /// <summary>Zeilenbereich bis einschließlich AToLine; Mindestlänge der Endmarken nur, wenn gesetzt.</summary>
    [Test]
    procedure InlayHintsSendRangeAndEndMarkers;
    /// <summary>Ohne neuen, nicht leeren Ausdruck bleibt der alte.</summary>
    [Test]
    procedure QualifyKeepsExpressionWithoutAnswer;
    /// <summary>Aufrufe fragen prepareCallHierarchy, Typen prepareTypeHierarchy.</summary>
    [Test]
    procedure PrepareHierarchyChoosesMethod;
    /// <summary>Eingehende Aufrufe aus from samt Sicherheit und Dispatch am Aufruf; Untertypen direkt;
    /// Element ohne gültiges JSON fragt nicht.</summary>
    [Test]
    procedure HierarchyChildrenReadCallsAndTypes;
    /// <summary>Ohne Bericht bleibt die Datei; previousResultId nur, wenn bekannt.</summary>
    [Test]
    procedure DocumentDiagnosticsKeepFile;
    /// <summary>Nur Berichte mit resultId gehen als previousResultIds mit; Berichte ohne Datei fallen weg.</summary>
    [Test]
    procedure WorkspaceDiagnosticsSendKnownIds;
    /// <summary>Fehlerantwort auf einen Befehl ergibt nil statt einer Ausnahme.</summary>
    [Test]
    procedure ExecuteCommandAnswersNilOnError;
    /// <summary>Atlas-Anfragen (Schalter, Debugger, Ausdrücke, Auswirkung, betroffene Tests, Inline-Werte) mit
    /// ihren Parametern.</summary>
    [Test]
    procedure AtlasRequestsSendTheirParams;
    /// <summary>Sitzung aus einer Quelle; ohne Quelle nil. Frische Sitzung ohne Fortschritt.</summary>
    [Test]
    procedure FromSourceAndIdleProgress;
  end;

  /// <summary>Zugriff auf die abgeglichenen Dokumente aus mehreren Threads.</summary>
  [TestFixture]
  TLspSessionLockTests = class
  public
    /// <summary>OpenDocuments und Reopen warten, solange ein anderer Thread abgleicht (#4553).</summary>
    [Test]
    procedure OpenDocumentsAndReopenWaitForSync;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.SyncObjs,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.Tests.LspSessionFake;

function Context(const AProject: string): TAtlasProjectContext;
begin
  Result := Default(TAtlasProjectContext);
  Result.Project := AProject;
  Result.Configuration := 'Debug';
  Result.Platform := 'Win64';
end;

{ TLspInitializeParamsTests }

procedure TLspInitializeParamsTests.InitializeParamsAnnouncesApplyEditOnlyWithHandler;
var
  mParams: TJSONObject;
begin
  mParams := TLspSession.InitializeParams(nil, '', nil, True);
  try
    Assert.IsTrue(mParams.GetValue<Boolean>('capabilities.workspace.applyEdit'));
  finally
    mParams.Free;
  end;
  mParams := TLspSession.InitializeParams(nil, '', nil, False);
  try
    Assert.IsFalse(mParams.GetValue<Boolean>('capabilities.workspace.applyEdit'));
    Assert.IsTrue(mParams.GetValue<Boolean>('capabilities.workspace.diagnostics.refreshSupport'));
  finally
    mParams.Free;
  end;
end;

procedure TLspInitializeParamsTests.InitializeParamsHasPlainTextHoverAndSnippets;
var
  mParams: TJSONObject;
  mFormats: TJSONArray;
begin
  mParams := TLspSession.InitializeParams(nil, '', nil, False);
  try
    mFormats := mParams.GetValue<TJSONArray>('capabilities.textDocument.hover.contentFormat');
    Assert.AreEqual(1, Integer(mFormats.Count));
    Assert.AreEqual('plaintext', mFormats.Items[0].Value);
    Assert.IsTrue(mParams.GetValue<Boolean>('capabilities.textDocument.completion.completionItem.snippetSupport'));
    Assert.IsFalse(mParams.GetValue<Boolean>('capabilities.textDocument.diagnostic.dynamicRegistration'));
    Assert.AreEqual('Atlas IDE Expert', mParams.GetValue<string>('clientInfo.name'));
    Assert.IsTrue(mParams.GetValue('processId') is TJSONNull);
  finally
    mParams.Free;
  end;
end;

procedure TLspInitializeParamsTests.InitializeParamsCarriesWorkspaceFolders;
var
  mParams: TJSONObject;
begin
  mParams := TLspSession.InitializeParams(['C:\A\Eins.dproj', 'C:\B\Zwei.dproj'], '', nil, False);
  try
    Assert.AreEqual(2, mParams.GetValue<TJSONArray>('workspaceFolders').Count);
    Assert.AreEqual('Eins', TJSONObject(mParams.GetValue<TJSONArray>('workspaceFolders').Items[0])
      .GetValue<string>('name'));
  finally
    mParams.Free;
  end;
  mParams := TLspSession.InitializeParams(nil, '', nil, False);
  try
    Assert.IsNull(mParams.GetValue('workspaceFolders'));
  finally
    mParams.Free;
  end;
end;

procedure TLspInitializeParamsTests.InitializeParamsMergesSettingsAndContexts;
var
  mParams: TJSONObject;
begin
  mParams := TLspSession.InitializeParams(nil, '{"rules":{"x":"off"}}',
    [Context('C:\A\Eins.dproj'), Context('C:\B\Zwei.dproj')], False);
  try
    Assert.AreEqual('off', mParams.GetValue<string>('initializationOptions.settings.atlas.rules.x'));
    Assert.AreEqual(2, mParams.GetValue<TJSONArray>('initializationOptions.projectContexts').Count);
    Assert.AreEqual('Win64', TJSONObject(mParams.GetValue<TJSONArray>('initializationOptions.projectContexts')
      .Items[1]).GetValue<string>('platform'));
  finally
    mParams.Free;
  end;
  // Nur Kontexte: initializationOptions entsteht trotzdem.
  mParams := TLspSession.InitializeParams(nil, '', [Context('C:\A\Eins.dproj')], False);
  try
    Assert.AreEqual(1, mParams.GetValue<TJSONArray>('initializationOptions.projectContexts').Count);
    Assert.IsNull(mParams.GetValue<TJSONObject>('initializationOptions').GetValue('settings'));
  finally
    mParams.Free;
  end;
end;

procedure TLspInitializeParamsTests.InitializeParamsWithoutOptionsHasNoInitializationOptions;
var
  mParams: TJSONObject;
begin
  mParams := TLspSession.InitializeParams(['C:\A\Eins.dproj'], '', nil, True);
  try
    Assert.IsNull(mParams.GetValue('initializationOptions'));
  finally
    mParams.Free;
  end;
end;

procedure TLspInitializeParamsTests.InitializeParamsCarriesLocale;
var
  mParams: TJSONObject;
begin
  mParams := TLspSession.InitializeParams(nil, '', nil, False, 'en');
  try
    Assert.AreEqual('en', mParams.GetValue<string>('initializationOptions.locale'));
    Assert.AreEqual('en', mParams.GetValue<string>('locale'));
  finally
    mParams.Free;
  end;
  mParams := TLspSession.InitializeParams(nil, '', nil, False, '');
  try
    Assert.IsNull(mParams.GetValue('locale'));
    Assert.IsNull(mParams.GetValue('initializationOptions'));
  finally
    mParams.Free;
  end;
end;

procedure TLspInitializeParamsTests.InitializeOptionsForLocale;
var
  mOptions: TLspInitializeOptions;
begin
  mOptions := TLspInitializeOptions.ForLocale('de');
  Assert.AreEqual('de', mOptions.Locale);
  Assert.AreEqual('', mOptions.Settings);
end;

procedure TLspInitializeParamsTests.ApplyEditAnswerOmitsEmptyReason;
var
  mAnswer: TJSONObject;
begin
  mAnswer := TLspSession.ApplyEditAnswer(True, '');
  try
    Assert.IsTrue(mAnswer.GetValue<Boolean>('applied'));
    Assert.IsNull(mAnswer.GetValue('failureReason'));
  finally
    mAnswer.Free;
  end;
  mAnswer := TLspSession.ApplyEditAnswer(False, 'Datei schreibgeschützt');
  try
    Assert.IsFalse(mAnswer.GetValue<Boolean>('applied'));
    Assert.AreEqual('Datei schreibgeschützt', mAnswer.GetValue<string>('failureReason'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspInitializeParamsTests.CodeActionCarriesTag;
var
  mValue: TJSONValue;
  mAction: TLspCodeAction;
begin
  mValue := TJSONObject.ParseJSONValue('{"title":"Vcl.Grids entfernen","kind":"quickfix","data":{"tag":"uses.remove"}}');
  try
    Assert.IsTrue(TLspCodeActionReader.FromJson(mValue, mAction));
    Assert.AreEqual('uses.remove', mAction.Tag);
  finally
    mValue.Free;
  end;
  mValue := TJSONObject.ParseJSONValue('{"title":"Ohne","kind":"quickfix"}');
  try
    Assert.IsTrue(TLspCodeActionReader.FromJson(mValue, mAction));
    Assert.AreEqual('', mAction.Tag);
  finally
    mValue.Free;
  end;
end;

procedure TLspInitializeParamsTests.CodeActionChoicesFilterEdits;
var
  mValue: TJSONValue;
  mAction, mChosen: TLspCodeAction;
begin
  mValue := TJSONObject.ParseJSONValue('{"title":"Methode extrahieren und 2 gleiche Stellen ersetzen",' +
    '"kind":"refactor.extract","edit":{"changes":{"file:///C:/P/U.pas":[' +
    '{"range":{"start":{"line":1,"character":0},"end":{"line":1,"character":0}},"newText":"neu"},' +
    '{"range":{"start":{"line":3,"character":0},"end":{"line":3,"character":4}},"newText":"A"},' +
    '{"range":{"start":{"line":5,"character":0},"end":{"line":5,"character":4}},"newText":"B"},' +
    '{"range":{"start":{"line":7,"character":0},"end":{"line":7,"character":4}},"newText":""}]}},' +
    '"data":{"choices":[{"title":"Zeile 4 in TA.X","range":{"start":{"line":3,"character":0}}},' +
    '{"title":"Zeile 6 in TA.Y","range":{"start":{"line":5,"character":0}}}],' +
    '"editChoices":[[],[0],[1],[0,1]]}}');
  try
    Assert.IsTrue(TLspCodeActionReader.FromJson(mValue, mAction));
  finally
    mValue.Free;
  end;
  Assert.AreEqual(2, Integer(Length(mAction.Choices)));
  Assert.AreEqual('Zeile 6 in TA.Y', mAction.Choices[1].Title);
  Assert.AreEqual(5, mAction.Choices[1].Line);
  mChosen := mAction.WithChoices([True, True]);
  Assert.AreEqual(4, Integer(Length(mChosen.Edit.Files[0].Edits)));
  mChosen := mAction.WithChoices([True, False]);
  Assert.AreEqual(2, Integer(Length(mChosen.Edit.Files[0].Edits)));
  Assert.AreEqual('A', mChosen.Edit.Files[0].Edits[1].NewText);
  // Das Original bleibt vollständig.
  Assert.AreEqual(4, Integer(Length(mAction.Edit.Files[0].Edits)));
end;

procedure TLspInitializeParamsTests.DocumentSymbolsAreFlattened;
var
  mResponse: TJSONValue;
  mSymbols: TArray<TAtlasSymbol>;
begin
  mResponse := TJSONObject.ParseJSONValue('[{"name":"TKunde","kind":5,"range":{"start":{"line":3,"character":2}},' +
    '"selectionRange":{"start":{"line":3,"character":4}},"children":[{"name":"Laden","kind":6,' +
    '"selectionRange":{"start":{"line":9,"character":14}}}]},{"name":"Hilfe","kind":12,' +
    '"range":{"start":{"line":20,"character":0}}}]');
  try
    mSymbols := TLspSession.SymbolsOfDocument(mResponse, 'C:\P\Kunden.pas');
  finally
    mResponse.Free;
  end;
  Assert.AreEqual(3, Integer(Length(mSymbols)));
  Assert.AreEqual('TKunde', mSymbols[0].Name);
  Assert.AreEqual(4, mSymbols[0].Character);
  Assert.AreEqual('Laden', mSymbols[1].Name);
  Assert.AreEqual('TKunde', mSymbols[1].Container);
  Assert.AreEqual(9, mSymbols[1].Line);
  Assert.AreEqual('C:\P\Kunden.pas', mSymbols[1].FileName);
  Assert.AreEqual('Hilfe', mSymbols[2].Name);
  Assert.AreEqual(20, mSymbols[2].Line);
  Assert.AreEqual('', mSymbols[2].Container);
  mResponse := TJSONObject.ParseJSONValue('[{"name":"Laden","kind":6,"containerName":"TKunde",' +
    '"location":{"uri":"file:///C:/P/Kunden.pas","range":{"start":{"line":7,"character":3}}}}]');
  try
    mSymbols := TLspSession.SymbolsOfDocument(mResponse, 'C:\P\Kunden.pas');
  finally
    mResponse.Free;
  end;
  Assert.AreEqual(1, Integer(Length(mSymbols)));
  Assert.AreEqual('TKunde', mSymbols[0].Container);
  Assert.AreEqual(7, mSymbols[0].Line);
  Assert.AreEqual(Integer(0), Integer(Length(TLspSession.SymbolsOfDocument(nil, 'x'))));
end;

{ TLspImpactResponseTests }

const
  cImpactJson =
    '{"symbol":{"name":"Ziel","uri":"file:///c%3A/p/Werkzeug.pas","selectionRange":{"start":{"line":13,' +
    '"character":10},"end":{"line":13,"character":14}}},"symbolForms":[],"depth":2,"places":[' +
    '{"level":1,"edge":"call","cause":-1,"item":{"name":"Hilfe","uri":"file:///c%3A/p/Werkzeug.pas",' +
    '"selectionRange":{"start":{"line":31,"character":10},"end":{"line":31,"character":15}}},"ranges":[' +
    '{"start":{"line":33,"character":2},"end":{"line":33,"character":6}},{"start":{"line":34,"character":2},' +
    '"end":{"line":34,"character":6}}],"forms":[]},' +
    '{"level":2,"edge":"call","cause":0,"item":{"name":"Button1Click","uri":"file:///c%3A/p/Haupt.pas",' +
    '"selectionRange":{"start":{"line":9,"character":17},"end":{"line":9,"character":29}}},"ranges":[' +
    '{"start":{"line":11,"character":2},"end":{"line":11,"character":6}}],"atlasConfidence":{"level":"inferred",' +
    '"reason":"virtual","detail":"über Basis"},"forms":[{"uri":"file:///c%3A/p/Haupt.dfm","range":{"start":' +
    '{"line":2,"character":14},"end":{"line":2,"character":26}},"text":"OnClick = Button1Click"}]},' +
    '{"level":2,"edge":"call","cause":0,"item":{"name":"PrueftHilfe","uri":"file:///c%3A/p/Werkzeug.Tests.pas",' +
    '"selectionRange":{"start":{"line":11,"character":25},"end":{"line":11,"character":36}}},"ranges":[],' +
    '"forms":[],"test":"Werkzeug.Tests.TWerkzeugTests.PrueftHilfe"}],' +
    '"tests":[{"name":"Werkzeug.Tests.TWerkzeugTests.PrueftHilfe","run":["Werkzeug.Tests.TWerkzeugTests.PrueftHilfe"],' +
    '"uri":"file:///c%3A/p/Werkzeug.Tests.pas","line":11,"level":2},{"name":"A.T.Fall","run":["A.T.Fall.Eins",' +
    '"A.T.Fall.Zwei"],"uri":"file:///c%3A/p/A.pas","line":3,"level":2},{"name":"B.T.Ohne","uri":' +
    '"file:///c%3A/p/B.pas","line":4,"level":2}],"limits":{"depth":true,"count":false,"time":true},' +
    '"unexpanded":2,"maxPlaces":1000,"timeoutMs":8000}';

{ TLspImpactResponseTests }

procedure TLspImpactResponseTests.ImpactFromJson;
var
  mJson: TJSONValue;
  mImpact: TAtlasImpact;
  mChildren: TArray<Integer>;
begin
  mJson := TJSONObject.ParseJSONValue(cImpactJson);
  try
    mImpact := TLspSession.ImpactFromJson(mJson);
  finally
    mJson.Free;
  end;
  Assert.IsTrue(mImpact.Found);
  Assert.AreEqual('Ziel', mImpact.Symbol.Name);
  Assert.AreEqual(2, mImpact.Depth);
  Assert.AreEqual(3, Integer(Length(mImpact.Places)));
  Assert.AreEqual(1, mImpact.LevelCount(1));
  Assert.AreEqual(2, mImpact.LevelCount(2));
  Assert.AreEqual(2, mImpact.CountFrom(2));
  mChildren := mImpact.Children(0);
  Assert.AreEqual(2, Integer(Length(mChildren)));
  Assert.AreEqual(1, mChildren[0]);
  Assert.AreEqual(1, Integer(Length(mImpact.Children(-1))));
  // Doppelklick: erste Verwendung der Ursache in der Stelle.
  Assert.AreEqual(2, mImpact.Places[0].UseCount);
  Assert.AreEqual(33, mImpact.Places[0].UseLine);
  Assert.AreEqual(2, mImpact.Places[0].UseCharacter);
  // Ohne Verwendung (Override) die Stelle selbst.
  Assert.AreEqual(11, mImpact.Places[2].UseLine);
  Assert.AreEqual(25, mImpact.Places[2].UseCharacter);
  Assert.IsTrue(mImpact.Places[1].Item.Confidence.Inferred);
  Assert.AreEqual(1, Integer(Length(mImpact.Places[1].Forms)));
  Assert.AreEqual('OnClick = Button1Click', mImpact.Places[1].Forms[0].Text);
  Assert.AreEqual(2, mImpact.Places[1].Forms[0].Line);
  Assert.AreEqual('Werkzeug.Tests.TWerkzeugTests.PrueftHilfe', mImpact.Places[2].Test);
  Assert.AreEqual(3, Integer(Length(mImpact.Tests)));
  Assert.AreEqual(11, mImpact.Tests[0].Line);
  // Ohne "run" läuft der Test unter seinem Namen.
  Assert.AreEqual('B.T.Ohne', mImpact.Tests[2].RunNames[0]);
  Assert.AreEqual(4, Integer(Length(mImpact.RunNames)));
  Assert.AreEqual('A.T.Fall.Zwei', mImpact.RunNames[2]);
  Assert.IsTrue(mImpact.DepthReached);
  Assert.IsFalse(mImpact.CountReached);
  Assert.IsTrue(mImpact.TimeReached);
  Assert.AreEqual(2, mImpact.Unexpanded);
  Assert.AreEqual(8000, mImpact.TimeoutMs);
end;

procedure TLspImpactResponseTests.ImpactWithoutSymbol;
var
  mJson: TJSONValue;
begin
  Assert.IsFalse(TLspSession.ImpactFromJson(nil).Found);
  mJson := TJSONNull.Create;
  try
    Assert.IsFalse(TLspSession.ImpactFromJson(mJson).Found);
  finally
    mJson.Free;
  end;
end;

procedure TLspImpactResponseTests.AffectedTestsFromJson;
var
  mJson: TJSONValue;
  mFound: TAtlasAffectedTests;
begin
  mJson := TJSONObject.ParseJSONValue('{"base":"main","depth":3,"all":false,"reason":"","run":["B.T.M",' +
    '"B.T.N"],"tests":[{"name":"B.T.M","unit":"B","fixture":"T","method":"M","run":["B.T.M"],' +
    '"uri":"file:///c%3A/p/B.pas","line":7,"reasons":[{"change":"TBaseline.Match","path":["TBaseline.Match",' +
    '"T.M"],"inferred":true}]},{"name":"B.T.N","uri":"file:///c%3A/p/B.pas","line":9,"reasons":[]}],' +
    '"changes":[{"kind":"symbol","name":"TBaseline.Match","place":"implementation","uri":"file:///c%3A/p/A.pas"}],' +
    '"files":["file:///c%3A/p/Laden.dfm"],' +
    '"skipped":[{"uri":"file:///c%3A/p/Lies.md","reason":"keine Delphi-Quelle","outside":false},' +
    '{"uri":"file:///c%3A/x/C.pas","reason":"nicht in den Projekten","outside":true}],"limits":{}}');
  try
    mFound := TLspSession.AffectedTestsFromJson(mJson);
  finally
    mJson.Free;
  end;
  Assert.AreEqual('main', mFound.Base);
  Assert.AreEqual(3, mFound.Depth);
  Assert.IsFalse(mFound.All);
  Assert.AreEqual(2, Integer(Length(mFound.Run)));
  Assert.AreEqual(2, Integer(Length(mFound.Tests)));
  Assert.AreEqual('B.T.M', mFound.Tests[0].Name);
  Assert.AreEqual(7, mFound.Tests[0].Line);
  Assert.AreEqual('TBaseline.Match → T.M (erschlossen)', mFound.Tests[0].Reasons[0]);
  // Ohne "run" läuft der Test unter seinem Namen.
  Assert.AreEqual('B.T.N', mFound.Tests[1].RunNames[0]);
  Assert.AreEqual('TBaseline.Match', mFound.Changes[0]);
  Assert.AreEqual(1, mFound.Outside, 'geänderte Quellen außerhalb der Projekte');
  Assert.AreEqual(1, Integer(Length(mFound.Files)));
  Assert.IsTrue(mFound.Files[0].EndsWith('Laden.dfm'), mFound.Files[0]);
  mJson := TJSONObject.ParseJSONValue('{"base":"BASE","all":true,"reason":"Testprogramm Tests.dpr geändert"}');
  try
    mFound := TLspSession.AffectedTestsFromJson(mJson);
  finally
    mJson.Free;
  end;
  Assert.IsTrue(mFound.All);
  Assert.AreEqual('Testprogramm Tests.dpr geändert', mFound.AllReason);
  Assert.AreEqual(0, Integer(Length(TLspSession.AffectedTestsFromJson(nil).Tests)));
end;

procedure TLspInitializeParamsTests.InlineValueRefsAreVariableLookups;
var
  mResponse: TJSONValue;
  mRefs: TAtlasInlineValueRefs;
begin
  // #508: nur variableName; Text- und Ausdrucks-Werte wertet Atlas nicht aus (keine Nebenwirkungen).
  mResponse := TJSONObject.ParseJSONValue('[{"range":{"start":{"line":23,"character":2},"end":{"line":23,' +
    '"character":7}},"variableName":"Summe","caseSensitiveLookup":false,"atlasType":"Integer"},' +
    '{"range":{"start":{"line":24,"character":0}},"text":"x"},' +
    '{"range":{"start":{"line":24,"character":4}},"expression":"Liste.Count"},' +
    '{"range":{"start":{"line":24,"character":9}},"variableName":"Datum"}]');
  try
    mRefs := TLspSession.InlineValueRefsOf(mResponse);
  finally
    mResponse.Free;
  end;
  Assert.AreEqual(2, Integer(Length(mRefs)));
  Assert.AreEqual('Summe', mRefs[0].Name);
  Assert.AreEqual(23, mRefs[0].Line);
  Assert.AreEqual(2, mRefs[0].Character);
  Assert.AreEqual('Integer', mRefs[0].TypeName);
  Assert.AreEqual('Datum', mRefs[1].Name);
  Assert.AreEqual('', mRefs[1].TypeName);
  Assert.AreEqual(0, Integer(Length(TLspSession.InlineValueRefsOf(nil))), 'ohne Antwort');
end;

procedure TLspImpactResponseTests.JsonClassWithoutObject;
var
  mOptions: TLspFormatOptions;
begin
  Assert.AreEqual(0, Integer(Length(TLspSessionJson.ImpactFromJson(nil).Places)));
  Assert.AreEqual(0, Integer(Length(TLspSessionJson.AffectedTestsFromJson(nil).Tests)));
  Assert.AreEqual(0, Integer(Length(TLspSessionJson.LocationsOf(nil))));
  mOptions := TLspFormatOptions.Create(4, False);
  Assert.AreEqual(4, mOptions.TabSize);
  Assert.IsFalse(mOptions.InsertSpaces);
end;

{ TLspSessionRequestTests }

const
  cFile = 'C:\P\A.pas';
  cPosition = '"position":{"line":4,"character":10}';

procedure TLspSessionRequestTests.TearDown;
begin
  FreeAndNil(FFake);
end;

procedure TLspSessionRequestTests.Reply(const AReply: string);
begin
  FreeAndNil(FFake);
  FFake := TAtlasLspSessionFake.Create(AReply);
end;

function TLspSessionRequestTests.Sent: string;
begin
  Result := TAtlasLspSessionFake(FFake).Sent;
end;

/// <summary>Sitzung der Fälschung.</summary>
function SessionOf(AFake: TObject): TLspSession;
begin
  Result := TAtlasLspSessionFake(AFake).Session;
end;

procedure TLspSessionRequestTests.InlayHintsReadEveryKind;
var
  mHints: TArray<TAtlasInlayHint>;
begin
  Reply('"result":[{"kind":2,"label":"AValue:",' + cPosition + '},' +
    '{"kind":1,"label":": TStringList",' + cPosition + '},' +
    '{"label":[{"value":"// "},{"value":"if Ready"}],' + cPosition + ',"data":{"blockStart":{"line":2,"character":3}}},' +
    '{"label":"x",' + cPosition + ',"data":{"includeDefines":{"names":["DEBUG","TRACE"]}}},' +
    '{"label":"#9",' + cPosition + ',"data":{"controlChar":{"code":9}}},' +
    '{"label":"Self",' + cPosition + ',"data":{"methodWithoutSelf":true}},' +
    '{"label":"NUL",' + cPosition + ',"data":{"controlChar":{"code":0}}},' +
    '{"label":"// unit",' + cPosition + ',"data":{"blockStart":{"line":0,"character":0}}},' +
    '{"kind":2,"label":"AFirst:","position":{"line":0,"character":3}},' +
    '{"label":"kein Kommentar",' + cPosition + '},{"kind":3,"label":"x",' + cPosition + '},' +
    '{"kind":2,"label":"ohne Position:"},{"kind":2,"label":"",' + cPosition + '},7]');
  mHints := SessionOf(FFake).InlayHints(cFile, 0, 20, 1000);
  Assert.AreEqual(9, Integer(Length(mHints)));
  Assert.AreEqual('AValue', mHints[0].Name);
  Assert.AreEqual(4, mHints[0].Line);
  Assert.AreEqual(10, mHints[0].Character);
  Assert.IsTrue(mHints[1].TypeHint);
  Assert.AreEqual('TStringList', mHints[1].Name);
  Assert.IsTrue(mHints[2].EndLabel);
  Assert.AreEqual('if Ready', mHints[2].Name);
  Assert.IsTrue(mHints[2].HasBlock);
  Assert.AreEqual(2, mHints[2].BlockLine);
  Assert.AreEqual(3, mHints[2].BlockCharacter);
  Assert.IsTrue(mHints[3].DefineHint);
  Assert.AreEqual('DEBUG, TRACE', mHints[3].Name);
  Assert.IsTrue(mHints[4].CharHint);
  Assert.IsTrue(mHints[5].MethodHint);
  Assert.IsTrue(mHints[6].CharHint, 'Steuerzeichen 0');
  Assert.IsTrue(mHints[7].HasBlock, 'Blockanfang in Zeile 0');
  Assert.AreEqual('AFirst', mHints[8].Name, 'Hinweis in Zeile 0');
  Assert.IsFalse(mHints[0].TypeHint or mHints[0].EndLabel or mHints[0].DefineHint);
end;

procedure TLspSessionRequestTests.InlayHintsSendRangeAndEndMarkers;
var
  mHints: TArray<TAtlasInlayHint>;
begin
  Reply('"result":[{"label":"// begin",' + cPosition + '}]');
  mHints := SessionOf(FFake).InlayHints(cFile, 3, 20, 5, 1000);
  Assert.AreEqual(1, Integer(Length(mHints)));
  Assert.IsFalse(mHints[0].HasBlock, 'ohne Blockanfang');
  Assert.Contains(Sent, '"method":"textDocument/inlayHint"');
  Assert.Contains(Sent, '"textDocument":{"uri":"');
  Assert.Contains(Sent, '"range":{"start":{"line":3,"character":0},"end":{"line":21,"character":0}}');
  Assert.Contains(Sent, '"atlas":{"endMarkerMinLines":5}');
  SessionOf(FFake).InlayHints(cFile, 3, 20, 1000);
  Assert.DoesNotContain(Sent, '"atlas"');
  Reply('"result":null');
  Assert.AreEqual(0, Integer(Length(SessionOf(FFake).InlayHints(cFile, 3, 20, 1000))));
end;

procedure TLspSessionRequestTests.QualifyKeepsExpressionWithoutAnswer;
begin
  Reply('"result":{"expression":"Self.FKunde"}');
  Assert.AreEqual('Self.FKunde', SessionOf(FFake).QualifyWithExpression(cFile, 3, 4, 'FKunde', 1000));
  Assert.Contains(Sent, '"method":"atlas/qualifyWithExpression"');
  Assert.Contains(Sent, '"expression":"FKunde"');
  Assert.Contains(Sent, '"position":{"line":3,"character":4}');
  Reply('"result":{"expression":"  "}');
  Assert.AreEqual('FKunde', SessionOf(FFake).QualifyWithExpression(cFile, 3, 4, 'FKunde', 1000));
  Reply('"result":null');
  Assert.AreEqual('FKunde', SessionOf(FFake).QualifyWithExpression(cFile, 3, 4, 'FKunde', 1000));
end;

procedure TLspSessionRequestTests.PrepareHierarchyChoosesMethod;
var
  mItems: TArray<TAtlasHierarchyItem>;
begin
  Reply('"result":[{"name":"Run","kind":6,"uri":"file:///c:/p/kunde.pas","selectionRange":' +
    '{"start":{"line":8,"character":2}}},7]');
  mItems := SessionOf(FFake).PrepareHierarchy(TAtlasHierarchyDirection.Incoming, cFile, 8, 3);
  Assert.AreEqual(1, Integer(Length(mItems)));
  Assert.AreEqual('Run', mItems[0].Name);
  Assert.AreEqual(8, mItems[0].Line);
  Assert.Contains(Sent, '"method":"textDocument/prepareCallHierarchy"');
  SessionOf(FFake).PrepareHierarchy(TAtlasHierarchyDirection.Outgoing, cFile, 8, 3);
  Assert.Contains(Sent, '"method":"textDocument/prepareCallHierarchy"');
  SessionOf(FFake).PrepareHierarchy(TAtlasHierarchyDirection.Subtypes, cFile, 8, 3);
  Assert.Contains(Sent, '"method":"textDocument/prepareTypeHierarchy"');
  Reply('"result":null');
  Assert.AreEqual(0, Integer(Length(SessionOf(FFake).PrepareHierarchy(TAtlasHierarchyDirection.Supertypes,
    cFile, 8, 3))));
end;

procedure TLspSessionRequestTests.HierarchyChildrenReadCallsAndTypes;
var
  mItem: TAtlasHierarchyItem;
  mChildren: TArray<TAtlasHierarchyItem>;
begin
  mItem := Default(TAtlasHierarchyItem);
  mItem.Raw := '{"name":"Run"}';
  Reply('"result":[{"from":{"name":"Start","kind":6},"fromRanges":[],' +
    '"atlasConfidence":{"level":"inferred","reason":"interface"},' +
    '"atlasDispatch":{"kind":"interface","implementations":3}},{"from":7},5]');
  mChildren := SessionOf(FFake).HierarchyChildren(TAtlasHierarchyDirection.Incoming, mItem);
  Assert.AreEqual(1, Integer(Length(mChildren)));
  Assert.AreEqual('Start', mChildren[0].Name);
  Assert.AreEqual('interface', mChildren[0].Dispatch);
  Assert.AreEqual(3, mChildren[0].Implementations);
  Assert.IsTrue(mChildren[0].Confidence.Inferred, 'Sicherheit steht am Aufruf');
  Assert.Contains(Sent, '"method":"callHierarchy/incomingCalls"');
  Assert.Contains(Sent, '"item":{"name":"Run"}');
  Reply('"result":[{"name":"TKundeNeu","kind":5}]');
  mChildren := SessionOf(FFake).HierarchyChildren(TAtlasHierarchyDirection.Subtypes, mItem);
  Assert.AreEqual(1, Integer(Length(mChildren)));
  Assert.AreEqual('TKundeNeu', mChildren[0].Name);
  Assert.Contains(Sent, '"method":"typeHierarchy/subtypes"');
  Reply('"result":null');
  Assert.AreEqual(0, Integer(Length(SessionOf(FFake).HierarchyChildren(TAtlasHierarchyDirection.Outgoing, mItem))));
  Reply('"result":[]');
  mItem.Raw := 'kein JSON';
  Assert.AreEqual(0, Integer(Length(SessionOf(FFake).HierarchyChildren(TAtlasHierarchyDirection.Outgoing, mItem))));
  Assert.AreEqual('', Sent, 'ohne Element keine Anfrage');
end;

procedure TLspSessionRequestTests.DocumentDiagnosticsKeepFile;
var
  mReport: TLspDiagnosticReport;
begin
  Reply('"result":{"kind":"unchanged","resultId":"r2"}');
  mReport := SessionOf(FFake).DocumentDiagnostics(cFile, 'r1', 1000);
  Assert.AreEqual(cFile, mReport.FileName);
  Assert.AreEqual('r2', mReport.ResultId);
  Assert.IsTrue(mReport.Unchanged);
  Assert.Contains(Sent, '"previousResultId":"r1"');
  Reply('"result":null');
  mReport := SessionOf(FFake).DocumentDiagnostics(cFile, '', 1000);
  Assert.AreEqual(cFile, mReport.FileName);
  Assert.AreEqual('', mReport.ResultId, 'ohne Bericht nichts vom vorigen');
  Assert.IsFalse(mReport.Unchanged);
  Assert.DoesNotContain(Sent, 'previousResultId');
end;

procedure TLspSessionRequestTests.WorkspaceDiagnosticsSendKnownIds;
var
  mPrevious: TArray<TLspDiagnosticReport>;
  mReports: TArray<TLspDiagnosticReport>;
begin
  SetLength(mPrevious, 2);
  mPrevious[0].FileName := cFile;
  mPrevious[0].ResultId := 'r1';
  mPrevious[1].FileName := 'C:\P\B.pas';
  Reply('"result":{"items":[{"uri":"file:///c:/p/kunde.pas","kind":"full","resultId":"r5","items":[]},' +
    '{"uri":"","kind":"full"},7]}');
  mReports := SessionOf(FFake).WorkspaceDiagnostics(mPrevious, 1000);
  Assert.AreEqual(1, Integer(Length(mReports)), 'ohne Datei fällt weg');
  Assert.AreEqual('r5', mReports[0].ResultId);
  Assert.Contains(Sent, '"method":"workspace/diagnostic"');
  Assert.Contains(Sent, '"value":"r1"');
  Assert.DoesNotContain(Sent, 'B.pas', 'ohne resultId nicht mitgeschickt');
  Reply('"result":null');
  Assert.AreEqual(0, Integer(Length(SessionOf(FFake).WorkspaceDiagnostics(nil, 1000))));
  Assert.Contains(Sent, '"previousResultIds":[]');
end;

procedure TLspSessionRequestTests.ExecuteCommandAnswersNilOnError;
var
  mAnswer: TJSONValue;
begin
  Reply('"error":{"code":-32603,"message":"kaputt"}');
  Assert.IsNull(SessionOf(FFake).ExecuteCommand('atlas.version', 1000));
  Reply('"result":{"version":"2.6.0"}');
  mAnswer := SessionOf(FFake).ExecuteCommand('atlas.version', 1000);
  try
    Assert.AreEqual('2.6.0', mAnswer.GetValue<string>('version'));
  finally
    mAnswer.Free;
  end;
  Assert.Contains(Sent, '"command":"atlas.version","arguments":[]');
end;

procedure TLspSessionRequestTests.AtlasRequestsSendTheirParams;
begin
  Reply('"result":{}');
  SessionOf(FFake).CompilerSwitches(cFile, 3, 4, 1000).Free;
  Assert.Contains(Sent, '"method":"atlas/compilerSwitches"');
  Assert.Contains(Sent, '"textDocument":{"uri":"');
  Assert.Contains(Sent, '"position":{"line":3,"character":4}');
  SessionOf(FFake).DebugUnavailable(cFile, 7, 'mKunde', 1000).Free;
  Assert.Contains(Sent, '"method":"atlas/debugUnavailable"');
  Assert.Contains(Sent, '"position":{"line":7,"character":0},"name":"mKunde"');
  SessionOf(FFake).ExpressionCompletion(cFile, 7, 'FKunde.', 9, 1000).Free;
  Assert.Contains(Sent, '"method":"atlas/expressionCompletion"');
  Assert.Contains(Sent, '"position":{"line":7,"character":0},"expression":"FKunde.","character":9');
  SessionOf(FFake).Impact(cFile, 3, 4, 2);
  Assert.Contains(Sent, '"method":"atlas/impact"');
  Assert.Contains(Sent, '"depth":2');
  Reply('"result":{"base":"main","depth":2,"all":true,"reason":"Testprogramm geändert"}');
  Assert.IsTrue(SessionOf(FFake).AffectedTests(cFile, 'main').All);
  Assert.Contains(Sent, '"base":"main","includeUncommitted":true');
  SessionOf(FFake).AffectedTestsOf(TArray<string>.Create(cFile, 'C:\P\B.pas'));
  Assert.Contains(Sent, '"includeUncommitted":true,"sinceCommit":true');
  Assert.Contains(Sent, '"files":["');
  SessionOf(FFake).InlineValues(cFile, 10, 12, 11, 1000);
  Assert.Contains(Sent, '"method":"textDocument/inlineValue"');
  Assert.Contains(Sent, '"stoppedLocation":{"start":{"line":11,"character":0}');
  Assert.Contains(Sent, '"end":{"line":13,"character":0}');
end;

procedure TLspSessionRequestTests.FromSourceAndIdleProgress;
var
  mPercent: Integer;
begin
  Reply('"result":null');
  Assert.IsNull(TLspSession.From(nil));
  Assert.AreSame(SessionOf(FFake), TLspSession.From(
    function: TLspSession
    begin
      Result := SessionOf(FFake);
    end));
  Assert.AreEqual(0, SessionOf(FFake).RefreshCount);
  Assert.AreEqual('', SessionOf(FFake).ProgressText);
  Assert.AreEqual('', SessionOf(FFake).IndexingText);
  Assert.IsFalse(SessionOf(FFake).Indexing(mPercent));
  Assert.IsFalse(SessionOf(FFake).IndexingOf('index', mPercent));
end;

{ TLspSessionLockTests }

function OneDocument(const AFileName, AText: string): TArray<TLspOpenDocument>;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0].FileName := AFileName;
  Result[0].Text := AText;
end;

/// <summary>AThread, den der Test selbst freigibt.</summary>
function Kept(AThread: TThread): TThread;
begin
  Result := AThread;
  Result.FreeOnTerminate := False;
end;

procedure TLspSessionLockTests.OpenDocumentsAndReopenWaitForSync;
const
  cShortMs = 100;
var
  mClient: TLspClient;
  mSession: TLspSession;
  mDone: array[0..1] of TEvent;
  mThreads: array[0..1] of TThread;
  mFound: Integer;
  mEarly: Boolean;
  mIndex: Integer;
begin
  mFound := 0;
  mEarly := False;
  mClient := nil;
  mSession := nil;
  for mIndex := 0 to 1 do
  begin
    mDone[mIndex] := TEvent.Create(nil, True, False, '');
    mThreads[mIndex] := nil;
  end;
  try
    mClient := TLspClient.Create(
      procedure(const ABytes: TBytes)
      begin
        // Hier hält Sync die Sperre der Dokumente: Beide Threads dürfen erst danach fertig werden.
        mThreads[0].Start;
        mThreads[1].Start;
        mEarly := (mDone[0].WaitFor(cShortMs) = wrSignaled) or (mDone[1].WaitFor(cShortMs) = wrSignaled);
      end);
    mSession := TLspSession.Create(mClient);
    mThreads[0] := Kept(TThread.CreateAnonymousThread(
      procedure
      begin
        mFound := Length(mSession.OpenDocuments);
        mDone[0].SetEvent;
      end));
    mThreads[1] := Kept(TThread.CreateAnonymousThread(
      procedure
      begin
        mSession.Reopen(OneDocument('C:\P\A.pas', 'unit A;'));
        mDone[1].SetEvent;
      end));
    mSession.Sync('C:\P\A.pas', 'unit A;');
    for mIndex := 0 to 1 do
    begin
      mThreads[mIndex].WaitFor;
    end;
    Assert.IsFalse(mEarly, 'ohne Sperre gelesen');
    Assert.AreEqual(1, mFound);
  finally
    for mIndex := 0 to 1 do
    begin
      mThreads[mIndex].Free;
      mDone[mIndex].Free;
    end;
    mSession.Free;
    mClient.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspInitializeParamsTests);
  TDUnitX.RegisterTestFixture(TLspImpactResponseTests);
  TDUnitX.RegisterTestFixture(TLspSessionRequestTests);
  TDUnitX.RegisterTestFixture(TLspSessionLockTests);

end.
