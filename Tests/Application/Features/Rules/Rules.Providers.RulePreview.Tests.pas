unit Rules.Providers.RulePreview.Tests;

// Tests des Probelaufs einer Regel (#2602): Treffer unter den bisherigen Einstellungen und unter dem überlagerten
// Eintrag, sichere Korrekturen, Testunits, Baseline, Sprungziele und die Fehler bei unbekannter Regel oder
// unbrauchbarem Eintrag. Der Anbieter schreibt nichts und ändert die Einstellungen des Umfelds nicht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRulePreviewProviderTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Abnahme: Eine niedrigere Grenze (metric-method-length) zeigt die zusätzlichen Treffer.</summary>
    [Test]
    procedure LoweringThresholdShowsAdditionalFindings;
    [Test]
    procedure TurningRuleOffRemovesFindings;
    [Test]
    procedure EmptyEntryReturnsToTheDefault;
    [Test]
    procedure CountsFixableFindingsOfSafeRulesOnly;
    [Test]
    procedure CountsFindingsInTestUnits;
    [Test]
    procedure CountsFindingsInBaseline;
    [Test]
    procedure LimitsSamplesAndNamesTheirPlace;
    [Test]
    procedure UnknownRuleIsRefused;
    [Test]
    procedure InvalidEntryIsRefused;
    [Test]
    procedure UnreadableFileIsNotChecked;
    [Test]
    procedure FileWithoutContextIsNotChecked;
    [Test]
    procedure FindingsCarryTextAndRelativePath;
    [Test]
    procedure ContextSettingsStayUntouched;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Builtin,
  Rules.Contract.CheckContext,
  Rules.Internals.CheckContext,
  Rules.Contract.Api,
  Rules.Providers.RulePreview,
  Atlas.Common.Severity.Contract;

const
  cAssignedFree = 'unit U;'#10#10'interface'#10#10'uses'#10'  System.Classes;'#10#10'implementation'#10#10 +
    'procedure Weg(AList: TStringList);'#10'begin'#10'  if Assigned(AList) then'#10'    AList.Free;'#10'end;'#10#10 +
    'end.'#10;
  cLongMethod = 'unit L;'#10#10'interface'#10#10'implementation'#10#10'procedure Lang;'#10'begin'#10'  A := 1;'#10 +
    '  A := 2;'#10'  A := 3;'#10'  A := 4;'#10'  A := 5;'#10'  A := 6;'#10'end;'#10#10'end.'#10;
  cHint = '"hint"';

var
  GContextSettings: TServerSettings;
  GBaseline: IRuleBaseline;
  GWithContext: Boolean;
  GLastFile: string;

/// <summary>Text der Dateien U.pas, L.pas, A.Tests.pas und B.pas; andere sind nicht lesbar.</summary>
function ReadText(const AFileName: string; out AText: string): Boolean;
var
  mName: string;
