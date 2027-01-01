unit Atlas.IDE.Debugger.Debug.Hosting.AccessViolationView.Tests;

// Zugriffsverletzung erklären (#865), Texte: Ergebniszeile, Feld und Versatz, geprüfte Glieder mit ✓/✗,
// Knöpfe, kopierter Text und Zeilen für die Meldungen. Modul der Fehleradresse (#1820).

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.AccessChains,
  Atlas.IDE.Debugger.Debug.Internals.AccessViolation,
  Atlas.IDE.Debugger.Debug.Contract.AccessViolation,
  Atlas.IDE.Debugger.Debug.Hosting.AccessViolationView;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasAvTextsTests = class
  private
    FLanguage: TAtlasLanguage;
    FAnswers: TDictionary<string, string>;
    function Analyse(const AChains: TAtlasAvChains; AAddress: UInt64; AAllowCalls: Boolean): IAtlasAvAnalysis;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NilLinkNamesFieldAndOffset;
    [Test]
    procedure EstimatedFieldIsMarked;
    [Test]
    procedure VmtAccess;
    [Test]
    procedure FreedShowsPattern;
    [Test]
    procedure OutOfRangeNamesIndexAndLength;
    [Test]
    procedure AmbiguousWithSeveralStatements;
    [Test]
    procedure CheckLinesShowState;
    [Test]
    procedure WhereButtonOnlyForNamedLinkAndWhenAllowed;
    [Test]
    procedure CopyTextAndMessageLines;
    [Test]
    procedure BusyAndFailed;
    [Test]
    procedure ModuleTextPerKind;
    [Test]
    procedure ModuleOnlyNamesLastOwnFrame;
    [Test]
    procedure WithModuleAppendsToDetail;
    [Test]
    procedure InvalidPointerNamesLinkAndValue;
    [Test]
    procedure FreedMemoryWithoutCulprit;
    [Test]
    procedure SeveralCausesAreCounted;
    [Test]
    procedure FailedAndAbortedChecks;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.Modules,
  Atlas.IDE.Debugger.Debug.Hosting.AccessViolationTexts,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionBanner,
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.Tests.DebugLogic;

function Link(const AExpression, AName: string; AKind: TAtlasAvLinkKind; const ATypeName: string): TAtlasAvLink;
begin
  Result := Default(TAtlasAvLink);
  Result.Expression := AExpression;
  Result.Name := AName;
  Result.Kind := AKind;
  Result.TypeName := ATypeName;
end;

function KundenKette(AKundeCall: Boolean): TAtlasAvChains;
var
  mKunde: TAtlasAvLink;
  mField: TAtlasAvField;
  mChain: TAtlasAvChain;
begin
  mKunde := Link('Auftrag.Kunde', 'Kunde', TAtlasAvLinkKind.ClassRef, 'TKunde');
  mKunde.Call := AKundeCall;
  mField.Name := 'FAdresse';
  mField.Offset := $1C;
  mKunde.Fields := TArray<TAtlasAvField>.Create(mField);
  mChain.Text := 'Auftrag.Kunde.Adresse';
  mChain.Links := TArray<TAtlasAvLink>.Create(Link('Auftrag', 'Auftrag', TAtlasAvLinkKind.ClassRef, 'TAuftrag'),
    mKunde);
  Result := Default(TAtlasAvChains);
  Result.Found := True;
  Result.Statements := 1;
  Result.Chains := TArray<TAtlasAvChain>.Create(mChain);
end;

{ TAtlasAvTextsTests }

function TAtlasAvTextsTests.Analyse(const AChains: TAtlasAvChains; AAddress: UInt64;
  AAllowCalls: Boolean): IAtlasAvAnalysis;
var
  mMessage: TAtlasAvMessage;
  mRequest: TAtlasAvRequest;
  mValue: string;
begin
  mMessage := Default(TAtlasAvMessage);
  mMessage.IsAccessViolation := True;
  mMessage.AddressKnown := True;
  mMessage.Address := AAddress;
  Result := TAtlasAvAnalysis.Create(AChains, mMessage, 4, AAllowCalls);
  while Result.Next(mRequest) do
  begin
    if FAnswers.TryGetValue(mRequest.Expression, mValue) then
    begin
      Result.Answer(True, mValue);
    end
    else
    begin
      Result.Answer(False, '');
    end;
  end;
end;

procedure TAtlasAvTextsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FAnswers := TDictionary<string, string>.Create;
end;

