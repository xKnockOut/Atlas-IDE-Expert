unit Rules.BulkFixGuard.Tests;

// Wächter der Sammelkorrektur (#2612): Für jede Regel mit safeFix im Katalog wird das Beispiel „Mit Treffer“ als
// Unit geprüft und mit allen sicheren Korrekturen korrigiert (Profil strict, alle Regeln). Erzeugt die Korrektur
// einer Regel einen Treffer, dessen sichere Korrektur den ersten wieder auslöst, kehrt die Sammelkorrektur zu einem
// früheren Text zurück (Kreis) und der Test schlägt fehl: Ein neues Paar fällt beim Hinzufügen einer Regel auf,
// nicht beim Benutzer. Gefunden werden nur Paare, die sich an den Katalogbeispielen zeigen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleBulkFixGuardTests = class
  public
    [Test]
    procedure SafeFixesOfTheExamplesDoNotCycle;
    [Test]
    procedure MostExamplesCanBeVerified;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.BulkFix,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Pascal.Contract,
  Rules.Contract,
  Rules.Internals.Checker,
  Rules.Internals.Catalog,
  Rules.Internals.Builtin,
  Rules.Internals.BulkFixRules;

const
  cLineBreak = #13#10;
  cUnitHead = 'unit U;' + cLineBreak + cLineBreak + 'interface' + cLineBreak + cLineBreak + 'implementation' +
    cLineBreak + cLineBreak;
  cUnitEnd = cLineBreak + cLineBreak + 'end.' + cLineBreak;
  /// <summary>Auslassung in den Beispielen des Katalogs.</summary>
  cEllipsis = '…';
  /// <summary>Mindestens so viele Beispiele müssen sich als Unit prüfen lassen, sonst prüft der Wächter nichts.
  /// </summary>
  cMinVerified = 12;

function StrictSettings: TServerSettings;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Result := TConfigurationParser.Parse('{"profile":"strict"}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)), 'Konfiguration fehlerhaft');
end;

/// <summary>Beispiel mit Zeilenumbruch CRLF, ohne die Auslassungszeilen.</summary>
function ExampleOf(const ABad: string): string;
var
  mLine: string;
begin
  Result := '';
  for mLine in ABad.Replace(#13#10, #10).Split([#10]) do
  begin
    if Trim(mLine) <> cEllipsis then
    begin
      Result := Result + mLine + cLineBreak;
    end;
  end;
end;

/// <summary>Wege, aus dem Beispiel eine Unit zu machen: wie es ist, als Anweisungen einer Routine, als Deklarationen
/// im implementation-Teil.</summary>
function UnitsOf(const AExample: string): TArray<string>;
begin
  Result := TArray<string>.Create(AExample,
    cUnitHead + 'procedure Beispiel;' + cLineBreak + 'begin' + cLineBreak + AExample + 'end;' + cUnitEnd,
    cUnitHead + AExample + cUnitEnd);
end;

/// <summary>Meldet die Regel ARuleId etwas in AText (alle Regeln, Profil strict)?</summary>
function Reports(const ARuleId, AText: string; const ASettings: TServerSettings): Boolean;
var
  mFinding: TRuleFinding;
begin
  Result := False;
  for mFinding in TFileChecker.CheckText(BuiltinRules, ASettings, 'U.pas', AText) do
  begin
    if SameText(mFinding.RuleId, ARuleId) then
    begin
      Result := True;
    end;
  end;
end;

/// <summary>Unit zum Beispiel der Regel, in der sie meldet; '' ohne (das Beispiel ist nur ein Ausschnitt).</summary>
function UnitFor(const AEntry: TRuleCatalogEntry; const ASettings: TServerSettings): string;
var
  mText: string;
begin
  Result := '';
  for mText in UnitsOf(ExampleOf(AEntry.Bad)) do
  begin
    if (Result = '') and Reports(AEntry.Id, mText, ASettings) then
    begin
      Result := mText;
    end;
  end;
end;

/// <summary>Alle sicheren Korrekturen aller Regeln auf AText, wie "AtlasServer --check --fix all".</summary>
function FixAll(const AText: string; const ASettings: TServerSettings): TBulkFixFile;
var
  mOptions: TBulkFixOptions;
begin
  mOptions := TBulkFixOptions.Create(TArray<string>.Create(TBulkFixOptions.cAll), ASettings.FixMinConfidence,
    TRuleBulkFix.SafeRulesOf(TRuleCatalog.Shared.Entries));
  Result := TBulkFix.Run('U.pas', AText, mOptions, TRuleBulkFix.CheckWith(BuiltinRules, ASettings, 'U.pas',
    Default(TCheckProject), TPascalSource.Default), TBulkFix.SyntaxErrorsWith(TPascalSource.Default));
end;

{ TRuleBulkFixGuardTests }

procedure TRuleBulkFixGuardTests.SafeFixesOfTheExamplesDoNotCycle;
var
  mEntry: TRuleCatalogEntry;
  mSettings: TServerSettings;
  mText, mCycles: string;
begin
  mSettings := StrictSettings;
  mCycles := '';
  for mEntry in TRuleCatalog.Shared.Entries do
  begin
    mText := '';
    if mEntry.SafeFix then
    begin
      mText := UnitFor(mEntry, mSettings);
    end;
    if (mText <> '') and (FixAll(mText, mSettings).Cycle <> '') then
    begin
      mCycles := mCycles + Format('%s: %s; ', [mEntry.Id, FixAll(mText, mSettings).Cycle]);
    end;
  end;
  Assert.AreEqual('', mCycles, 'Korrekturen heben einander auf (Beispiel der Regel: Kreis)');
end;

procedure TRuleBulkFixGuardTests.MostExamplesCanBeVerified;
var
  mEntry: TRuleCatalogEntry;
  mSettings: TServerSettings;
  mVerified: Integer;
begin
  mSettings := StrictSettings;
  mVerified := 0;
  for mEntry in TRuleCatalog.Shared.Entries do
  begin
    if mEntry.SafeFix and (UnitFor(mEntry, mSettings) <> '') then
    begin
      Inc(mVerified);
    end;
  end;
  Assert.IsTrue(mVerified >= cMinVerified, Format('Nur %d Beispiele lassen sich als Unit prüfen', [mVerified]));
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleBulkFixGuardTests);

end.
