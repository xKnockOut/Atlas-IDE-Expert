unit Lsp.Providers.MissingUnitActions.Tests;

// Code-Aktionen „Unit nicht gefunden“ (#550) über den Contract: Schalter refactoring.missingUnit, Meldungen und Suche
// zur Datei der Anfrage. Die Aktionen selbst prüft Lsp.Internals.MissingUnit.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Projects.MissingUnit,
  Atlas.Common.Semantics.Contract,
  Lsp.Contract.Editor;

type
  [TestFixture]
  TLspMissingUnitActionsTests = class
  private
    FEnabled: Boolean;
    FMessages: TArray<TCompilerMessage>;
    FAsked: string;
    FActions: ILspExtraActions;
    function SettingsFor(const AUri: string): TRefactoringSettings;
    function MessagesFor(const AFileName: string): TArray<TCompilerMessage>;
    /// <summary>Merkt sich Datei und Unit in FAsked; kein Projekt.</summary>
    function SetupFor(const AFileName, AUnitName: string; out ASetup: TMissingUnitSetup): Boolean;
    /// <summary>Fragt die Aktionen der Zeilen 0 bis 9 ab und gibt sie frei.</summary>
    procedure Ask;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Gesucht wird die Unit der Meldung für die Datei der Anfrage.</summary>
    [Test]
    procedure SearchesUnitOfMessage;
    [Test]
    procedure SwitchedOffAsksNothing;
    [Test]
    procedure NoMessagesNoActions;
  end;

implementation

uses
  System.JSON,
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Lsp.Providers.MissingUnitActions;

const
  cUri = 'file:///C:/Projekt/Kasse.pas';

{ TLspMissingUnitActionsTests }

function TLspMissingUnitActionsTests.SettingsFor(const AUri: string): TRefactoringSettings;
begin
  Result := Default(TRefactoringSettings);
  Result.MissingUnit := FEnabled;
end;

function TLspMissingUnitActionsTests.MessagesFor(const AFileName: string): TArray<TCompilerMessage>;
begin
  Result := FMessages;
end;

function TLspMissingUnitActionsTests.SetupFor(const AFileName, AUnitName: string;
  out ASetup: TMissingUnitSetup): Boolean;
begin
  FAsked := ExtractFileName(AFileName) + ' ' + AUnitName;
  ASetup := Default(TMissingUnitSetup);
  Result := False;
end;

procedure TLspMissingUnitActionsTests.Ask;
var
  mAction: TJSONObject;
begin
  for mAction in FActions.Actions(cUri, TTextRange.Create(0, 0, 9, 0)) do
  begin
    mAction.Free;
  end;
end;

procedure TLspMissingUnitActionsTests.Setup;
begin
  FEnabled := True;
  FAsked := '';
  FMessages := nil;
  SetLength(FMessages, 1);
  FMessages[0] := Default(TCompilerMessage);
  FMessages[0].FileName := TDocumentUris.ToPath(cUri);
  FMessages[0].Line := 3;
  FMessages[0].Column := 2;
  FMessages[0].Severity := TCompilerSeverity.Fatal;
  FMessages[0].Code := 'F2613';
  FMessages[0].Text := 'Unit ''Lager'' not found.';
  FActions := TLspMissingUnitActions.Create(SettingsFor, MessagesFor, SetupFor);
end;

procedure TLspMissingUnitActionsTests.TearDown;
begin
  FActions := nil;
  FMessages := nil;
  FAsked := '';
end;

procedure TLspMissingUnitActionsTests.SearchesUnitOfMessage;
begin
  Ask;
  Assert.AreEqual('Kasse.pas Lager', FAsked);
end;

procedure TLspMissingUnitActionsTests.SwitchedOffAsksNothing;
begin
  FEnabled := False;
  Ask;
  Assert.AreEqual('', FAsked);
end;

procedure TLspMissingUnitActionsTests.NoMessagesNoActions;
begin
  FMessages := nil;
  Ask;
  Assert.AreEqual('', FAsked);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspMissingUnitActionsTests);

end.
