unit Lsp.Adapters.InlayHints.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Adapters.InlayHints;

type
  [TestFixture]
  TLspInlayHintsTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    function Describe(const AHints: TArray<TInlayHint>): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ParameterNamesBeforeArguments;
    [Test]
    procedure InferredTypesOfInlineVariables;
    [Test]
    procedure EndMarkersBehindLongBlocks;
    /// <summary>#862: hinter ^C in Konstanten der Code, nicht in Ausdrücken; abschaltbar; data.controlChar.</summary>
    [Test]
    procedure ControlCharCodesBehindConstants;
    /// <summary>#686: „braucht kein Self“ hinter dem Kopf von Methoden ohne Self; aus in Default;
    /// data.methodWithoutSelf.
    /// </summary>
    [Test]
    procedure MethodMarkersBehindHeaders;
    [Test]
    procedure SettingsSwitchHintsOffAndSort;
    /// <summary>#620: jede Blockart mit Beschriftung und Blockanfang, mit Mindestlänge 1.</summary>
    [Test]
    procedure EndMarkersForEveryBlockKind;
    /// <summary>#620: Kommentar hinter dem end, kurze Blöcke und lange Bedingungen.</summary>
    [Test]
    procedure EndMarkersSkipCommentsAndShorten;
    /// <summary>#620: Blockanfang in data, Mindestlänge aus der Anfrage.</summary>
    [Test]
    procedure EndMarkersCarryBlockStartAndRequestMinLines;
    /// <summary>#453: for var X in …, Inline-Konstanten und generische Typen.</summary>
    [Test]
    procedure InferredTypesOfForInConstAndGenerics;
    /// <summary>Parameternamen aus derselben Überladung wie der Hover, nach den Argumenttypen gewählt, nicht aus der
    /// ersten mit genug Parametern.</summary>
    [Test]
    procedure ParameterNamesFollowResolvedOverload;
    /// <summary>Kommas in Typargumenten und in Rümpfen anonymer Methoden trennen keine Argumente (#4581).</summary>
    [Test]
    procedure TypeArgumentsAndAnonymousMethodsAreOneArgument;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.InferredTypes.TestSupport,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Configuration.Contract,
  Lsp.Internals.InlayHints.Settings;

