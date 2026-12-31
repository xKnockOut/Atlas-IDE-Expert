unit Editing.Internals.CommandParts.Source.Tests;

// Befehle beim Bearbeiten, wie sie nach der Anmeldung laufen: Umschließung entfernen, Umfeld der Code-Vorlagen,
// Einfügen mit uses-Ergänzung und Nachziehen nach dem Umbenennen einer Unit. Die Regeln selbst prüfen die Tests der
// Features (Editing.Internals.Unwrap, Editing.Internals.SmartPaste, …).

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.ShellPartBench;

type
  [TestFixture]
  TEditingSourceCommandsTests = class
  private
    FBench: TShellPartBench;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UnwrapUsesEditorIndent;
    [Test]
    procedure TemplateContextNamesPlace;
    /// <summary>Ohne gewählte Units nennt der Befehl die fehlenden, mit ihnen den Edit.</summary>
    [Test]
    procedure PasteAddsChosenUnits;
    [Test]
    procedure RenamedUnitIsFollowed;
    [Test]
    procedure RenameFollowUpIsOffByDefault;
    [Test]
    procedure MissingArgumentsAreErrors;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Semantics.Contract,
  Editing.Internals.CommandParts.Source,
  Editing.Internals.SmartPaste.Protocol,
  Editing.Internals.TemplateContext.Protocol,
  Editing.Internals.UnitRename.Protocol,
  Editing.Internals.Unwrap.Protocol;

const
  cKasseFile = 'C:\P\Kasse.pas';
  cLagerFile = 'C:\P\Lager.pas';
  cNewFile = 'C:\P\Bestand.pas';
  cNestedFile = 'C:\P\Stufen.pas';
  // Zeilen ab 0.
  cKasseText =
    'unit Kasse;'#10 +                                         // 0
    'interface'#10 +
    'uses'#10 +
    '  Lager;'#10 +
    'type'#10 +
    '  TKasse = class'#10 +                                    // 5
    '    FData: TJSONObject;'#10 +
    '    procedure Buche(AWert: Integer);'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TKasse.Buche(AWert: Integer);'#10 +             // 10
    'begin'#10 +
    '  if AWert > 0 then'#10 +
    '  begin'#10 +
    '    AWert := 1;'#10 +
    '  end;'#10 +                                              // 15
    'end;'#10 +
    'end.'#10;
  // Zeile 7 ist die einzige Anweisung unter Zeile 6; ihr Rumpf rückt nach der Einrückungsbreite ein.
  cNestedText =
    'unit Stufen;'#10'interface'#10'implementation'#10'procedure Buche(AWert: Integer);'#10 +  // 0 bis 3
    'begin'#10 +
    #10 +                                                      // 5
    '  if AWert > 0 then'#10 +
    '    if AWert < 9 then'#10 +
    '      AWert := 1;'#10 +
    'end;'#10 +
    'end.'#10;                                                 // 10
  cLagerText = 'unit Lager;'#10'interface'#10'implementation'#10'end.'#10;

/// <summary>uses-Umfeld, das nur TJSONObject kennt.</summary>
function JsonContext: TUsesContext;
begin
  Result := Default(TUsesContext);
  Result.Declaring :=
    function(const AName: string): TArray<string>
    begin
      Result := nil;
      if SameText(AName, 'TJSONObject') then
      begin
        Result := ['System.JSON'];
      end;
    end;
end;

/// <summary>Argumente des Befehls nach dem Umbenennen von Lager.pas in Bestand.pas.</summary>
function RenameArguments: string;
begin
  Result := Format('%s,%s,[%s]', [TShellPartBench.Uri(cLagerFile), TShellPartBench.Uri(cNewFile),
    TShellPartBench.Uri(cKasseFile)]);
end;

{ TEditingSourceCommandsTests }

procedure TEditingSourceCommandsTests.Setup;
begin
  FBench := TShellPartBench.Create;
  FBench.OpenUnit(cKasseFile, cKasseText);
  FBench.AddUnit(cLagerFile, cLagerText);
  FBench.OpenUnit(cNestedFile, cNestedText);
  FBench.UsesContext := JsonContext;
  FBench.Use(TEditingSourceCommands.Create(FBench.EditingServices));
