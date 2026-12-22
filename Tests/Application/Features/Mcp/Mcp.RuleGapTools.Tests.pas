unit Mcp.RuleGapTools.Tests;

// Tests für das MCP-Werkzeug find_rule_gaps (#3933): Meldungen eines Delphi-Baus gegen die Befunde der Prüfregeln an
// derselben Stelle, Meldungen außerhalb des Arbeitsordners, Speicher aus --rule-gaps-store, Formate und Fehler.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts,
  Mcp.RuleGapTools;

type
  [TestFixture]
  TMcpRuleGapToolsTests = class
  private
    FLanguage: TTextLanguage;
    function Request: TMcpRuleGapRequest;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Meldung ohne Befund ist eine Lücke; gedeckte und ausgenommene Meldungen nicht.</summary>
    [Test]
    procedure NamesUncoveredMessageOnly;
    /// <summary>Meldungen zu Dateien außerhalb des Arbeitsordners werden nicht verglichen und gezählt.</summary>
    [Test]
    procedure SkipsFilesOutsideTheWorkspace;
    /// <summary>Speicher: ältere Lücken bleiben, solche über 90 Tage fallen weg, die neuen kommen dazu.</summary>
    [Test]
    procedure MergesStoredGaps;
    /// <summary>json im Format des Speichers, markdown als Issue-Entwurf je Code.</summary>
    [Test]
    procedure WritesJsonAndMarkdown;
    /// <summary>Ohne Meldungen und Speicher oder mit unbekanntem Format: Werkzeugfehler.</summary>
    [Test]
    procedure RejectsBadArguments;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.RuleGaps,
  Atlas.Common.Compiler.RuleGapReport,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Index.Contract,
  Mcp.Contract,
  Mcp.Contract.TextChecks,
  Mcp.Server;

const
  cRoot = 'Projekt';
  cUnit = 'unit Gappy;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10'Rest hinter dem Ende'#13#10;
  cRule = 'text-after-final-end';

