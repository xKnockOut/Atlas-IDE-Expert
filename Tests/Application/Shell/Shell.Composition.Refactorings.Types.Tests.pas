unit Shell.Composition.Refactorings.Types.Tests;

// „Typ ändern“ (#2153) über die Befehle des Servers mit dem echten Datenfluss (Lsp.Adapters.DataFlow): Das Feld bekommt
// seinen Wert aus dem Parameter des Setters und gibt ihn an FKlein weiter; Vorbereitung und Änderung erreichen alle
// samt Rumpf, die Einstellung schaltet die Code-Aktion. Bleibt FKlein abgewählt, meldet die Prüfung mit den Regeln
// „Compiler vorab“ die Verengung (narrowing-assignment).

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Lsp.Adapters.Commands,
  Shell.Composition.Refactorings.Services,
  Shell.Composition.Refactorings,
  Atlas.Common.Semantics.Contract;

type
  [TestFixture]
  TShellTypeRefactoringsTests = class
  private
    FSettings: TRefactoringSettings;
    FDocuments: IDocumentStore;
    FCommands: TLspCommands;
    FRefactorings: TShellRefactorings;
    FIndex: ISymbolIndex;
    function SettingsFor(const AUri: string): TRefactoringSettings;
    function Run(const ACommand, AArguments: string): TJSONObject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ChangeTypeFollowsDataFlow;
    [Test]
    procedure ChangeTypeNeedsSetting;
    [Test]
    procedure ChangeTypeChecksUnchosen;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Semantics.References,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Tests.SourceText,
  Rules.Contract.CheckContext,
  Rules.Internals.Builtin,
  Editing.Internals.ChangeType.Protocol,
  Shell.Composition.Refactorings.TestSupport,
  Atlas.Common.Configuration.Contract;

const
  cUri = 'file:///tmp/Lager.pas';
  cLager =
    'unit Lager;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TLager = class'#10 +
    '  private'#10 +
    '    FBestand: Integer;'#10 +
    '    FKlein: Integer;'#10 +
    '  public'#10 +
    '    procedure Buchen(AMenge: Integer);'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TLager.Buchen(AMenge: Integer);'#10 +
    'begin'#10 +
    '  FBestand := AMenge;'#10 +
    '  FKlein := FBestand;'#10 +
    'end;'#10 +
    'end.'#10;

function PositionJson(const AMarker: string): string;
var
  mPosition: TTextPosition;
begin
  mPosition := TTestSource.PositionOf(cLager, AMarker);
  Result := Format('{"line": %d, "character": %d}', [mPosition.Line, mPosition.Character]);
end;

function FilesOf(const AFileName: string): TShellNamesFunc;
begin
  Result :=
    function: TArray<string>
    begin
      Result := TArray<string>.Create(AFileName);
    end;
end;

/// <summary>Liest nur AFileName (mit cLager).</summary>
function ReaderOf(const AFileName: string): TReferenceReadText;
begin
  Result :=
    function(const AName: string; out AText: string): Boolean
    begin
      AText := cLager;
      Result := SameText(AName, AFileName);
    end;
end;

/// <summary>Umfeld der Prüfregeln mit allen eingebauten Regeln und AIndex.</summary>
function RulesWith(const AIndex: ISymbolIndex): TRuleContextProvider;
begin
  Result :=
    function(const AUri: string; out AContext: TRuleCheckContext): Boolean
    begin
      AContext := Default(TRuleCheckContext);
      AContext.Rules := BuiltinRules;
      AContext.Settings := TServerSettings.Default;
      AContext.FileName := TDocumentUris.ToPath(AUri);
      AContext.RelativePath := ExtractFileName(AContext.FileName);
      AContext.Services.Index := AIndex;
      Result := True;
    end;
end;

/// <summary>Nummer des Kandidaten AName in der Antwort der Vorbereitung; -1 ohne.</summary>
function CandidateId(AAnswer: TJSONObject; const AName: string): Integer;
var
  mItem: TJSONValue;
begin
  Result := -1;
  for mItem in AAnswer.GetValue<TJSONArray>('candidates') do
  begin
    if mItem.GetValue<string>('name') = AName then
    begin
      Result := mItem.GetValue<Integer>('id');
    end;
  end;
end;

{ TShellTypeRefactoringsTests }

function TShellTypeRefactoringsTests.SettingsFor(const AUri: string): TRefactoringSettings;
begin
  Result := FSettings;
end;

function TShellTypeRefactoringsTests.Run(const ACommand, AArguments: string): TJSONObject;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  try
    Result := FCommands.Execute(ACommand, mArguments) as TJSONObject;
  finally
    mArguments.Free;
  end;