end;

procedure TEditingSourceCommandsTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TEditingSourceCommandsTests.UnwrapUsesEditorIndent;
var
  mInside: string;
begin
  mInside := TShellPartBench.At(cNestedFile, TTextPosition.Create(7, 4));
  Assert.Contains(FBench.Answer(TUnwrapProtocol.cCommand, mInside), '"newText":"    AWert := 1;', 'Vorgabe 2');
  Assert.Contains(FBench.Answer(TUnwrapProtocol.cCommand, mInside + ',4'), '"newText":"      AWert := 1;');
  Assert.AreEqual('{"candidates":[]}', FBench.Answer(TUnwrapProtocol.cCommand,
    TShellPartBench.At(cKasseFile, TTextPosition.Create(0, 0))));
end;

procedure TEditingSourceCommandsTests.TemplateContextNamesPlace;
var
  mAnswer: string;
begin
  mAnswer := FBench.Answer(TTemplateContextProtocol.cCommand,
    TShellPartBench.At(cKasseFile, TTextPosition.Create(14, 4)));
  Assert.Contains(mAnswer, '"unitName":"Kasse","className":"TKasse","methodName":"Buche"');
  Assert.Contains(mAnswer, '"prefixes":{"local":"m","field":"F","parameter":"A","constant":"c"}');
end;

procedure TEditingSourceCommandsTests.PasteAddsChosenUnits;
var
  mRange: string;
begin
  mRange := TShellPartBench.Uri(cKasseFile) + ',{"start":{"line":6,"character":0},"end":{"line":7,"character":0}}';
  Assert.AreEqual('{"units":["System.JSON"],"choices":[],"interface":true}',
    FBench.Answer(TSmartPasteProtocol.cCommand, mRange));
  // Lager steht schon in uses, nur System.JSON kommt dazu.
  Assert.Contains(FBench.Answer(TSmartPasteProtocol.cCommand, mRange + ',["Lager","System.JSON"]'),
    '"added":["System.JSON"]');
end;

procedure TEditingSourceCommandsTests.RenamedUnitIsFollowed;
var
  mSettings: TRefactoringSettings;
  mAnswer: string;
begin
  mSettings := FBench.Settings;
  mSettings.UnitRenameFollowUp := True;
  FBench.Settings := mSettings;
  mAnswer := FBench.Answer(TUnitRenameProtocol.cCommand, RenameArguments);
  Assert.Contains(mAnswer, '"enabled":true,"old":"Lager","new":"Bestand","count":1');
  Assert.Contains(mAnswer, '"newText":"Bestand"');
end;

procedure TEditingSourceCommandsTests.RenameFollowUpIsOffByDefault;
begin
  Assert.AreEqual('{"enabled":false}', FBench.Answer(TUnitRenameProtocol.cCommand, RenameArguments));
end;

procedure TEditingSourceCommandsTests.MissingArgumentsAreErrors;
var
  mCommand, mInvalid: string;
begin
  mInvalid := TShellPartBench.ErrorText(TJsonRpcErrorCode.cInvalidParams);
  for mCommand in TArray<string>.Create(TUnwrapProtocol.cCommand, TTemplateContextProtocol.cCommand,
    TSmartPasteProtocol.cCommand, TUnitRenameProtocol.cCommand) do
  begin
    Assert.AreEqual(mInvalid, FBench.Answer(mCommand, TShellPartBench.Uri(cKasseFile)), mCommand);
  end;
  Assert.AreEqual(mInvalid, FBench.Answer(TSmartPasteProtocol.cCommand, TShellPartBench.Uri(cKasseFile) + ',7'),
    'Bereich als Zahl');
  Assert.AreEqual(TShellPartBench.ErrorText(TJsonRpcErrorCode.cRequestFailed),
    FBench.Answer(TUnwrapProtocol.cCommand, TShellPartBench.At(cLagerFile, TTextPosition.Create(0, 0))),
    'nicht geöffnet');
end;

initialization
  TDUnitX.RegisterTestFixture(TEditingSourceCommandsTests);

end.
