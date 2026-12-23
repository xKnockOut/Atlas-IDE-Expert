unit Atlas.Common.Compiler.RuleGapScan.Tests;

// Tests zum Abgleich eines Baus mit den Prüfregeln (#3933): geprüft wird nur, wo ein Befund decken kann, Dateien
// außerhalb des Arbeitsordners und ohne Prüfung zählen getrennt, große Bauten laufen in Abschnitten.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.RuleGaps,
  Atlas.Common.Compiler.RuleGapScan;

type
  [TestFixture]
  TRuleGapScanTests = class
  private
    FChecked: TArray<string>;
    FRulesOn: Boolean;
    FOffRules: TArray<string>;
    /// <summary>Quelltexte unter C:\Src; andere Ordner liegen außerhalb.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Merkt die geprüfte Datei; Befund in Zeile 2 jeder Datei, ohne Regeln False.</summary>
    function Findings(const AFileName, AText: string; out ACheck: TRuleGapCheck): Boolean;
    function Request(const AMessages: TArray<TCompilerExplainMessage>): TRuleGapScanRequest;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Befund der zugeordneten Regel an der Stelle: keine Lücke; ohne Befund eine Lücke mit Ausschnitt.
    /// </summary>
    [Test]
    procedure FindingAtSiteCoversMessage;
    /// <summary>Meldungen, zu denen es keine Regel gibt, brauchen keine Prüfung der Datei.</summary>
    [Test]
    procedure FileWithoutMappedRuleIsNotChecked;
    /// <summary>Dateien außerhalb des Arbeitsordners: nur gezählt, keine Lücke.</summary>
    [Test]
    procedure UnreadableFileIsSkipped;
    /// <summary>Ohne Prüfregeln: Meldungen mit Regel zählen als ungeprüft, die ohne Regel sind trotzdem Lücken.
    /// </summary>
    [Test]
    procedure WithoutRulesMessagesStayUnchecked;
    /// <summary>Sind alle Regeln zu einer Meldung ausgeschaltet, zählt sie als ungeprüft; Atlas könnte sie ja melden.
    /// </summary>
    [Test]
    procedure MessageOfSwitchedOffRuleStaysUnchecked;
    /// <summary>Mit OffRulesAreGaps (Kommandozeile) ist dieselbe Meldung eine Lücke und gilt als verglichen; eine Datei
    /// ohne Prüfung bleibt ungeprüft.</summary>
    [Test]
    procedure SwitchedOffRuleIsGapWhenAsked;
    /// <summary>Compared nennt auch gedeckte Meldungen, übersprungene und ungeprüfte nicht.</summary>
    [Test]
    procedure ComparedNamesCoveredMessages;
    /// <summary>Eine Datei wird je Lauf höchstens einmal geprüft.</summary>
    [Test]
    procedure FileIsCheckedOnce;
    /// <summary>Ab FirstFile: nur die Meldungen der übrigen Dateien.</summary>
    [Test]
    procedure ScanContinuesAtFirstFile;
    /// <summary>FirstFile unter 0 oder hinter der letzten Datei: von vorn bzw. fertig.</summary>
    [Test]
    procedure FirstFileOutOfRangeIsHarmless;
    /// <summary>Zeitgrenze: mindestens eine Datei, dann nennt NextFile die nächste.</summary>
    [Test]
    procedure TimeLimitEndsAfterOneFile;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Tests.RuleGapSample;

const
  cMain = 'C:\Src\Main.pas';
  cOther = 'C:\Src\Other.pas';
  cSource = 'unit U;'#13#10'  X := Y;'#13#10'  Z := 1;'#13#10'end.';
  cNow = 46000.5;

function Message(const ACode, AFile: string; ALine: Integer): TCompilerExplainMessage;
begin
  Result := Default(TCompilerExplainMessage);
  Result.Code := ACode;
  Result.Text := 'Text zu ' + ACode;
  Result.FileName := AFile;
  Result.Line := ALine;
end;

{ TRuleGapScanTests }

procedure TRuleGapScanTests.Setup;
begin
  FChecked := nil;
  FOffRules := nil;
  FRulesOn := True;
end;

procedure TRuleGapScanTests.TearDown;
begin
  FChecked := nil;
  FOffRules := nil;