end;

procedure TShellTypeRefactoringsTests.Setup;
var
  mServices: TShellRefactoringServices;
  mFile: string;
begin
  FSettings := Default(TRefactoringSettings);
  FSettings.ChangeType := True;
  FDocuments := TDocumentStore.Create;
  FDocuments.Open(cUri, 'pascal', 1, cLager);
  mFile := TDocumentUris.ToPath(cUri);
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cLager, mFile, nil));
  mServices := NewRefactoringServices(FDocuments, SettingsFor);
  mServices.Index := FIndex;
  mServices.RuleContextFor := RulesWith(FIndex);
  mServices.ProjectFiles := FilesOf(mFile);
  mServices.ReadText := ReaderOf(mFile);
  FRefactorings := TShellRefactorings.Create(mServices);
  FCommands := TLspCommands.Create;
  FRefactorings.Register(FCommands);
end;

procedure TShellTypeRefactoringsTests.TearDown;
begin
  FreeAndNil(FCommands);
  FreeAndNil(FRefactorings);
  FDocuments := nil;
  FIndex := nil;
  FSettings := Default(TRefactoringSettings);
end;

procedure TShellTypeRefactoringsTests.ChangeTypeFollowsDataFlow;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(TChangeTypeProtocol.cPrepareCommand, '["' + cUri + '", ' + PositionJson('FBestand') + ']');
  try
    Assert.AreEqual(4, mAnswer.GetValue<TJSONArray>('candidates').Count, mAnswer.ToJSON);
  finally
    mAnswer.Free;
  end;
  mAnswer := Run(TChangeTypeProtocol.cApplyCommand, '["' + cUri + '", ' + PositionJson('FBestand') +
    ', {"newType": "Int64"}]');
  try
    Assert.AreEqual(4, mAnswer.GetValue<Integer>('declarations'), mAnswer.ToJSON);
    Assert.AreEqual(0, mAnswer.GetValue<TJSONArray>('issues').Count, mAnswer.ToJSON);
    Assert.AreEqual(1, mAnswer.GetValue<Integer>('files'));
  finally
    mAnswer.Free;
  end;
end;

procedure TShellTypeRefactoringsTests.ChangeTypeNeedsSetting;
var
  mRange: TTextRange;
  mActions: TArray<TJSONObject>;
  mItem: TJSONObject;
  mTitles: string;
begin
  mRange := TTextRange.Create(TTestSource.PositionOf(cLager, 'FBestand'), TTestSource.PositionOf(cLager, 'FBestand'));
  mActions := FRefactorings.Actions(cUri, mRange);
  mTitles := '';
  try
    for mItem in mActions do
    begin
      mTitles := mTitles + mItem.GetValue<string>('title') + '|';
    end;
  finally
    for mItem in mActions do
    begin
      mItem.Free;
    end;
  end;
  Assert.IsTrue(ContainsStr(mTitles, '(FBestand: Integer)'), mTitles);
  FSettings.ChangeType := False;
  mActions := FRefactorings.Actions(cUri, mRange);
  try
    Assert.AreEqual(0, Integer(Length(mActions)));
  finally
    for mItem in mActions do
    begin
      mItem.Free;
    end;
  end;
end;

procedure TShellTypeRefactoringsTests.ChangeTypeChecksUnchosen;
var
  mAnswer: TJSONObject;
  mKlein, mId: Integer;
  mMembers: string;
begin
  mAnswer := Run(TChangeTypeProtocol.cPrepareCommand, '["' + cUri + '", ' + PositionJson('FBestand') + ']');
  try
    mKlein := CandidateId(mAnswer, 'FKlein');
    Assert.IsTrue(mKlein >= 0, mAnswer.ToJSON);
    mMembers := '';
    for mId := 0 to mAnswer.GetValue<TJSONArray>('candidates').Count - 1 do
    begin
      if mId <> mKlein then
      begin
        mMembers := mMembers + IfThen(mMembers = '', '', ', ') + IntToStr(mId);
      end;
    end;
  finally
    mAnswer.Free;
  end;
  mAnswer := Run(TChangeTypeProtocol.cApplyCommand, '["' + cUri + '", ' + PositionJson('FBestand') +
    ', {"newType": "Int64", "members": [' + mMembers + ']}]');
  try
    Assert.AreEqual(3, mAnswer.GetValue<Integer>('declarations'), mAnswer.ToJSON);
    Assert.IsTrue(ContainsStr(mAnswer.GetValue<TJSONArray>('issues').ToJSON, 'narrowing-assignment'), mAnswer.ToJSON);
  finally
    mAnswer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellTypeRefactoringsTests);

end.