const
  cHauptFile = 'C:\P\Haupt.pas';
  cWerkzeugFile = 'C:\P\Werkzeug.pas';

  cUnitWerkzeug =
    'unit Werkzeug;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TFarbe = (Rot, Gruen);'#10 +
    '  TFoo = class'#10 +
    '    constructor Create;'#10 +
    '  end;'#10 +
    'function Rechne(Wert: Integer; const Faktor: Double): Integer;'#10 +
    'implementation'#10 +
    'constructor TFoo.Create;'#10 +
    'begin'#10 +
    'end;'#10 +
    'function Rechne(Wert: Integer; const Faktor: Double): Integer;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

  cUnitHaupt =
    'unit Haupt;'#10 +                               // 0
    'interface'#10 +                                 // 1
    'uses Werkzeug;'#10 +                            // 2
    'implementation'#10 +                            // 3
    'procedure Arbeite(Wert: Integer);'#10 +         // 4
    'begin'#10 +                                     // 5
    '  Rechne(1, 2.5);'#10 +                         // 6
    '  Rechne(Wert, Wert);'#10 +                     // 7
    '  var A := 1;'#10 +                             // 8
    '  var B := ''Text'';'#10 +                      // 9
    '  var C := TFoo.Create;'#10 +                   // 10
    '  var D := Rechne(1, 2);'#10 +                  // 11
    '  var E: Integer := 3;'#10 +                    // 12
    '  var F := Rot;'#10 +                           // 13
    '  if Assigned(nil) then'#10 +                   // 14
    '  begin'#10 +                                   // 15
    '    A := 2;'#10 +                               // 16
    '  end;'#10 +                                    // 17
    'end;'#10 +                                      // 18
    'end.';

  cUnitBloecke =
    'unit Bloecke;'#10 +                                   // 0
    'interface'#10 +                                       // 1
    'type'#10 +                                            // 2
    '  TKunde = class'#10 +                                // 3
    '    procedure Speichern;'#10 +                        // 4
    '  end;'#10 +                                          // 5
    '  TPunkt = record'#10 +                               // 6
    '    X: Integer;'#10 +                                 // 7
    '  end;'#10 +                                          // 8
    'implementation'#10 +                                  // 9
    'procedure TKunde.Speichern;'#10 +                     // 10
    'var'#10 +                                             // 11
    '  I, Art, Betrag, Limit: Integer;'#10 +               // 12
    'begin'#10 +                                           // 13
    '  for I := 0 to 9 do'#10 +                            // 14
    '  begin'#10 +                                         // 15
    '  end;'#10 +                                          // 16
    '  while not Fertig do'#10 +                           // 17
    '  begin'#10 +                                         // 18
    '  end;'#10 +                                          // 19
    '  case Art of'#10 +                                   // 20
    '    1: ;'#10 +                                        // 21
    '  end;'#10 +                                          // 22
    '  if Betrag > Limit then'#10 +                        // 23
    '  begin'#10 +                                         // 24
    '  end;'#10 +                                          // 25
    '  try'#10 +                                           // 26
    '  finally'#10 +                                       // 27
    '  end;'#10 +                                          // 28
    '  try'#10 +                                           // 29
    '  except'#10 +                                        // 30
    '  end;'#10 +                                          // 31
    'end;'#10 +                                            // 32
    'end.';

  cUnitKommentar =
    'unit K;'#10 +                                         // 0
    'implementation'#10 +                                  // 1
    'procedure P;'#10 +                                    // 2
    'begin'#10 +                                           // 3
    '  if EineSehrLangeBedingungMitVielenZeichen and NochEineBedingung then'#10 + // 4
    '  begin'#10 +                                         // 5
    '  end;'#10 +                                          // 6
    '  while A do'#10 +                                    // 7
    '  begin'#10 +                                         // 8
    '  end; // Schleife'#10 +                              // 9
    'end;'#10 +                                            // 10
    'end.';

