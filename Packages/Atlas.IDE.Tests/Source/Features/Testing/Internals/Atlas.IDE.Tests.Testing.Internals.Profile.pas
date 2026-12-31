/// <summary>Abschnitt „Tests“ des Reiters „Atlas“ ohne VCL: je Methode Zahl und Stand ihrer Tests.</summary>
/// <remarks>
/// Abschnitt „Tests“ des Reiters „Atlas“ (#2654), ohne VCL und OTA: aus der Antwort von atlas/coveredBy (#1778) je
/// Methode eine Zeile mit Zahl und Stand ihrer Tests (Zeichen wie an der Marke: bestanden, fehlgeschlagen, ohne Test
/// ein Hinweis); Titel „Tests (n von m Methoden getestet)“. Doppelklick springt an den Kopf der Methode, der Knopf
/// führt alle Tests der Unit aus. Testunits und fehlende Antworten bekommen einen Hinweis.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Profile;

interface

uses
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.CoveredBy;

type
  TAtlasTestsProfile = record
  public const
    cSectionId = 'tests';
    cOrder = 30;
  public
    /// <summary>Block zu AUnit; ATallies: Stand der Tests je Methode (gleicher Index wie AUnit.Methods).</summary>
    class function Block(const AUnit: TAtlasCoveredUnit; const ATallies: TArray<TAtlasTestTally>;
      AAnswered: Boolean): TAtlasUnitProfileBlock; static;
    /// <summary>Zeichen zum Stand: fehlgeschlagen, alle bestanden (nicht veraltet), ohne Test Hinweis, sonst keins.
    /// </summary>
    class function MarkOf(const ATally: TAtlasTestTally): TAtlasUnitProfileMark; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Language;

type
{$SCOPEDENUMS ON}
  TProfileText = (Title, NoServer, TestUnit, NoMethods, Incomplete, NoTest, OneTest, ManyTests, Passed, Failed,
    NotRun, RunAll);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TProfileText] of TAtlasUiText = (
    (De: 'Tests (%d von %d Methoden getestet)'; En: 'Tests (%d of %d methods tested)'),
    (De: 'Keine Antwort des Atlas-Servers.'; En: 'No answer from the Atlas server.'),
    (De: 'Die Unit ist eine Testunit; den Stand zeigt der Test-Explorer.';
     En: 'The unit is a test unit; the Test Explorer shows its state.'),
    (De: 'Keine Methoden.'; En: 'No methods.'),
    (De: 'Unvollständig: Der Server stieß an eine Grenze, es können Tests fehlen.';
     En: 'Incomplete: the server hit a limit, tests may be missing.'),
    (De: 'kein Test'; En: 'no test'),
    (De: '1 Test'; En: '1 test'),
    (De: '%d Tests'; En: '%d tests'),
    (De: 'bestanden'; En: 'passed'),
    (De: 'fehlgeschlagen'; En: 'failed'),
    (De: 'nicht gelaufen'; En: 'not run'),
    (De: 'Tests der Unit ausführen'; En: 'Run the unit''s tests'));

function CountText(ATests: Integer): string;
begin
  case TAtlasCoveredBy.CountOf(ATests) of
    TAtlasCoveredByCount.None:
      Result := cTexts[TProfileText.NoTest].Text;
    TAtlasCoveredByCount.One:
      Result := cTexts[TProfileText.OneTest].Text;
  else
    Result := cTexts[TProfileText.ManyTests].Fmt([ATests]);
  end;
end;

function StateText(const ATally: TAtlasTestTally): string;
begin
  Result := cTexts[TProfileText.NotRun].Text;
  if ATally.Failed > 0 then
  begin
    Result := cTexts[TProfileText.Failed].Text;
  end
  else if (ATally.Ran > 0) and (ATally.Passed = ATally.Ran) then
  begin
    Result := cTexts[TProfileText.Passed].Text;
  end;
end;

function MethodItem(const AMethod: TAtlasCoveredMethod; const ATally: TAtlasTestTally): TAtlasUnitProfileItem;
var
  mDetail: string;
begin
  mDetail := CountText(Length(AMethod.Tests));
  if AMethod.Tests <> nil then
  begin
    mDetail := mDetail + ' · ' + StateText(ATally);
  end;
  Result := TAtlasUnitProfileItem.Create(AMethod.Name, mDetail, TAtlasTestsProfile.MarkOf(ATally), '', AMethod.Line,
    AMethod.Character);
end;

{ TAtlasTestsProfile }

class function TAtlasTestsProfile.MarkOf(const ATally: TAtlasTestTally): TAtlasUnitProfileMark;
begin
  Result := TAtlasUnitProfileMark.None;
  if ATally.Total = 0 then
  begin
    Result := TAtlasUnitProfileMark.Hint;
  end
  else if ATally.Failed > 0 then
  begin
    Result := TAtlasUnitProfileMark.Failed;
  end
  else if (ATally.Passed = ATally.Total) and (ATally.Stale = 0) then
  begin
    Result := TAtlasUnitProfileMark.Passed;
  end;
end;

class function TAtlasTestsProfile.Block(const AUnit: TAtlasCoveredUnit; const ATallies: TArray<TAtlasTestTally>;
  AAnswered: Boolean): TAtlasUnitProfileBlock;
var
  mIndex: Integer;
  mTally: TAtlasTestTally;
begin
  Result := Default(TAtlasUnitProfileBlock);
  Result.Title := cTexts[TProfileText.Title].Fmt([AUnit.Tested, Length(AUnit.Methods)]);
  if not AAnswered then
  begin
    Result.Summary := cTexts[TProfileText.NoServer].Text;
    Exit;
  end;
  if AUnit.IsTestUnit then
  begin
    Result.Summary := cTexts[TProfileText.TestUnit].Text;
    Exit;
  end;
  if AUnit.Methods = nil then
  begin
    Result.Summary := cTexts[TProfileText.NoMethods].Text;
    Exit;
  end;
  if AUnit.Incomplete then
  begin
    Result.Summary := cTexts[TProfileText.Incomplete].Text;
  end;
  if AUnit.AllTests <> nil then
  begin
    Result.ActionCaption := cTexts[TProfileText.RunAll].Text;
  end;
  SetLength(Result.Items, Length(AUnit.Methods));
  for mIndex := 0 to High(AUnit.Methods) do
  begin
    mTally := Default(TAtlasTestTally);
    if mIndex < Length(ATallies) then
    begin
      mTally := ATallies[mIndex];
    end;
    Result.Items[mIndex] := MethodItem(AUnit.Methods[mIndex], mTally);
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Tests.Testing.Internals.Profile', cTexts);

end.
