unit Editing.Internals.OutToResult.Protocol.Tests;

// Tests für „out-Parameter zum Rückgabewert machen“ und zurück über das Protokoll (#2152): beide Richtungen über
// zwei Units, Überschreibung mit inherited, Aufrufe über Feld, Array-Element und Property, Inline-Variable nach
// refactoring.inlineVar, gesperrte Fälle mit Grund und Abbrüche.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TOutToResultProtocolTests = class
  private
    FIndex: ISymbolIndex;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ActionCarriesClientCommand;
    [Test]
    procedure BlockedCasesCarryReason;
    [Test]
    procedure OutBecomesResultAcrossUnits;
    [Test]
    procedure CallerVariableBecomesInlineVariable;
    [Test]
    procedure WithoutInlineVarTheDeclarationStays;
    [Test]
    procedure OverrideAndInheritedFollow;
    [Test]
    procedure ReadBeforeWriteWarns;
    [Test]
    procedure NestedRoutineUseIsRefused;
    [Test]
    procedure ResultBecomesOutParameter;
    [Test]
    procedure ResultToOutUsesTemporaries;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.NameResolver,
  Editing.Internals.OutToResult.Protocol,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.TestSupport,
  Lsp.Edits.TestSupport;

const
  cKundenFile = 'C:\P\Kunden.pas';
  cAufruferFile = 'C:\P\Aufrufer.pas';

  cKunden =
    'unit Kunden;'#10 +                                                        // 0
    'interface'#10 +                                                           // 1
    'type'#10 +                                                                // 2
    '  TKundenDb = class'#10 +                                                 // 3
    '  public'#10 +                                                            // 4
    '    procedure LeseName(AId: Integer; out AName: string); virtual;'#10 +   // 5
    '    procedure Zwei(out A: string; out B: string);'#10 +                   // 6
    '    procedure Merke(var AText: string);'#10 +                             // 7
    '    function Anzahl(AId: Integer): Integer;'#10 +                         // 8
    '    function Suche(const S: string; out APos: Integer): Boolean;'#10 +    // 9
    '    procedure Pruefe(out AOk: Boolean);'#10 +                             // 10
    '    procedure Tief(out AWert: Integer);'#10 +                             // 11
    '  end;'#10 +                                                              // 12
    '  TKundenDbNeu = class(TKundenDb)'#10 +                                   // 13
    '  public'#10 +                                                            // 14
    '    procedure LeseName(AId: Integer; out AName: string); override;'#10 +  // 15
    '  end;'#10 +                                                              // 16
    'implementation'#10 +                                                      // 17
    'procedure TKundenDb.LeseName(AId: Integer; out AName: string);'#10 +      // 18
    'begin'#10 +                                                               // 19
    '  AName := IntToStr(AId);'#10 +                                           // 20
    'end;'#10 +                                                                // 21
    'procedure TKundenDb.Zwei(out A: string; out B: string);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TKundenDb.Merke(var AText: string);'#10 +
    'begin'#10 +
    'end;'#10 +
    'function TKundenDb.Anzahl(AId: Integer): Integer;'#10 +                   // 28
    'begin'#10 +
    '  Result := 1;'#10 +
    '  if AId < 0 then'#10 +
    '    Exit(0);'#10 +
    'end;'#10 +
    'function TKundenDb.Suche(const S: string; out APos: Integer): Boolean;'#10 +
    'begin'#10 +
    '  APos := 0;'#10 +
    '  Result := False;'#10 +
    'end;'#10 +
    'procedure TKundenDb.Pruefe(out AOk: Boolean);'#10 +                       // 39
    'begin'#10 +
    '  if AOk then'#10 +
    '    Exit;'#10 +
    '  AOk := True;'#10 +
    'end;'#10 +
    'procedure TKundenDb.Tief(out AWert: Integer);'#10 +                       // 45
    '  procedure Setze;'#10 +
    '  begin'#10 +
    '    AWert := 1;'#10 +
    '  end;'#10 +
    'begin'#10 +
    '  Setze;'#10 +
    'end;'#10 +
    'procedure TKundenDbNeu.LeseName(AId: Integer; out AName: string);'#10 +   // 53
    'begin'#10 +
    '  inherited LeseName(AId, AName);'#10 +
    '  AName := AName + ''!'';'#10 +
    'end;'#10 +
    'end.'#10;

  cAufrufer =
    'unit Aufrufer;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'uses Kunden;'#10 +
    'type'#10 +
    '  TAnzeige = class'#10 +
    '    FNamen: array[0..1] of string;'#10 +
    '    FText: string;'#10 +
    '    Tag: Integer;'#10 +
    '    procedure Zeige(Db: TKundenDb);'#10 +
    '  end;'#10 +
    'procedure TAnzeige.Zeige(Db: TKundenDb);'#10 +
    'var'#10 +
    '  mName: string;'#10 +
    '  mZahl: Integer;'#10 +
    'begin'#10 +
    '  Db.LeseName(1, mName);'#10 +
    '  FText := mName;'#10 +
    '  Db.LeseName(2, FNamen[0]);'#10 +
    '  Db.LeseName(3, Self.FText);'#10 +
    '  mZahl := Db.Anzahl(1);'#10 +
    '  if Db.Anzahl(2) > mZahl then'#10 +
    '    FText := '''';'#10 +
    '  Db.Anzahl(4);'#10 +
    'end;'#10 +
    'end.'#10;

function ReadFile(const AFileName: string; out AText: string): Boolean;
begin
  Result := True;
  if SameText(AFileName, cAufruferFile) then
  begin
    AText := cAufrufer;
  end
  else if SameText(AFileName, cKundenFile) then
  begin
    AText := cKunden;
  end
  else
  begin
    Result := False;
  end;
end;

{ TOutToResultProtocolTests }

procedure TOutToResultProtocolTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cKunden, cKundenFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cAufrufer, cAufruferFile, nil));
end;

procedure TOutToResultProtocolTests.TearDown;
begin
  FIndex := nil;
end;

function ActionsAt(ALine, ACharacter: Integer): TArray<TJSONObject>;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(cKunden);
  try
    Result := TOutToResultProtocol.Actions(mTree, cKunden, TDocumentUris.FromPath(cKundenFile),
      TTextPosition.Create(ALine, ACharacter));
  finally
    mTree.Free;
  end;
end;

function ExecuteAt(const AIndex: ISymbolIndex; ALine, ACharacter: Integer; AInlineVar: Boolean): TJSONObject;
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mContext: TOutToResultContext;
begin
  mContext := Default(TOutToResultContext);
  mContext.Index := AIndex;
  mContext.Files := [cKundenFile, cAufruferFile];
  mContext.ReadText := ReadFile;
  mContext.InlineVar := AInlineVar;
  mTree := TSyntaxTreeCache.Parse(cKunden);
  mResolver := TNameResolver.Create(AIndex);
  try
    Result := TOutToResultProtocol.Execute(mResolver, mTree, cKundenFile, cKunden, TTextPosition.Create(ALine,
      ACharacter), mContext);
  finally
    mResolver.Free;
    mTree.Free;
  end;
end;

function Reason(const AActions: TArray<TJSONObject>): string;
begin
  Result := '';
  if (Length(AActions) = 1) and (AActions[0].GetValue('disabled') <> nil) then
  begin
    Result := AActions[0].GetValue<string>('disabled.reason');
  end;
end;

procedure TOutToResultProtocolTests.ActionCarriesClientCommand;
var
  mActions: TArray<TJSONObject>;
  mArguments: TJSONArray;
begin
  mActions := ActionsAt(5, 20);
  try
    Assert.AreEqual(1, Integer(Length(mActions)));
    Assert.AreEqual('out-Parameter AName zum Rückgabewert machen', mActions[0].GetValue<string>('title'));
    Assert.AreEqual(TOutToResultProtocol.cKind, mActions[0].GetValue<string>('kind'));
    Assert.AreEqual(TOutToResultProtocol.cClientCommand, mActions[0].GetValue<string>('command.command'));
    mArguments := mActions[0].GetValue<TJSONArray>('command.arguments');
    Assert.AreEqual(2, Integer(mArguments.Count));
    Assert.AreEqual(TDocumentUris.FromPath(cKundenFile), mArguments.Items[0].Value);
    Assert.AreEqual(5, mArguments.Items[1].GetValue<Integer>('line'));
  finally
    TJsonRpcTestSupport.FreeAll(mActions);
  end;
  mActions := ActionsAt(8, 15);
  try
    Assert.AreEqual('Rückgabewert zum out-Parameter machen', mActions[0].GetValue<string>('title'));
  finally
    TJsonRpcTestSupport.FreeAll(mActions);
  end;
end;

procedure TOutToResultProtocolTests.BlockedCasesCarryReason;
var
  mActions: TArray<TJSONObject>;
begin
  mActions := ActionsAt(6, 16);
  try
    Assert.AreEqual('Mehrere out-Parameter: erst Parameterobjekt einführen', Reason(mActions));
  finally
    TJsonRpcTestSupport.FreeAll(mActions);
  end;
  // Auf dem var-Parameter: Hinweis; auf dem Namen ohne out-Parameter: nichts.
  mActions := ActionsAt(7, 25);
  try
    Assert.AreEqual('var-Parameter (liest den alten Wert) statt out', Reason(mActions));
  finally
    TJsonRpcTestSupport.FreeAll(mActions);
  end;
  Assert.AreEqual(0, Integer(Length(ActionsAt(7, 16))));
  // out-Parameter einer Funktion.
  mActions := ActionsAt(9, 41);
  try
    Assert.AreEqual('Hat schon einen Rückgabewert', Reason(mActions));
  finally
    TJsonRpcTestSupport.FreeAll(mActions);
  end;
end;

function Changed(AAnswer: TJSONObject; const AFileName, AText: string): string;
begin
  Result := ApplyWorkspaceEdit(AAnswer, AFileName, AText);
end;

procedure TOutToResultProtocolTests.OutBecomesResultAcrossUnits;
var
  mAnswer: TJSONObject;
  mKunden, mAufrufer: string;
begin
  mAnswer := ExecuteAt(FIndex, 5, 20, False);
  try
    mKunden := Changed(mAnswer, cKundenFile, cKunden);
    mAufrufer := Changed(mAnswer, cAufruferFile, cAufrufer);
    Assert.Contains(mKunden, '    function LeseName(AId: Integer): string; virtual;'#10, mKunden);
    Assert.Contains(mKunden, 'function TKundenDb.LeseName(AId: Integer): string;'#10'begin'#10 +
      '  Result := IntToStr(AId);', mKunden);
    Assert.Contains(mAufrufer, '  mName := Db.LeseName(1);'#10, mAufrufer);
    Assert.Contains(mAufrufer, '  FNamen[0] := Db.LeseName(2);'#10, mAufrufer);
    Assert.Contains(mAufrufer, '  Self.FText := Db.LeseName(3);'#10, mAufrufer);
    Assert.AreEqual(4, mAnswer.GetValue<Integer>('calls'), mAnswer.ToJSON);
    Assert.AreEqual(2, mAnswer.GetValue<Integer>('files'), mAnswer.ToJSON);
    Assert.IsTrue(Pos('"needsConfirmation":true', mAnswer.ToJSON) > 0, mAnswer.ToJSON);
  finally
    mAnswer.Free;
  end;
end;

procedure TOutToResultProtocolTests.CallerVariableBecomesInlineVariable;
var
  mAnswer: TJSONObject;
  mAufrufer: string;
begin
  mAnswer := ExecuteAt(FIndex, 5, 20, True);
  try
    mAufrufer := Changed(mAnswer, cAufruferFile, cAufrufer);
    Assert.Contains(mAufrufer, '  var mName: string := Db.LeseName(1);'#10, mAufrufer);
    Assert.IsFalse(Pos('  mName: string;'#10, mAufrufer) > 0, mAufrufer);
    Assert.Contains(mAufrufer, 'var'#10'  mZahl: Integer;'#10, mAufrufer);
  finally
    mAnswer.Free;
  end;
end;

procedure TOutToResultProtocolTests.WithoutInlineVarTheDeclarationStays;
var
  mAnswer: TJSONObject;
  mAufrufer: string;
begin
  mAnswer := ExecuteAt(FIndex, 5, 20, False);
  try
    mAufrufer := Changed(mAnswer, cAufruferFile, cAufrufer);
    Assert.Contains(mAufrufer, 'var'#10'  mName: string;'#10'  mZahl: Integer;'#10, mAufrufer);
  finally
    mAnswer.Free;
  end;
end;

procedure TOutToResultProtocolTests.OverrideAndInheritedFollow;
var
  mAnswer: TJSONObject;
  mKunden: string;
begin
  mAnswer := ExecuteAt(FIndex, 18, 22, False);
  try
    mKunden := Changed(mAnswer, cKundenFile, cKunden);
    Assert.Contains(mKunden, '    function LeseName(AId: Integer): string; override;'#10, mKunden);
    Assert.Contains(mKunden, 'function TKundenDbNeu.LeseName(AId: Integer): string;'#10'begin'#10 +
      '  Result := inherited LeseName(AId);'#10'  Result := Result + ''!'';'#10, mKunden);
  finally
    mAnswer.Free;
  end;
end;

procedure TOutToResultProtocolTests.ReadBeforeWriteWarns;
var
  mAnswer: TJSONObject;
  mWarnings: TArray<string>;
begin
  mAnswer := ExecuteAt(FIndex, 10, 16, False);
  try
    mWarnings := TJsonRead.Strings(mAnswer, 'warnings');
    Assert.AreEqual(1, Integer(Length(mWarnings)), mAnswer.ToJSON);
    Assert.Contains(mWarnings[0], 'AOk wird gelesen, bevor es zugewiesen ist');
    Assert.Contains(Changed(mAnswer, cKundenFile, cKunden), '  if Result then'#10'    Exit;'#10 +
      '  Result := True;');
  finally
    mAnswer.Free;
  end;
end;

procedure TOutToResultProtocolTests.NestedRoutineUseIsRefused;
var
  mIndex: ISymbolIndex;
begin
  mIndex := FIndex;
  Assert.WillRaiseWithMessage(
    procedure
    begin
      ExecuteAt(mIndex, 11, 16, False).Free;
    end, EJsonRpcError, 'Umbau geht nicht: Kunden.pas, Zeile 46: Eine verschachtelte Routine verwendet AWert');
end;

procedure TOutToResultProtocolTests.ResultBecomesOutParameter;
var
  mAnswer: TJSONObject;
  mKunden, mAufrufer: string;
begin
  mAnswer := ExecuteAt(FIndex, 8, 15, True);
  try
    mKunden := Changed(mAnswer, cKundenFile, cKunden);
    mAufrufer := Changed(mAnswer, cAufruferFile, cAufrufer);
    Assert.Contains(mKunden, '    procedure Anzahl(AId: Integer; out AResult: Integer);'#10, mKunden);
    Assert.Contains(mKunden, 'procedure TKundenDb.Anzahl(AId: Integer; out AResult: Integer);'#10'begin'#10 +
      '  AResult := 1;'#10'  if AId < 0 then'#10'    begin AResult := 0; Exit; end;'#10, mKunden);
    Assert.Contains(mAufrufer, '  Db.Anzahl(1, mZahl);'#10, mAufrufer);
  finally
    mAnswer.Free;
  end;
end;

procedure TOutToResultProtocolTests.ResultToOutUsesTemporaries;
var
  mAnswer: TJSONObject;
  mAufrufer: string;
begin
  mAnswer := ExecuteAt(FIndex, 8, 15, True);
  try
    mAufrufer := Changed(mAnswer, cAufruferFile, cAufrufer);
    Assert.Contains(mAufrufer, '  var mAnzahl: Integer;'#10'  Db.Anzahl(2, mAnzahl);'#10 +
      '  if mAnzahl > mZahl then'#10, mAufrufer);
    // Das verworfene Ergebnis bekommt eine eigene Hilfsvariable; als einzige Anweisung des if ginge es nicht.
    Assert.Contains(mAufrufer, '  var mAnzahl2: Integer;'#10'  Db.Anzahl(4, mAnzahl2);'#10, mAufrufer);
  finally
    mAnswer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TOutToResultProtocolTests);

end.