type
  /// <summary>Prüfung mit einem festen Befund cRule in Zeile 5 jeder Datei.</summary>
  TFixedChecks = class(TInterfacedObject, IMcpTextChecks)
  public
    function Check(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    function CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>; const AFileName, ARelativePath,
      AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
    function Actions(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings;
      const ARange: TTextRange): TArray<TCodeAction>;
  end;

function TFixedChecks.Check(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
  TArray<TRuleFinding>;
begin
  SetLength(Result, 1);
  Result[0] := Default(TRuleFinding);
  Result[0].RuleId := cRule;
  Result[0].Range.StartPos.Line := 4;
end;

function TFixedChecks.CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>; const AFileName,
  ARelativePath, AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  Result := Check(AFileName, ARelativePath, AText, ASettings);
end;

function TFixedChecks.Actions(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings;
  const ARange: TTextRange): TArray<TCodeAction>;
begin
  Result := nil;
end;

function Message(const ACode, AFileName: string; ALine: Integer): TCompilerExplainMessage;
begin
  Result := Default(TCompilerExplainMessage);
  Result.Code := ACode;
  Result.Text := ACode + ' Meldung';
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

function StoredGap(const ACode: string; AAgeDays: Integer): TRuleGap;
begin
  Result := Default(TRuleGap);
  Result.Code := ACode;
  Result.Text := ACode + ' alt';
  Result.FileName := 'Alt.pas';
  Result.Line := 1;
  Result.Date := IncDay(EncodeDate(2026, 12, 18), -AAgeDays);
end;

{ TMcpRuleGapToolsTests }

procedure TMcpRuleGapToolsTests.Setup;
begin
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TMcpRuleGapToolsTests.TearDown;
begin
  TAtlasLocale.Use(FLanguage);
end;

function TMcpRuleGapToolsTests.Request: TMcpRuleGapRequest;
var
  mChecks: IMcpTextChecks;
begin
  Result := Default(TMcpRuleGapRequest);
  // Erst in eine Variable: direkt als const-Parameter gäbe Delphi das Objekt nie frei.
  mChecks := TFixedChecks.Create;
  Result.Scope := TMcpRuleScope.Checking(mChecks, Default(TServerSettings), cRoot);
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cUnit;
      Result := SameText(ExtractFileName(AFileName), 'Gappy.pas');
    end;
  Result.Rules :=
    function(const ACode: string): TArray<string>
    begin
      Result := nil;
      if SameText(ACode, 'W1011') then
      begin
        Result := [cRule];
      end;
    end;
  Result.DelphiVersion := '12';
  Result.Now := EncodeDate(2026, 12, 18);
end;

procedure TMcpRuleGapToolsTests.NamesUncoveredMessageOnly;
var
  mRequest: TMcpRuleGapRequest;
  mText: string;
begin
  mRequest := Request;
  mRequest.Messages := [Message('W1011', 'Gappy.pas', 5), Message('H2077', 'Gappy.pas', 3),
    Message('F2613', 'Gappy.pas', 1)];
  mText := TMcpRuleGapTools.Answer(mRequest);
  Assert.Contains(mText, 'H2077');
  Assert.Contains(mText, 'Gappy.pas:3');
  Assert.DoesNotContain(mText, 'W1011', 'gedeckt durch ' + cRule);
  Assert.DoesNotContain(mText, 'F2613', 'ausgenommen');
end;

procedure TMcpRuleGapToolsTests.SkipsFilesOutsideTheWorkspace;
var
  mRequest: TMcpRuleGapRequest;
  mText: string;
begin
  mRequest := Request;
  mRequest.Messages := [Message('H2077', 'System.SysUtils.pas', 3), Message('H2077', 'Gappy.pas', 3)];
  mText := TMcpRuleGapTools.Answer(mRequest);
  Assert.Contains(mText, 'Gappy.pas:3');
  Assert.DoesNotContain(mText, 'System.SysUtils.pas:3');
  Assert.Contains(mText, '1 Meldungen außerhalb des Arbeitsordners');
end;

procedure TMcpRuleGapToolsTests.MergesStoredGaps;
var
  mRequest: TMcpRuleGapRequest;
  mGaps: TArray<TRuleGap>;
begin
  mRequest := Request;
  mRequest.Messages := [Message('H2077', 'Gappy.pas', 3)];
  mRequest.StoreText := TRuleGapReport.Json([StoredGap('E2010', 10), StoredGap('E2250', 91)]);
  mRequest.Format := 'json';
  mGaps := TRuleGapReport.Parse(TMcpRuleGapTools.Answer(mRequest));
  Assert.AreEqual(2, Integer(Length(mGaps)));
  Assert.AreEqual('E2010', mGaps[0].Code);
  Assert.AreEqual('H2077', mGaps[1].Code);
  Assert.AreEqual('12', mGaps[1].DelphiVersion);
  // Nur der Speicher, ohne Meldungen: lesender Zugriff auf die gesammelten Lücken.
  mRequest.Messages := nil;
  Assert.AreEqual(1, Integer(Length(TRuleGapReport.Parse(TMcpRuleGapTools.Answer(mRequest)))));
end;

procedure TMcpRuleGapToolsTests.WritesJsonAndMarkdown;
var
  mRequest: TMcpRuleGapRequest;
  mText: string;
begin
  mRequest := Request;
  mRequest.Messages := [Message('H2077', 'Gappy.pas', 3), Message('E2003', 'Gappy.pas', 2)];
  mRequest.Format := 'markdown';
  mText := TMcpRuleGapTools.Answer(mRequest);
  Assert.Contains(mText, 'H2077');
  Assert.Contains(mText, 'E2003');
  Assert.Contains(mText, '```pascal');
  mRequest.Format := 'json';
  Assert.AreEqual(2, Integer(Length(TRuleGapReport.Parse(TMcpRuleGapTools.Answer(mRequest)))));
end;

procedure TMcpRuleGapToolsTests.RejectsBadArguments;
var
  mRequest: TMcpRuleGapRequest;
begin
  mRequest := Request;
  Assert.WillRaise(
    procedure
    begin
      TMcpRuleGapTools.Answer(mRequest);
    end, EMcpToolError);
  mRequest.Messages := [Message('H2077', 'Gappy.pas', 3)];
  mRequest.Format := 'xml';
  Assert.WillRaise(
    procedure
    begin
      TMcpRuleGapTools.Answer(mRequest);
    end, EMcpToolError);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpRuleGapToolsTests);

end.