procedure TAtlasAvTextsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
  FreeAndNil(FAnswers);
end;

procedure TAtlasAvTextsTests.NilLinkNamesFieldAndOffset;
var
  mAnalysis: IAtlasAvAnalysis;
  mExplanation: TAtlasDebugBannerExplanation;
begin
  FAnswers.Add('Pointer(Auftrag)', '$02A41230');
  FAnswers.Add('Pointer(Auftrag.Kunde)', 'nil');
  FAnswers.Add('NativeInt(@TKunde(nil).FAdresse)', '28');
  mAnalysis := Analyse(KundenKette(False), $1C, False);
  mExplanation := TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '');
  Assert.IsTrue(mExplanation.Active);
  Assert.IsFalse(mExplanation.Busy);
  Assert.AreEqual('Auftrag.Kunde ist nil', mExplanation.Headline);
  Assert.AreEqual('Zugriff auf Feld FAdresse (Versatz $1C)', mExplanation.Detail);
  Assert.AreEqual<TAtlasDebugBannerMark>(TAtlasDebugBannerMark.Bad, mExplanation.HeadlineMark);
  Assert.AreEqual('Kunde', mExplanation.WhereName);
  Assert.AreEqual('Auftrag.Kunde', mExplanation.EvaluateExpression);
end;

procedure TAtlasAvTextsTests.EstimatedFieldIsMarked;
var
  mAnalysis: IAtlasAvAnalysis;
begin
  FAnswers.Add('Pointer(Auftrag)', '$02A41230');
  FAnswers.Add('Pointer(Auftrag.Kunde)', 'nil');
  mAnalysis := Analyse(KundenKette(False), $1C, False);
  Assert.AreEqual('Zugriff auf Feld FAdresse (Versatz $1C, geschätzt)',
    TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '').Detail);
  // Kein Feld an der Adresse: nur der Versatz.
  mAnalysis := Analyse(KundenKette(False), $30, False);
  Assert.AreEqual('Versatz $30, kein Feld bekannt', TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '').Detail);
end;

procedure TAtlasAvTextsTests.VmtAccess;
var
  mAnalysis: IAtlasAvAnalysis;
begin
  FAnswers.Add('Pointer(Auftrag)', 'nil');
  mAnalysis := Analyse(KundenKette(False), 0, False);
  Assert.AreEqual('Auftrag ist nil', TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '').Headline);
  Assert.IsTrue(TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '').Detail.StartsWith('Zugriff auf die VMT'));
end;

procedure TAtlasAvTextsTests.FreedShowsPattern;
var
  mAnalysis: IAtlasAvAnalysis;
  mExplanation: TAtlasDebugBannerExplanation;
begin
  FAnswers.Add('Pointer(Auftrag)', '$80808080');
  mAnalysis := Analyse(KundenKette(False), $80808088, False);
  mExplanation := TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '');
  Assert.AreEqual('Auftrag ist bereits freigegeben', mExplanation.Headline);
  Assert.AreEqual('Füllmuster des Speichermanagers $80808080', mExplanation.Detail);
end;

procedure TAtlasAvTextsTests.OutOfRangeNamesIndexAndLength;
var
  mListe: TAtlasAvLink;
  mInput: TAtlasAvChains;
  mAnalysis: IAtlasAvAnalysis;
begin
  mListe := Link('Liste', 'Liste', TAtlasAvLinkKind.DynArray, 'TArray<TKunde>');
  mListe.IndexText := 'I';
  mListe.IndexPlain := True;
  mInput := Default(TAtlasAvChains);
  mInput.Statements := 1;
  SetLength(mInput.Chains, 1);
  mInput.Chains[0].Text := 'Liste[I].Name';
  mInput.Chains[0].Links := TArray<TAtlasAvLink>.Create(mListe);
  FAnswers.Add('Pointer(Liste)', '$03000010');
  FAnswers.Add('Length(Liste)', '5');
  FAnswers.Add('I', '7');
  mAnalysis := Analyse(mInput, $03000030, False);
  Assert.AreEqual('Index I = 7 liegt außerhalb von Liste (Länge 5)',
    TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '').Headline);
  Assert.AreEqual<TAtlasDebugBannerMark>(TAtlasDebugBannerMark.Bad,
    TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '').Lines[0].Mark);
  Assert.IsTrue(TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '').Lines[0].Text.EndsWith(
    '(' + TAtlasAccessViolationStrings.Text(TAtlasAccessViolationTextId.DebugAvStateOutOfRange) + ')'));
