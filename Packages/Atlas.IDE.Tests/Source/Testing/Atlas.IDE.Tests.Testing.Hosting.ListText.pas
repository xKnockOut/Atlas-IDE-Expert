unit Atlas.IDE.Tests.Testing.Hosting.ListText;

// Beschreibung und Prüfung einer Testliste (#2167) für das Fenster
// „Atlas-Tests“, ohne VCL und Open Tools API:
// - Describe: Kopfzeile des Reiters, die Regeln einer dynamischen Liste mit
//   „und“ verbunden („Kategorie ist nicht Benchmark und Stand ist
//   fehlgeschlagen“), bzw. die Zahl der Einträge einer festen. Die Texte in
//   der Sprache der Oberfläche gibt der Aufrufer (TAtlasTestListTexts).
// - Problem: was der Dialog vor dem Übernehmen meldet (Name fehlt oder ist
//   vergeben, dynamische Liste ohne Regel).
// - Texts und Header: die Texte in der Sprache der Oberfläche und die ganze
//   Kopfzeile der Listenleiste (Beschreibung, Zahl der Tests, Ablage).

interface

uses
  Atlas.IDE.Tests.Testing.Contract.Lists;

type
{$SCOPEDENUMS ON}
  /// <summary>Einwand gegen eine Liste im Dialog.</summary>
  TAtlasTestListProblem = (None, NameMissing, NameTaken, NoRule);
{$SCOPEDENUMS OFF}

  /// <summary>Texte der Beschreibung; %s bzw. %d wie angegeben.</summary>
  TAtlasTestListTexts = record
    /// <summary>Je Regelart [trifft zu, trifft nicht zu], mit %s für Kategorie, Muster bzw. Stand.</summary>
    Rules: array[TAtlasTestListRuleKind, Boolean] of string;
    States: array[TAtlasTestListState] of string;
    /// <summary>Verbindet zwei Regeln (mit Leerzeichen).</summary>
    AndText: string;
    /// <summary>Feste Liste, %d Einträge.</summary>
    Fixed: string;
  end;

  TAtlasTestListText = class
  public
    /// <summary>Regel ARule als Text.</summary>
    class function RuleText(const ARule: TAtlasTestListRule; const ATexts: TAtlasTestListTexts): string; static;
    /// <summary>Regeln bzw. Zahl der Einträge von AList.</summary>
    class function Describe(const AList: TAtlasTestList; const ATexts: TAtlasTestListTexts): string; static;
    /// <summary>Einwand gegen AList: Name leer bzw. unter ATaken (ohne Groß-/Kleinschreibung; die Namen der
    /// anderen Listen), dynamisch (ADynamic) ohne Regel.</summary>
    class function Problem(const AList: TAtlasTestList; ADynamic: Boolean;
      const ATaken: TArray<string>): TAtlasTestListProblem; static;
    /// <summary>Texte der Beschreibung in der Sprache der Oberfläche.</summary>
    class function Texts: TAtlasTestListTexts; static;
    /// <summary>Kopfzeile der Listenleiste: Beschreibung, AInList von ATotal Tests und Ablage.</summary>
    class function Header(const AList: TAtlasTestList; AInList, ATotal: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Hosting.Texts;

{ TAtlasTestListText }

class function TAtlasTestListText.RuleText(const ARule: TAtlasTestListRule; const ATexts: TAtlasTestListTexts): string;
var
  mValue: string;
begin
  mValue := ARule.Value;
  if ARule.Kind = TAtlasTestListRuleKind.State then
  begin
    mValue := ATexts.States[ARule.State];
  end;
  Result := Format(ATexts.Rules[ARule.Kind, ARule.Exclude], [mValue]);
end;

class function TAtlasTestListText.Describe(const AList: TAtlasTestList; const ATexts: TAtlasTestListTexts): string;
var
  mRule: TAtlasTestListRule;
begin
  if not AList.IsDynamic then
  begin
    Exit(Format(ATexts.Fixed, [Length(AList.Tests)]));
  end;
  Result := '';
  for mRule in AList.Rules do
  begin
    if Result <> '' then
    begin
      Result := Result + ATexts.AndText;
    end;
    Result := Result + RuleText(mRule, ATexts);
  end;
end;

class function TAtlasTestListText.Problem(const AList: TAtlasTestList; ADynamic: Boolean;
  const ATaken: TArray<string>): TAtlasTestListProblem;
var
  mName: string;
begin
  if Trim(AList.Name) = '' then
  begin
    Exit(TAtlasTestListProblem.NameMissing);
  end;
  for mName in ATaken do
  begin
    if SameText(Trim(mName), Trim(AList.Name)) then
    begin
      Exit(TAtlasTestListProblem.NameTaken);
    end;
  end;
  Result := TAtlasTestListProblem.None;
  if ADynamic and (Length(AList.Rules) = 0) then
  begin
    Result := TAtlasTestListProblem.NoRule;
  end;
end;


class function TAtlasTestListText.Texts: TAtlasTestListTexts;
begin
  Result := Default(TAtlasTestListTexts);
  Result.Rules[TAtlasTestListRuleKind.Category, False] :=
    TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsCategoryIs);
  Result.Rules[TAtlasTestListRuleKind.Category, True] :=
    TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsCategoryIsNot);
  Result.Rules[TAtlasTestListRuleKind.Pattern, False] :=
    TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsUnitMatches);
  Result.Rules[TAtlasTestListRuleKind.Pattern, True] :=
    TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsUnitMatchesNot);
  Result.Rules[TAtlasTestListRuleKind.State, False] :=
    TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsStateIs);
  Result.Rules[TAtlasTestListRuleKind.State, True] :=
    TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsStateIsNot);
  Result.States[TAtlasTestListState.Failed] := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsStateFailed);
  Result.States[TAtlasTestListState.NotRun] := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsStateNotRun);
  Result.States[TAtlasTestListState.Stale] := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsStateStale);
  Result.AndText := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsAnd);
  Result.Fixed := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsFixed);
end;

class function TAtlasTestListText.Header(const AList: TAtlasTestList; AInList, ATotal: Integer): string;
const
  cStores: array[TAtlasTestListStore] of TAtlasTestsHostingTextId = (TAtlasTestsHostingTextId.ListsStoreProject,
    TAtlasTestsHostingTextId.ListsStorePersonal);
begin
  Result := Describe(AList, Texts) + ' · ' + TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.ListsCount,
    [AInList, ATotal]) +
    ' · ' + TAtlasTestsHostingTexts.Text(cStores[AList.Store]);
end;

end.
