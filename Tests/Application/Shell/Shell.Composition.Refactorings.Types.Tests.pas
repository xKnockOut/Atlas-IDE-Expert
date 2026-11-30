unit Shell.Composition.Refactorings.Types.Tests;

// „Typ ändern“ (#2153) über die Befehle des Servers mit dem echten Datenfluss (Lsp.DataFlow): Das Feld bekommt
// seinen Wert aus dem Parameter des Setters; Vorbereitung und Änderung erreichen ihn samt Rumpf, die Einstellung
// schaltet die Code-Aktion.

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Lsp.Commands,
  Shell.Composition.Refactorings.Services,
  Shell.Composition.Refactorings;

type
  [TestFixture]
  TShellTypeRefactoringsTests = class
  private
    FSettings: TRefactoringSettings;
    FDocuments: IDocumentStore;
    FCommands: TLspCommands;
    FRefactorings: TShellRefactorings;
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
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.References,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Tests.SourceText,
  Editing.ChangeType.Protocol,
  Shell.Composition.Refactorings.TestSupport;

const
  cUri = 'file:///tmp/Lager.pas';
  cLager =
    'unit Lager;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TLager = class'#10 +
    '  private'#10 +
    '    FBestand: Integer;'#10 +
    '  public'#10 +
    '    procedure Buchen(AMenge: Integer);'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TLager.Buchen(AMenge: Integer);'#10 +
    'begin'#10 +
    '  FBestand := AMenge;'#10 +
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
  mIndex: ISymbolIndex;
  mFile: string;
begin
  FSettings := Default(TRefactoringSettings);
  FSettings.ChangeType := True;
  FDocuments := TDocumentStore.Create;
  FDocuments.Open(cUri, 'pascal', 1, cLager);
  mFile := TDocumentUris.ToPath(cUri);
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cLager, mFile, nil));
  mServices := NewRefactoringServices(FDocuments, SettingsFor);
  mServices.Index := mIndex;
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
  FSettings := Default(TRefactoringSettings);
end;

procedure TShellTypeRefactoringsTests.ChangeTypeFollowsDataFlow;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(TChangeTypeProtocol.cPrepareCommand, '["' + cUri + '", ' + PositionJson('FBestand') + ']');
  try
    Assert.AreEqual(3, mAnswer.GetValue<TJSONArray>('candidates').Count, mAnswer.ToJSON);
  finally
    mAnswer.Free;
  end;
  mAnswer := Run(TChangeTypeProtocol.cApplyCommand, '["' + cUri + '", ' + PositionJson('FBestand') +
    ', {"newType": "Int64"}]');
  try
    Assert.AreEqual(3, mAnswer.GetValue<Integer>('declarations'), mAnswer.ToJSON);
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

initialization
  TDUnitX.RegisterTestFixture(TShellTypeRefactoringsTests);

end.