const
  cBerichtFile = 'C:\P\Bericht.pas';

  cUnitBericht =
    'unit Bericht;'#10 +                                                                           // 0
    'interface'#10 +                                                                               // 1
    'type'#10 +                                                                                    // 2
    '  TTexte = array of string;'#10 +                                                             // 3
    '  TBerichtModus = (rmDruck, rmVorschau);'#10 +                                                // 4
    '  TBericht = class'#10 +                                                                      // 5
    '    class procedure Ausgabe(Liste: TTexte; Titel: string; Kopien: Integer; aModus: TBerichtModus;' +  // 6
    ' Datei: string; Still: Boolean); overload;'#10 +
    '    class procedure Ausgabe(Liste: TTexte; aModus: TBerichtModus; Kopien: Integer;' +        // 7
    ' Titel, Datei: string; Still: Boolean); overload;'#10 +
    '  end;'#10 +                                                                                  // 8
    'implementation'#10 +                                                                          // 9
    'procedure Drucken(Liste: TTexte);'#10 +                                                       // 10
    'begin'#10 +                                                                                   // 11
    '  TBericht.Ausgabe(Liste, rmDruck, 2, '''', ''x.pdf'', True);'#10 +                           // 12
    'end;'#10 +                                                                                    // 13
    'end.';

function ReadFile(const AFileName: string; out AText: string): Boolean;
begin
  AText := cUnitWerkzeug;
  Result := SameText(AFileName, cWerkzeugFile);
end;

function WholeFile: TTextRange;
begin
  Result := TTextRange.Create(TTextPosition.Create(0, 0), TTextPosition.Create(100, 0));
end;

/// <summary>Endmarken mit Blockanfang: "Zeile:Spalte Text @Anfangszeile:Anfangsspalte|".</summary>
function DescribeEnds(const AHints: TArray<TInlayHint>): string;
var
  mHint: TInlayHint;
begin
  Result := '';
  for mHint in AHints do
  begin
    Result := Result + Format('%d:%d %s @%d:%d|', [mHint.Position.Line, mHint.Position.Character, mHint.Text,
      mHint.BlockStart.Line, mHint.BlockStart.Character]);
  end;
end;

/// <summary>Steht für die Anmeldung aus Editing: eine Marke am Ende von Zeile 11 (Kopf von TRechner.Doppelt).
/// </summary>
function MarkerAt11(AResolver: TNameResolver; ATree: TSyntaxTree; const ATreeText, AFileName: string;
  const ARange: TTextRange; const AReadText: TDocumentReadText): TArray<TTextPosition>;
begin
  Result := TArray<TTextPosition>.Create(TTextPosition.Create(11, 47));
end;

{ TLspInlayHintsTests }

function TLspInlayHintsTests.Describe(const AHints: TArray<TInlayHint>): string;
var
  mHint: TInlayHint;
begin
  Result := '';
  for mHint in AHints do
  begin
    Result := Result + Format('%d:%d %s|', [mHint.Position.Line, mHint.Position.Character, mHint.Text]);
  end;
end;

procedure TLspInlayHintsTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitWerkzeug, cWerkzeugFile, nil));
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TLspInlayHintsTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
end;

procedure TLspInlayHintsTests.ParameterNamesBeforeArguments;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(cUnitHaupt);
  try
    // Zeile 7: Wert heißt schon so, Faktor nicht. Zeile 11 ebenso; der Kopf in Zeile 4 bekommt keine.
    Assert.AreEqual('6:9 Wert:|6:12 Faktor:|7:15 Faktor:|11:18 Wert:|11:21 Faktor:|',
      Describe(TLspInlayHints.ParameterNames(TInlayHintSource.Create(FResolver, FIndex, mTree, cUnitHaupt, cHauptFile,
        ReadFile), WholeFile)));
  finally
    mTree.Free;
  end;
end;

procedure TLspInlayHintsTests.InferredTypesOfInlineVariables;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(cUnitHaupt);
  try
    Assert.AreEqual('8:7 : Integer|9:7 : string|10:7 : TFoo|11:7 : Integer|13:7 : TFarbe|',
      Describe(TLspInlayHints.InferredTypes(FResolver, mTree, cHauptFile, WholeFile)));
  finally
    mTree.Free;
  end;
end;

procedure TLspInlayHintsTests.EndMarkersBehindLongBlocks;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(cUnitHaupt);
  try
    // Reihenfolge der Knoten im Baum; Collect sortiert nach Position.
    Assert.AreEqual('18:4 // Arbeite|17:6 // if Assigned(nil)|',
      Describe(TLspInlayHints.EndMarkers(mTree, WholeFile, 4)));
    // Die Routine hat 15 Zeilen, der if-Block 4.
    Assert.AreEqual('18:4 // Arbeite|', Describe(TLspInlayHints.EndMarkers(mTree, WholeFile, 5)));
    Assert.AreEqual('', Describe(TLspInlayHints.EndMarkers(mTree, WholeFile, 20)));
  finally
    mTree.Free;
  end;
end;

procedure TLspInlayHintsTests.ControlCharCodesBehindConstants;
const
  cSource = 'unit C;'#10'interface'#10'const'#10'  CtrlC = ^C;'#10'  Esc = ^[;'#10'  Text = ''a''^M;'#10 +
    'implementation'#10'procedure P(Key: Char);'#10'begin'#10'  if Key = ^M then'#10'    Exit;'#10'end;'#10'end.';
var
  mTree: TSyntaxTree;
  mSettings: TInlayHintSettings;
  mJson: TJSONArray;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    Assert.AreEqual('3:12 #3|4:10 #27|', Describe(TLspInlayHints.ControlChars(mTree, cSource, WholeFile)));
    mSettings := TInlayHintSettings.Default;
    mSettings.ParameterNames := False;
    mSettings.InferredTypes := False;
    mSettings.EndMarkers := False;
    Assert.AreEqual('3:12 #3|4:10 #27|', Describe(TLspInlayHints.Collect(TInlayHintSource.Create(FResolver, FIndex,
      mTree, cSource, 'C.pas', nil), WholeFile, mSettings)));
    mSettings.ControlChars := False;
    Assert.AreEqual('', Describe(TLspInlayHints.Collect(TInlayHintSource.Create(FResolver, FIndex, mTree, cSource,
      'C.pas', nil), WholeFile, mSettings)));
    mJson := TLspInlayHints.ToJson(TLspInlayHints.ControlChars(mTree, cSource, WholeFile));
    try
      Assert.AreEqual(27, mJson.Items[1].GetValue<Integer>('data.controlChar.code'));
    finally
      mJson.Free;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TLspInlayHintsTests.MethodMarkersBehindHeaders;
const
  cSource = 'unit R;'#10'interface'#10'type'#10'  TRechner = class'#10'  private'#10'    FWert: Integer;'#10 +
    '  public'#10'    function Doppelt(A: Integer): Integer;'#10'    function Wert: Integer;'#10'  end;'#10 +
    'implementation'#10'function TRechner.Doppelt(A: Integer): Integer;'#10'begin'#10'  Result := A * 2;'#10 +
    'end;'#10'function TRechner.Wert: Integer;'#10'begin'#10'  Result := FWert;'#10'end;'#10'end.';
var
  mTree: TSyntaxTree;
  mSettings: TInlayHintSettings;
  mJson: TJSONArray;
  mSource: TInlayHintSource;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    mSettings := TInlayHintSettings.Default;
    mSettings.ParameterNames := False;
    mSettings.InferredTypes := False;
    mSettings.EndMarkers := False;
    mSettings.ControlChars := False;
    // Vorgabe ist an (refactoring.methodKindMarker); hier erst ohne.
    mSettings.MethodWithoutSelf := False;
    mSource := TInlayHintSource.Create(FResolver, FIndex, mTree, cSource, 'R.pas', nil);
    mSource.MethodMarkers := MarkerAt11;
    Assert.AreEqual('', Describe(TLspInlayHints.Collect(mSource, WholeFile, mSettings)));
    mSettings.MethodWithoutSelf := True;
    Assert.AreEqual('11:47 Self unused|', Describe(TLspInlayHints.Collect(mSource, WholeFile, mSettings)));
    // Ohne Anmeldung aus Editing keine Marken.
    Assert.AreEqual('', Describe(TLspInlayHints.Collect(TInlayHintSource.Create(FResolver, FIndex, mTree, cSource,
      'R.pas', nil), WholeFile, mSettings)));
    mJson := TLspInlayHints.ToJson(TLspInlayHints.MethodMarkerHints(mSource, WholeFile));
    try
      Assert.AreEqual(1, Integer(mJson.Count));
      Assert.IsTrue(mJson.Items[0].GetValue<Boolean>('data.methodWithoutSelf'));
    finally
      mJson.Free;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TLspInlayHintsTests.SettingsSwitchHintsOffAndSort;
var
  mTree: TSyntaxTree;
  mSettings: TInlayHintSettings;
  mHints: TArray<TInlayHint>;
begin
  mTree := TPascalParser.Parse(cUnitHaupt);
  try
    mSettings := TInlayHintSettings.Default;
    mSettings.ParameterNames := False;
    mSettings.EndMarkerMinLines := 5;
    mHints := TLspInlayHints.Collect(TInlayHintSource.Create(FResolver, FIndex, mTree, cUnitHaupt, cHauptFile,
      ReadFile), TTextRange.Create(TTextPosition.Create(9, 0), TTextPosition.Create(30, 0)), mSettings);
    Assert.AreEqual('9:7 : string|10:7 : TFoo|11:7 : Integer|13:7 : TFarbe|18:4 // Arbeite|', Describe(mHints));
  finally
    mTree.Free;
  end;
end;

procedure TLspInlayHintsTests.EndMarkersForEveryBlockKind;
var
  mTree: TSyntaxTree;
  mFound: string;
begin
  mTree := TPascalParser.Parse(cUnitBloecke);
  try
    mFound := DescribeEnds(TLspInlayHints.EndMarkers(mTree, WholeFile, 1));
    Assert.IsTrue(Pos('5:6 // TKunde @3:2|', mFound) > 0, mFound);
    Assert.IsTrue(Pos('8:6 // TPunkt @6:2|', mFound) > 0, mFound);
    Assert.IsTrue(Pos('32:4 // TKunde.Speichern @10:0|', mFound) > 0, mFound);
    Assert.IsTrue(Pos('16:6 // for I := 0 to 9 @14:2|', mFound) > 0, mFound);
    Assert.IsTrue(Pos('19:6 // while not Fertig @17:2|', mFound) > 0, mFound);
    Assert.IsTrue(Pos('22:6 // case Art @20:2|', mFound) > 0, mFound);
    Assert.IsTrue(Pos('25:6 // if Betrag > Limit @23:2|', mFound) > 0, mFound);
    Assert.IsTrue(Pos('28:6 // try (finally) @26:2|', mFound) > 0, mFound);
    Assert.IsTrue(Pos('31:6 // try (except) @29:2|', mFound) > 0, mFound);
  finally
    mTree.Free;
  end;
end;

procedure TLspInlayHintsTests.EndMarkersSkipCommentsAndShorten;
var
  mTree: TSyntaxTree;
  mFound: string;
begin
  mTree := TPascalParser.Parse(cUnitKommentar);
  try
    mFound := Describe(TLspInlayHints.EndMarkers(mTree, WholeFile, 1));
    // Nach 40 Zeichen gekürzt; hinter "end; // Schleife" keine Marke.
    Assert.IsTrue(Pos('6:6 // if EineSehrLangeBedingungMitVielenZeiche…|', mFound) > 0, mFound);
    Assert.AreEqual(0, Pos('// while', mFound), mFound);
    Assert.IsTrue(Pos('10:4 // P|', mFound) > 0, mFound);
    // Unter der Mindestlänge: nur die Routine (9 Zeilen).
    Assert.AreEqual('10:4 // P|', Describe(TLspInlayHints.EndMarkers(mTree, WholeFile, 4)));
  finally
    mTree.Free;
  end;
end;

procedure TLspInlayHintsTests.EndMarkersCarryBlockStartAndRequestMinLines;
var
  mStore: IDocumentStore;
  mHints: TLspInlayHints;
  mDispatcher: TJsonRpcDispatcher;
  mUri: string;

  function Labels(const AExtra: string): string;
  var
    mRequest, mResponse: TJSONObject;
    mItem: TJSONValue;
  begin
    mRequest := TJSONObject.ParseJSONValue('{"jsonrpc":"2.0","id":1,"method":"textDocument/inlayHint","params":' +
      '{"textDocument":{"uri":"' + mUri.Replace('\', '\\') + '"},"range":{"start":{"line":0,"character":0},' +
      '"end":{"line":40,"character":0}}' + AExtra + '}}') as TJSONObject;
    try
      mResponse := mDispatcher.DispatchMessage(mRequest);
    finally
      mRequest.Free;
    end;
    try
      Result := '';
      for mItem in mResponse.GetValue<TJSONArray>('result') do
      begin
        if TJSONObject(mItem).GetValue('data') <> nil then
        begin
          Result := Result + Format('%s @%d|', [TJSONObject(mItem).GetValue<string>('label'),
            TJSONObject(mItem).GetValue<Integer>('data.blockStart.line')]);
        end;
      end;
    finally
      mResponse.Free;
    end;
  end;

begin
  mStore := TDocumentStore.Create;
  mHints := nil;
  mDispatcher := nil;
  try
    mHints := TLspInlayHints.Create(mStore, nil, FIndex, ReadFile,
      function(const AUri: string): TServerSettings
      begin
        Result := SettingsOf('{"inlayHints": {"parameterNames": false, "inferredTypes": false}}');
      end);
    mDispatcher := TJsonRpcDispatcher.Create;
    mHints.Attach(mDispatcher);
    mUri := TDocumentUris.FromPath(cHauptFile);
    mStore.Open(mUri, 'delphi', 1, cUnitBloecke);
    // Vorgabe 20 Zeilen: nur die Routine (23 Zeilen).
    Assert.AreEqual('// TKunde.Speichern @10|', Labels(''));
    // Mindestlänge aus der Anfrage: auch die Klasse (3 Zeilen).
    Assert.IsTrue(Pos('// TKunde @3|', Labels(',"atlas":{"endMarkerMinLines":3}')) > 0);
  finally
    mDispatcher.Free;
    mHints.Free;
  end;
end;

procedure TLspInlayHintsTests.InferredTypesOfForInConstAndGenerics;
var
  mTree: TSyntaxTree;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitDaten, cDatenFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitQuelle, cQuelleFile, nil));
  mTree := TPascalParser.Parse(cUnitNutzer);
  try
    // Zeile 17 hat schon einen Typ.
    Assert.AreEqual('9:7 : TDaten|10:11 : Integer|12:11 : TDaten|14:11 : Char|16:9 : Integer|',
      Describe(TLspInlayHints.InferredTypes(FResolver, mTree, cNutzerFile, WholeFile)));
  finally
    mTree.Free;
  end;
end;

procedure TLspInlayHintsTests.ParameterNamesFollowResolvedOverload;
var
  mTree: TSyntaxTree;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitBericht, cBerichtFile, nil));
  mTree := TPascalParser.Parse(cUnitBericht);
  try
    // Wie der Hover die zweite Überladung: '' passt nicht zu aModus: TBerichtModus der ersten (Liste heißt schon so).
    Assert.AreEqual('12:26 aModus:|12:35 Kopien:|12:38 Titel:|12:42 Datei:|12:51 Still:|',
      Describe(TLspInlayHints.ParameterNames(TInlayHintSource.Create(FResolver, FIndex, mTree, cUnitBericht,
        cBerichtFile, ReadFile), WholeFile)));
  finally
    mTree.Free;
  end;
end;

procedure TLspInlayHintsTests.TypeArgumentsAndAnonymousMethodsAreOneArgument;
const
  cFile = 'C:\P\Typen.pas';
  cText =
    'unit Typen;'#10 +
    'interface'#10 +
    'procedure Nimm(Quelle: TObject; Anzahl: Integer);'#10 +
    'implementation'#10 +
    'procedure Arbeite;'#10 +
    'begin'#10 +
    '  Nimm(TDictionary<string, TArray<Integer>>.Create, 2);'#10 +            // 6
    '  Nimm(procedure var A, B: Integer; begin F(A, B); end, 3);'#10 +        // 7
    '  Nimm(A < B, C > 4);'#10 +                                              // 8
    'end;'#10 +
    'end.';
var
  mTree: TSyntaxTree;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cText, cFile, nil));
  mTree := TPascalParser.Parse(cText);
  try
    // Zeile 8 sind zwei Vergleiche, keine Typargumente.
    Assert.AreEqual('6:7 Quelle:|6:52 Anzahl:|7:7 Quelle:|7:56 Anzahl:|8:7 Quelle:|8:14 Anzahl:|',
      Describe(TLspInlayHints.ParameterNames(TInlayHintSource.Create(FResolver, FIndex, mTree, cText, cFile,
        ReadFile), WholeFile)));
  finally
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspInlayHintsTests);

end.