begin
  mName := ExtractFileName(AFileName);
  AText := '';
  Result := True;
  if SameText(mName, 'U.pas') or SameText(mName, 'U.Tests.pas') then
  begin
    AText := cAssignedFree;
  end
  else if SameText(mName, 'L.pas') then
  begin
    AText := cLongMethod;
  end
  else if SameText(mName, 'Many.pas') then
  begin
    AText := StringReplace(cAssignedFree, '    AList.Free;'#10, '    AList.Free;'#10'  if Assigned(AList) then'#10 +
      '    AList.Free;'#10'  if Assigned(AList) then'#10'    AList.Free;'#10'  if Assigned(AList) then'#10 +
      '    AList.Free;'#10'  if Assigned(AList) then'#10'    AList.Free;'#10, []);
  end
  else
  begin
    Result := False;
  end;
end;

/// <summary>Umfeld je Datei: eingebaute Regeln, GContextSettings, Pfad unter Src, GBaseline.</summary>
function Contexts: TRuleContextProvider;
begin
  Result :=
    function(const AUri: string; out AContext: TRuleCheckContext): Boolean
    begin
      AContext := Default(TRuleCheckContext);
      AContext.Rules := BuiltinRules;
      AContext.Settings := GContextSettings;
      AContext.RelativePath := 'Src\' + ExtractFileName(TDocumentUris.ToPath(AUri));
      AContext.Baseline := GBaseline;
      GLastFile := TDocumentUris.ToPath(AUri);
      Result := GWithContext;
    end;
end;

function Provider: IRuleWorkspacePreview;
begin
  Result := TRulePreviewProvider.Create(Contexts(), ReadText);
end;

function Preview(const AFile, ARule, AEntry: string): TRulePreviewFile;
var
  mError: string;
begin
  Assert.IsTrue(Provider.Preview(AFile, ARule, AEntry, Result, mError), mError);
end;

procedure TRulePreviewProviderTests.Setup;
begin
  GContextSettings := TServerSettings.Default;
end;

procedure TRulePreviewProviderTests.TearDown;
begin
  GContextSettings := Default(TServerSettings);
  GBaseline := nil;
  GWithContext := True;
  GLastFile := '';
end;

procedure TRulePreviewProviderTests.LoweringThresholdShowsAdditionalFindings;
var
  mFile: TRulePreviewFile;
begin
  GContextSettings := TServerSettings.Default;
  GWithContext := True;
  mFile := Preview('C:\P\Src\L.pas', 'metric-method-length', '{"severity": "hint", "max": 3}');
  Assert.IsTrue(mFile.Checked);
  Assert.AreEqual(0, mFile.Before, 'Vorgabe 60 Zeilen');
  Assert.AreEqual(1, mFile.After, 'Grenze 3 Zeilen');
  Assert.AreEqual(0, mFile.InTests);
  Assert.AreEqual(0, mFile.InBaseline);
end;

procedure TRulePreviewProviderTests.TurningRuleOffRemovesFindings;
var
  mFile: TRulePreviewFile;
begin
  GContextSettings := TServerSettings.Default;
  GWithContext := True;
  mFile := Preview('C:\P\Src\U.pas', 'redundant-assigned-free', cHint);
  Assert.AreEqual(1, mFile.Before);
  Assert.AreEqual(1, mFile.After);
  mFile := Preview('C:\P\Src\U.pas', 'redundant-assigned-free', '"off"');
  Assert.AreEqual(1, mFile.Before);
  Assert.AreEqual(0, mFile.After);
  Assert.AreEqual<NativeInt>(0, Length(mFile.Samples));
end;

procedure TRulePreviewProviderTests.EmptyEntryReturnsToTheDefault;
var
  mFile: TRulePreviewFile;
begin
  GContextSettings := SettingsOf('{"rules": {"redundant-assigned-free": "off"}}');
  GWithContext := True;
  mFile := Preview('C:\P\Src\U.pas', 'redundant-assigned-free', '');
  Assert.AreEqual(0, mFile.Before, 'abgeschaltet');
  Assert.AreEqual(1, mFile.After, 'Eintrag entfernt: Vorgabe des Profils');
end;

procedure TRulePreviewProviderTests.CountsFixableFindingsOfSafeRulesOnly;
var
  mFile: TRulePreviewFile;
begin
  GContextSettings := TServerSettings.Default;
  GWithContext := True;
  mFile := Preview('C:\P\Src\U.pas', 'redundant-assigned-free', cHint);
  Assert.AreEqual(1, mFile.After);
  Assert.AreEqual(1, mFile.Fixable, 'safeFix im Katalog, Konfidenz hoch');
  mFile := Preview('C:\P\Src\L.pas', 'metric-method-length', '{"severity": "hint", "max": 3}');
  Assert.AreEqual(1, mFile.After);
  Assert.AreEqual(0, mFile.Fixable, 'keine Korrektur');
end;

procedure TRulePreviewProviderTests.CountsFindingsInTestUnits;
var
  mFile: TRulePreviewFile;
begin
  GContextSettings := TServerSettings.Default;
  GWithContext := True;
  mFile := Preview('C:\P\Src\U.Tests.pas', 'redundant-assigned-free', cHint);
  Assert.AreEqual(1, mFile.After);
  Assert.AreEqual(1, mFile.InTests, 'Name passt zu {unit}.Tests');
  GContextSettings := SettingsOf('{"testUnits": {"pattern": "Test{unit}"}}');
  mFile := Preview('C:\P\Src\U.Tests.pas', 'redundant-assigned-free', cHint);
  Assert.AreEqual(0, mFile.InTests, 'anderes Muster');
  mFile := Preview('C:\P\Src\U.pas', 'redundant-assigned-free', cHint);
  Assert.AreEqual(0, mFile.InTests);
end;

procedure TRulePreviewProviderTests.CountsFindingsInBaseline;
var
  mText: string;
  mFindings: TArray<TRuleFinding>;
  mFile: TRulePreviewFile;
  mSource: TBaselineSource;
  mError: string;
  mResult: TRuleOverlayFindings;
begin
  GContextSettings := TServerSettings.Default;
  GWithContext := True;
  GBaseline := nil;
  // Die Baseline kennt den Treffer, wie sie ihn aus einem früheren Lauf festgehalten hat.
  Assert.IsTrue(Provider.Findings('C:\P\Src\U.pas', 'redundant-assigned-free', cHint, mResult, mError), mError);
  mText := mResult.Text;
  mFindings := mResult.Findings;
  mSource.Path := 'Src\U.pas';
  mSource.Text := mText;
  mSource.Findings := mFindings;
  GBaseline := TRuleBaseline.FromJson(TRuleBaseline.Build([mSource]));
  mFile := Preview('C:\P\Src\U.pas', 'redundant-assigned-free', cHint);
  Assert.AreEqual(1, mFile.After);
  Assert.AreEqual(1, mFile.InBaseline);
  GBaseline := nil;
  mFile := Preview('C:\P\Src\U.pas', 'redundant-assigned-free', cHint);
  Assert.AreEqual(0, mFile.InBaseline);
end;

procedure TRulePreviewProviderTests.LimitsSamplesAndNamesTheirPlace;
var
  mFile: TRulePreviewFile;
begin
  GContextSettings := TServerSettings.Default;
  GWithContext := True;
  mFile := Preview('C:\P\Src\Many.pas', 'redundant-assigned-free', cHint);
  Assert.AreEqual(5, mFile.After);
  Assert.AreEqual(TRulePreviewFile.cMaxSamples, Integer(Length(mFile.Samples)));
  Assert.AreEqual('C:\P\Src\Many.pas', mFile.Samples[0].FileName);
  Assert.AreEqual('Src\Many.pas', mFile.Samples[0].RelativePath);
  Assert.AreEqual(11, mFile.Samples[0].Range.StartPos.Line, 'Zeile des ersten Treffers (ab 0)');
  Assert.AreNotEqual('', mFile.Samples[0].Message);
end;

procedure TRulePreviewProviderTests.UnknownRuleIsRefused;
var
  mFile: TRulePreviewFile;
  mError: string;
begin
  GWithContext := True;
  Assert.IsFalse(Provider.Preview('C:\P\Src\U.pas', 'gibt-es-nicht', cHint, mFile, mError));
  Assert.Contains(mError, 'gibt-es-nicht');
  Assert.IsFalse(mFile.Checked);
end;

procedure TRulePreviewProviderTests.InvalidEntryIsRefused;
var
  mFile: TRulePreviewFile;
  mError: string;
begin
  GWithContext := True;
  Assert.IsFalse(Provider.Preview('C:\P\Src\U.pas', 'redundant-assigned-free', '"laut"', mFile, mError));
  Assert.AreNotEqual('', mError);
  Assert.IsFalse(Provider.Preview('C:\P\Src\U.pas', 'redundant-assigned-free', '[1]', mFile, mError));
  Assert.AreNotEqual('', mError);
end;

procedure TRulePreviewProviderTests.UnreadableFileIsNotChecked;
var
  mFile: TRulePreviewFile;
  mError: string;
begin
  GWithContext := True;
  Assert.IsTrue(Provider.Preview('C:\P\Src\Fehlt.pas', 'redundant-assigned-free', cHint, mFile, mError), mError);
  Assert.IsFalse(mFile.Checked);
  Assert.AreEqual(0, mFile.After);
end;

procedure TRulePreviewProviderTests.FileWithoutContextIsNotChecked;
var
  mFile: TRulePreviewFile;
  mError: string;
begin
  GWithContext := False;
  Assert.IsTrue(Provider.Preview('C:\P\Src\U.pas', 'redundant-assigned-free', cHint, mFile, mError), mError);
  Assert.IsFalse(mFile.Checked);
end;

procedure TRulePreviewProviderTests.FindingsCarryTextAndRelativePath;
var
  mResult: TRuleOverlayFindings;
  mError: string;
begin
  GContextSettings := TServerSettings.Default;
  GWithContext := True;
  Assert.IsTrue(Provider.Findings('C:\P\Src\U.pas', 'redundant-assigned-free', cHint, mResult, mError), mError);
  Assert.IsTrue(mResult.Checked);
  Assert.AreEqual('Src\U.pas', mResult.RelativePath);
  Assert.AreEqual(cAssignedFree, mResult.Text);
  Assert.AreEqual(1, Integer(Length(mResult.Findings)));
  Assert.AreEqual('redundant-assigned-free', mResult.Findings[0].RuleId);
  Assert.IsTrue(Provider.Findings('C:\P\Src\U.pas', 'redundant-assigned-free', '"off"', mResult, mError), mError);
  Assert.AreEqual<NativeInt>(0, Length(mResult.Findings), 'abgeschaltet');
end;

procedure TRulePreviewProviderTests.ContextSettingsStayUntouched;
var
  mFile: TRulePreviewFile;
begin
  GContextSettings := SettingsOf('{"rules": {"redundant-assigned-free": "off"}}');
  GWithContext := True;
  mFile := Preview('C:\P\Src\U.pas', 'redundant-assigned-free', cHint);
  Assert.IsTrue(mFile.Checked);
  Assert.AreEqual(Ord(TRuleSeverity.Off),
    Ord(GContextSettings.RuleSeverity('redundant-assigned-free', TRuleSeverity.Default)));
  Assert.AreEqual(1, Integer(Length(GContextSettings.Rules)));
end;

end.