end;

procedure TAtlasAvTextsTests.AmbiguousWithSeveralStatements;
var
  mInput: TAtlasAvChains;
  mAnalysis: IAtlasAvAnalysis;
  mExplanation: TAtlasDebugBannerExplanation;
begin
  mInput := KundenKette(False);
  mInput.Statements := 2;
  FAnswers.Add('Pointer(Auftrag)', '$02A41230');
  FAnswers.Add('Pointer(Auftrag.Kunde)', '$02A50000');
  FAnswers.Add('PNativeUInt($02A41230)^', '$00401000');
  FAnswers.Add('PNativeUInt($02A50000)^', '$00402000');
  mAnalysis := Analyse(mInput, $1C, False);
  mExplanation := TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '');
  Assert.AreEqual('Ursache nicht eindeutig', mExplanation.Headline);
  Assert.IsTrue(mExplanation.Detail.Contains('kein geprüftes Glied'), mExplanation.Detail);
  Assert.IsTrue(mExplanation.Detail.EndsWith('2 Anweisungen in der Zeile'), mExplanation.Detail);
  Assert.AreEqual<TAtlasDebugBannerMark>(TAtlasDebugBannerMark.Neutral, mExplanation.HeadlineMark);
  Assert.AreEqual('', mExplanation.WhereName);
  Assert.AreEqual('Auftrag.Kunde.Adresse', mExplanation.EvaluateExpression);
end;

procedure TAtlasAvTextsTests.CheckLinesShowState;
var
  mAnalysis: IAtlasAvAnalysis;
  mExplanation: TAtlasDebugBannerExplanation;
begin
  FAnswers.Add('Pointer(Auftrag)', '$02A41230');
  FAnswers.Add('PNativeUInt($02A41230)^', '$00401000');
  mAnalysis := Analyse(KundenKette(True), $1C, False);
  mExplanation := TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '');
  Assert.AreEqual(2, Integer(Length(mExplanation.Lines)));
  Assert.AreEqual<TAtlasDebugBannerMark>(TAtlasDebugBannerMark.Ok, mExplanation.Lines[0].Mark);
  Assert.AreEqual('Auftrag = $02A41230', mExplanation.Lines[0].Text);
  Assert.AreEqual<TAtlasDebugBannerMark>(TAtlasDebugBannerMark.Neutral, mExplanation.Lines[1].Mark);
  Assert.AreEqual('Auftrag.Kunde: nicht ausgewertet: ruft etwas auf (debug.explainAccessViolation.allowCalls)',
    mExplanation.Lines[1].Text);
  FAnswers.Add('Pointer(Auftrag.Kunde)', 'nil');
  mAnalysis := Analyse(KundenKette(True), $1C, True);
  mExplanation := TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '');
  Assert.AreEqual<TAtlasDebugBannerMark>(TAtlasDebugBannerMark.Bad, mExplanation.Lines[1].Mark);
  Assert.AreEqual('Auftrag.Kunde = nil', mExplanation.Lines[1].Text);
end;

procedure TAtlasAvTextsTests.WhereButtonOnlyForNamedLinkAndWhenAllowed;
var
  mInput: TAtlasAvChains;
  mAnalysis: IAtlasAvAnalysis;
  mExplanation: TAtlasDebugBannerExplanation;
begin
  FAnswers.Add('Pointer(Auftrag)', '$02A41230');
  FAnswers.Add('Pointer(Auftrag.Kunde)', 'nil');
  mAnalysis := Analyse(KundenKette(False), $1C, False);
  mExplanation := TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, False, False, '');
  Assert.AreEqual('', mExplanation.WhereName);
  Assert.AreEqual('', mExplanation.EvaluateExpression);
  Assert.AreNotEqual('', mExplanation.CopyText);
  // Self ist nil (Methode auf nil-Referenz): niemand weist Self zu.
  mInput := KundenKette(False);
  mInput.Chains[0].Links[0] := Link('Self', 'Self', TAtlasAvLinkKind.ClassRef, 'TForm1');
  FAnswers.Add('Pointer(Self)', 'nil');
  mAnalysis := Analyse(mInput, $1C, False);
  mExplanation := TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '');
  Assert.AreEqual('Self ist nil', mExplanation.Headline);
  Assert.AreEqual('', mExplanation.WhereName);
end;

procedure TAtlasAvTextsTests.CopyTextAndMessageLines;
var
  mAnalysis: IAtlasAvAnalysis;
  mExplanation: TAtlasDebugBannerExplanation;
  mLines: TArray<string>;