end;

function TRuleGapScanTests.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := AFileName.StartsWith('C:\Src\', True);
  AText := '';
  if Result then
  begin
    AText := cSource;
  end;
end;

function TRuleGapScanTests.Findings(const AFileName, AText: string; out ACheck: TRuleGapCheck): Boolean;
begin
  FChecked := FChecked + [AFileName];
  ACheck := Default(TRuleGapCheck);
  Result := FRulesOn;
  if Result then
  begin
    ACheck := TRuleGapSample.Mismatch(AFileName);
    ACheck.OffRules := FOffRules;
  end;
end;

function TRuleGapScanTests.Request(const AMessages: TArray<TCompilerExplainMessage>): TRuleGapScanRequest;
begin
  Result := Default(TRuleGapScanRequest);
  Result.Messages := AMessages;
  Result.ReadText := ReadText;
  Result.Findings := Findings;
  Result.Rules := TRuleGapSample.Rules();
  Result.DelphiVersion := '13';
  Result.Date := cNow;
end;

procedure TRuleGapScanTests.FindingAtSiteCoversMessage;
var
  mResult: TRuleGapScanResult;
begin
  mResult := TRuleGapScan.Run(Request([Message('E2010', cMain, 2), Message('E9999', cMain, 3)]));
  Assert.AreEqual(1, Integer(Length(mResult.Gaps)));
  Assert.AreEqual('E9999', mResult.Gaps[0].Code);
  Assert.AreEqual('Z := 1;', mResult.Gaps[0].Snippet);
  Assert.AreEqual('13', mResult.Gaps[0].DelphiVersion);
  Assert.AreEqual(Double(cNow), Double(mResult.Gaps[0].Date), 0.0001);
end;

procedure TRuleGapScanTests.FileWithoutMappedRuleIsNotChecked;
var
  mResult: TRuleGapScanResult;
begin
  mResult := TRuleGapScan.Run(Request([Message('E9999', cMain, 3)]));
  Assert.AreEqual(1, Integer(Length(mResult.Gaps)));
  Assert.AreEqual(0, Integer(Length(FChecked)), 'geprüfte Dateien');
  Assert.AreEqual(0, mResult.Unchecked);
end;

procedure TRuleGapScanTests.UnreadableFileIsSkipped;
var
  mResult: TRuleGapScanResult;
begin
  mResult := TRuleGapScan.Run(Request([Message('E9999', 'C:\Delphi\source\System.Classes.pas', 7),
    Message('E9999', 'C:\Delphi\source\System.Classes.pas', 9)]));
  Assert.AreEqual(0, Integer(Length(mResult.Gaps)));
  Assert.AreEqual(2, mResult.Skipped);
  Assert.AreEqual(1, mResult.NextFile);
end;

procedure TRuleGapScanTests.WithoutRulesMessagesStayUnchecked;
var
  mResult: TRuleGapScanResult;
begin
  FRulesOn := False;
  mResult := TRuleGapScan.Run(Request([Message('E2010', cMain, 3), Message('E9999', cMain, 3)]));
  Assert.AreEqual(1, mResult.Unchecked);
  Assert.AreEqual(1, Integer(Length(mResult.Gaps)));
  Assert.AreEqual('E9999', mResult.Gaps[0].Code);
end;

procedure TRuleGapScanTests.MessageOfSwitchedOffRuleStaysUnchecked;
var
  mResult: TRuleGapScanResult;
begin
  FOffRules := [TRuleGapSample.cRule];
  mResult := TRuleGapScan.Run(Request([Message('E2010', cOther, 9), Message('E9999', cOther, 3)]));
  Assert.AreEqual(1, mResult.Unchecked);
  Assert.AreEqual(1, Integer(Length(mResult.Gaps)));
  Assert.AreEqual('E9999', mResult.Gaps[0].Code);
  FOffRules := ['line-length'];
  mResult := TRuleGapScan.Run(Request([Message('E2010', cOther, 9)]));
  Assert.AreEqual(0, mResult.Unchecked, 'andere Regel aus');
  Assert.AreEqual(1, Integer(Length(mResult.Gaps)), 'andere Regel aus');
end;

procedure TRuleGapScanTests.SwitchedOffRuleIsGapWhenAsked;
var
  mRequest: TRuleGapScanRequest;
  mResult: TRuleGapScanResult;
begin
  FOffRules := [TRuleGapSample.cRule];
  mRequest := Request([Message('E2010', cOther, 9)]);
  mRequest.OffRulesAreGaps := True;
  mResult := TRuleGapScan.Run(mRequest);
  Assert.AreEqual(0, mResult.Unchecked);
  Assert.AreEqual(1, Integer(Length(mResult.Gaps)));
  Assert.AreEqual('E2010', mResult.Gaps[0].Code);
  Assert.AreEqual(1, Integer(Length(mResult.Compared)));
  FRulesOn := False;
  mResult := TRuleGapScan.Run(mRequest);
  Assert.AreEqual(1, mResult.Unchecked, 'ohne Prüfung');
  Assert.AreEqual(0, Integer(Length(mResult.Gaps)), 'ohne Prüfung');
end;

procedure TRuleGapScanTests.ComparedNamesCoveredMessages;
var
  mResult: TRuleGapScanResult;
begin
  mResult := TRuleGapScan.Run(Request([Message('E2010', cMain, 2), Message('E9999', 'C:\Delphi\System.pas', 3)]));
  Assert.AreEqual(1, Integer(Length(mResult.Compared)));
  Assert.AreEqual('E2010', mResult.Compared[0].Code);
  Assert.AreEqual(cMain, mResult.Compared[0].FileName);
  FRulesOn := False;
  mResult := TRuleGapScan.Run(Request([Message('E2010', cMain, 2)]));
  Assert.AreEqual(0, Integer(Length(mResult.Compared)), 'ungeprüft');
end;

procedure TRuleGapScanTests.FileIsCheckedOnce;
begin
  TRuleGapScan.Run(Request([Message('E2010', cMain, 2), Message('E2010', cOther, 2),
    Message('E2010', 'c:\src\main.pas', 3)]));
  Assert.AreEqual(2, Integer(Length(FChecked)));
  Assert.AreEqual(cMain, FChecked[0]);
  Assert.AreEqual(cOther, FChecked[1]);
end;

procedure TRuleGapScanTests.ScanContinuesAtFirstFile;
var
  mRequest: TRuleGapScanRequest;
  mResult: TRuleGapScanResult;
begin
  mRequest := Request([Message('E9999', cMain, 2), Message('E9998', cOther, 2), Message('E9997', cMain, 3)]);
  mRequest.FirstFile := 1;
  mResult := TRuleGapScan.Run(mRequest);
  Assert.AreEqual(1, Integer(Length(mResult.Gaps)));
  Assert.AreEqual('E9998', mResult.Gaps[0].Code);
  Assert.AreEqual(2, mResult.Files);
  Assert.AreEqual(2, mResult.NextFile);
end;

procedure TRuleGapScanTests.FirstFileOutOfRangeIsHarmless;
var
  mRequest: TRuleGapScanRequest;
begin
  mRequest := Request([Message('E9999', cMain, 2)]);
  mRequest.FirstFile := -3;
  Assert.AreEqual(1, Integer(Length(TRuleGapScan.Run(mRequest).Gaps)));
  mRequest.FirstFile := 7;
  Assert.AreEqual(1, TRuleGapScan.Run(mRequest).NextFile, 'fertig');
end;

procedure TRuleGapScanTests.TimeLimitEndsAfterOneFile;
var
  mRequest: TRuleGapScanRequest;
  mResult: TRuleGapScanResult;
begin
  mRequest := Request([Message('E2010', cMain, 3), Message('E2010', cOther, 3)]);
  mRequest.MaxMilliseconds := 5;
  mRequest.Findings :=
    function(const AFileName, AText: string; out ACheck: TRuleGapCheck): Boolean
    begin
      ACheck := Default(TRuleGapCheck);
      Sleep(20);
      Result := True;
    end;
  mResult := TRuleGapScan.Run(mRequest);
  Assert.AreEqual(1, mResult.NextFile);
  Assert.AreEqual(2, mResult.Files);
  Assert.AreEqual(1, Integer(Length(mResult.Gaps)));
  Assert.AreEqual(cMain, mResult.Gaps[0].FileName);
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleGapScanTests);

end.