begin
  FAnswers.Add('Pointer(Auftrag)', '$02A41230');
  FAnswers.Add('Pointer(Auftrag.Kunde)', 'nil');
  FAnswers.Add('NativeInt(@TKunde(nil).FAdresse)', '28');
  mAnalysis := Analyse(KundenKette(False), $1C, False);
  mExplanation := TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True,
    'EAccessViolation: Zugriffsverletzung … Lesen von Adresse 0000001C (Unit1.pas:42)');
  Assert.IsTrue(mExplanation.CopyText.StartsWith('Zugriffsverletzung erklärt (Atlas)' + sLineBreak +
    'Auftrag.Kunde ist nil' + sLineBreak + 'Zugriff auf Feld FAdresse'), mExplanation.CopyText);
  Assert.IsTrue(mExplanation.CopyText.Contains('(Unit1.pas:42)'), mExplanation.CopyText);
  Assert.IsTrue(mExplanation.CopyText.EndsWith(sLineBreak + '  ' + #$2717 + ' Auftrag.Kunde = nil'),
    mExplanation.CopyText);
  mLines := TAtlasAvTexts.MessageLines(mExplanation, 'Unit1.pas:42');
  Assert.AreEqual(3, Integer(Length(mLines)));
  Assert.AreEqual('Zugriffsverletzung in Unit1.pas:42: Auftrag.Kunde ist nil ' + #$00B7 +
    ' Zugriff auf Feld FAdresse (Versatz $1C)', mLines[0]);
  Assert.AreEqual('  ' + #$2713 + ' Auftrag = $02A41230', mLines[1]);
end;

procedure TAtlasAvTextsTests.BusyAndFailed;
var
  mExplanation: TAtlasDebugBannerExplanation;
begin
  mExplanation := TAtlasAvTexts.Busy;
  Assert.IsTrue(mExplanation.Active and mExplanation.Busy);
  Assert.IsTrue(mExplanation.Headline.StartsWith('Atlas prüft'), mExplanation.Headline);
  Assert.AreEqual('', mExplanation.CopyText);
  mExplanation := TAtlasAvTexts.Failed(TAtlasAccessViolationStrings.Text(TAtlasAccessViolationTextId.DebugAvNoChains),
    'EAccessViolation');
  Assert.IsFalse(mExplanation.Busy);
  Assert.AreEqual('Ursache nicht eindeutig', mExplanation.Headline);
  Assert.AreEqual('keine Zugriffskette in der Zeile', mExplanation.Detail);
  Assert.IsTrue(mExplanation.CopyText.Contains('EAccessViolation'));
  Assert.AreEqual('$1C', TAtlasAvTexts.OffsetText($1C));
  Assert.AreEqual('$08', TAtlasAvTexts.OffsetText(8));
end;

function FaultModule(const AName: string; AKind: TAtlasDebugModuleKind; ANoDebugInfo: Boolean;
  AOwnFrame: Integer): TAtlasDebugFaultModule;
begin
  Result := Default(TAtlasDebugFaultModule);
  Result.Known := True;
  Result.Name := AName;
  Result.Kind := AKind;
  Result.NoDebugInfo := ANoDebugInfo;
  Result.OwnFrame := AOwnFrame;
end;

procedure TAtlasAvTextsTests.ModuleTextPerKind;
begin
  Assert.AreEqual('Adresse liegt in deinem Programm (Demo.exe)',
    TAtlasAvTexts.ModuleText(FaultModule('Demo.exe', TAtlasDebugModuleKind.ProgramFile, False, 0)));
  Assert.AreEqual('Adresse liegt in vcl370.bpl (RTL/VCL)',
    TAtlasAvTexts.ModuleText(FaultModule('vcl370.bpl', TAtlasDebugModuleKind.Runtime, False, -1)));
  Assert.AreEqual('Adresse liegt in ntdll.dll (Windows)',
    TAtlasAvTexts.ModuleText(FaultModule('ntdll.dll', TAtlasDebugModuleKind.OperatingSystem, False, -1)));
  Assert.AreEqual('Adresse liegt in Fremd.dll (keine Debug-Infos)',
    TAtlasAvTexts.ModuleText(FaultModule('Fremd.dll', TAtlasDebugModuleKind.Foreign, True, -1)));
  Assert.AreEqual('Adresse liegt in Fremd.dll',
    TAtlasAvTexts.ModuleText(FaultModule('Fremd.dll', TAtlasDebugModuleKind.Foreign, False, -1)));
  Assert.AreEqual('', TAtlasAvTexts.ModuleText(Default(TAtlasDebugFaultModule)), 'ohne Modul kein Text');
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('The address lies in vcl370.bpl (RTL/VCL)',
    TAtlasAvTexts.ModuleText(FaultModule('vcl370.bpl', TAtlasDebugModuleKind.Runtime, False, -1)));
end;

procedure TAtlasAvTextsTests.ModuleOnlyNamesLastOwnFrame;
var
  mFrames: TAtlasDebugFrames;
  mExplanation: TAtlasDebugBannerExplanation;
begin
  mFrames := [TAtlasDebugFrame.Create(':50001000 Vcl.Controls.TControl.GetText', '', 0),
    TAtlasDebugFrame.Create('Unit1.TForm1.Button1Click(Self=$02A3F2C0)', 'C:\Projekte\Demo\Unit1.pas', 42)];
  mExplanation := TAtlasAvTexts.ModuleOnly(TestDebugLogic, FaultModule('vcl370.bpl', TAtlasDebugModuleKind.Runtime, False, 1),
    mFrames, 'EAccessViolation (Unit1.pas:42)');
  Assert.IsTrue(mExplanation.Active);
  Assert.IsFalse(mExplanation.Busy);
  Assert.AreEqual('Adresse liegt in vcl370.bpl (RTL/VCL)', mExplanation.Headline);
  Assert.AreEqual('zuletzt in deinem Code: Unit1.pas:42 (Unit1.TForm1.Button1Click)', mExplanation.Detail);
  Assert.AreEqual(0, Integer(Length(mExplanation.Lines)), 'nichts geprüft');
  Assert.AreEqual('', mExplanation.WhereName);
  Assert.AreEqual('', mExplanation.EvaluateExpression);
  Assert.IsTrue(mExplanation.CopyText.Contains('vcl370.bpl'));
  Assert.IsTrue(mExplanation.CopyText.Contains('EAccessViolation (Unit1.pas:42)'));
  mExplanation := TAtlasAvTexts.ModuleOnly(TestDebugLogic, FaultModule('Fremd.dll', TAtlasDebugModuleKind.Foreign, True, -1), nil,
    '');
  Assert.AreEqual('kein eigener Code im Aufrufstapel', mExplanation.Detail);
  mExplanation := TAtlasAvTexts.ModuleOnly(TestDebugLogic, Default(TAtlasDebugFaultModule), nil, '');
  Assert.IsFalse(mExplanation.Active, 'ohne Modul keine Erklärung');
end;

procedure TAtlasAvTextsTests.WithModuleAppendsToDetail;
var
  mExplanation: TAtlasDebugBannerExplanation;
begin
  mExplanation := TAtlasAvTexts.Failed('Grund', 'EAccessViolation');
  mExplanation := TAtlasAvTexts.WithModule(mExplanation, TAtlasAvTexts.ModuleText(FaultModule('Demo.exe',
    TAtlasDebugModuleKind.ProgramFile, False, 0)));
  Assert.AreEqual('Grund ' + #$00B7 + ' Adresse liegt in deinem Programm (Demo.exe)', mExplanation.Detail);
  Assert.IsTrue(mExplanation.CopyText.EndsWith('Adresse liegt in deinem Programm (Demo.exe)'));
  mExplanation := TAtlasAvTexts.WithModule(TAtlasAvTexts.Busy, 'Adresse liegt in deinem Programm (Demo.exe)');
  Assert.AreEqual('', mExplanation.Detail, 'nicht während der Prüfung');
  mExplanation := TAtlasAvTexts.WithModule(TAtlasAvTexts.Failed('Grund', ''), '');
  Assert.AreEqual('Grund', mExplanation.Detail, 'ohne Modul unverändert');
end;

procedure TAtlasAvTextsTests.InvalidPointerNamesLinkAndValue;
var
  mAnalysis: IAtlasAvAnalysis;
  mExplanation: TAtlasDebugBannerExplanation;
begin
  // Zeiger knapp über nil, aber kein Füllmuster: ungültig, nicht nil.
  FAnswers.Add('Pointer(Auftrag)', '$00000100');
  mAnalysis := Analyse(KundenKette(False), $11C, False);
  mExplanation := TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '');
  Assert.AreEqual(TAtlasAccessViolationStrings.Fmt(TAtlasAccessViolationTextId.DebugAvInvalid,
    ['Auftrag', TAtlasAvValues.HexText($100)]), mExplanation.Headline);
  Assert.AreEqual<TAtlasDebugBannerMark>(TAtlasDebugBannerMark.Bad, mExplanation.Lines[0].Mark);
  Assert.AreEqual('Auftrag = ' + TAtlasAvValues.HexText($100) + ' (' +
    TAtlasAccessViolationStrings.Text(TAtlasAccessViolationTextId.DebugAvStateInvalid) + ')',
    mExplanation.Lines[0].Text);
end;

procedure TAtlasAvTextsTests.FreedMemoryWithoutCulprit;
var
  mAnalysis: IAtlasAvAnalysis;
  mExplanation: TAtlasDebugBannerExplanation;
begin
  // Alle Glieder gültig, die Adresse liegt aber im Füllmuster.
  FAnswers.Add('Pointer(Auftrag)', '$02A41230');
  FAnswers.Add('Pointer(Auftrag.Kunde)', '$02A50000');
  mAnalysis := Analyse(KundenKette(False), $80808090, False);
  mExplanation := TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '');
  Assert.AreEqual(TAtlasAccessViolationStrings.Text(TAtlasAccessViolationTextId.DebugAvFreedMemory),
    mExplanation.Headline);
  Assert.AreEqual(TAtlasAccessViolationStrings.Fmt(TAtlasAccessViolationTextId.DebugAvFreedMemoryDetail,
    [TAtlasAvValues.HexText($80808090)]), mExplanation.Detail);
end;

procedure TAtlasAvTextsTests.SeveralCausesAreCounted;
var
  mInput: TAtlasAvChains;
  mLager: TAtlasAvChain;
  mExplanation: TAtlasDebugBannerExplanation;
begin
  mInput := KundenKette(False);
  mLager.Text := 'Lager.Ort';
  mLager.Links := TArray<TAtlasAvLink>.Create(Link('Lager', 'Lager', TAtlasAvLinkKind.ClassRef, 'TLager'));
  mInput.Chains := mInput.Chains + [mLager];
  FAnswers.Add('Pointer(Auftrag)', 'nil');
  FAnswers.Add('Pointer(Lager)', 'nil');
  mExplanation := TAtlasAvTexts.FromAnalysis(TestDebugLogic, Analyse(mInput, $1C, False), True, True, '');
  Assert.AreEqual(TAtlasAccessViolationStrings.Text(TAtlasAccessViolationTextId.DebugAvAmbiguous),
    mExplanation.Headline);
  Assert.AreEqual(TAtlasAccessViolationStrings.Fmt(TAtlasAccessViolationTextId.DebugAvAmbiguousSeveral, [2]),
    mExplanation.Detail);
  Assert.AreEqual('', mExplanation.WhereName);
end;

procedure TAtlasAvTextsTests.FailedAndAbortedChecks;
var
  mMessage: TAtlasAvMessage;
  mAnalysis: IAtlasAvAnalysis;
  mRequest: TAtlasAvRequest;
  mExplanation: TAtlasDebugBannerExplanation;
begin
  // Keine Antwort auswertbar: Glied gescheitert.
  mExplanation := TAtlasAvTexts.FromAnalysis(TestDebugLogic, Analyse(KundenKette(False), $1C, False), True, True, '');
  Assert.AreEqual<TAtlasDebugBannerMark>(TAtlasDebugBannerMark.Neutral, mExplanation.Lines[0].Mark);
  Assert.AreEqual('Auftrag: ' + TAtlasAccessViolationStrings.Text(TAtlasAccessViolationTextId.DebugAvStateFailed),
    mExplanation.Lines[0].Text);
  // Abgebrochen: offene Glieder bleiben unausgewertet, auch ohne Aufruf.
  mMessage := Default(TAtlasAvMessage);
  mMessage.IsAccessViolation := True;
  mAnalysis := TAtlasAvAnalysis.Create(KundenKette(False), mMessage, 4, False);
  Assert.IsTrue(mAnalysis.Next(mRequest));
  mAnalysis.Abort;
  mExplanation := TAtlasAvTexts.FromAnalysis(TestDebugLogic, mAnalysis, True, True, '');
  Assert.AreEqual('Auftrag.Kunde: ' +
    TAtlasAccessViolationStrings.Text(TAtlasAccessViolationTextId.DebugAvStateNotEvaluated),
    mExplanation.Lines[1].Text);
end;

end.
