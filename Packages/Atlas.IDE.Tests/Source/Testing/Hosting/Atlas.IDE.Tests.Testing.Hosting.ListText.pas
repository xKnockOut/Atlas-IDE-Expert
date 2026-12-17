/// <summary>Beschreibung und Prüfung einer Testliste für das Fenster „Atlas-Tests“, ohne VCL und Open Tools
/// API.</summary>
/// <remarks>
/// Beschreibung und Prüfung einer Testliste (#2167) für das Fenster
/// „Atlas-Tests“, ohne VCL und Open Tools API:
/// - Describe: Kopfzeile des Reiters, die Regeln einer dynamischen Liste mit
///   „und“ verbunden („Kategorie ist nicht Benchmark und Stand ist
///   fehlgeschlagen“), bzw. die Zahl der Einträge einer festen. Die Texte in
///   der Sprache der Oberfläche gibt der Aufrufer (TAtlasTestListTexts).
/// - Problem: was der Dialog vor dem Übernehmen meldet (Name fehlt oder ist
///   vergeben, dynamische Liste ohne Regel).
/// - Texts und Header: die Texte in der Sprache der Oberfläche und die ganze
///   Kopfzeile der Listenleiste (Beschreibung, Zahl der Tests, Ablage).
/// - AddRule, RemoveRule, Values und ProblemText: was der Dialog
///   (Atlas.IDE.Tests.Testing.Hosting.ListDialog) mit seinen Feldern tut (#3990).</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.ListText;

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
    /// <summary>Regel der Art AKind mit dem Wert AValue (ohne Leerzeichen am Rand) an AList anhängen; ein Stand
    /// muss einer aus ATexts.States sein (ohne Groß-/Kleinschreibung). False ohne gültigen Wert.</summary>
    class function AddRule(var AList: TAtlasTestList; AKind: TAtlasTestListRuleKind; const AValue: string;
      AExclude: Boolean; const ATexts: TAtlasTestListTexts): Boolean; static;
    /// <summary>Regel AIndex von AList entfernen; False ohne diese Regel.</summary>
    class function RemoveRule(var AList: TAtlasTestList; AIndex: Integer): Boolean; static;
    /// <summary>Werte zur Auswahl für AKind: die Stände, die Kategorien ACategories bzw. keine (Muster).</summary>
    class function Values(AKind: TAtlasTestListRuleKind; const ATexts: TAtlasTestListTexts;
      const ACategories: TArray<string>): TArray<string>; static;
    /// <summary>Meldung des Dialogs zu AProblem für die Liste AName; '' ohne Einwand.</summary>
    class function ProblemText(AProblem: TAtlasTestListProblem; const AName: string): string; static;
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

/// <summary>Index des Stands mit dem Text AValue in ATexts.States (ohne Groß-/Kleinschreibung), sonst -1.</summary>
function StateIndex(const AValue: string; const ATexts: TAtlasTestListTexts): Integer;
var
  mState: TAtlasTestListState;
begin
  for mState := Low(TAtlasTestListState) to High(TAtlasTestListState) do
  begin
    if SameText(ATexts.States[mState], AValue) then
    begin
      Exit(Ord(mState));
    end;
  end;
  Result := -1;
end;

class function TAtlasTestListText.AddRule(var AList: TAtlasTestList; AKind: TAtlasTestListRuleKind;
  const AValue: string; AExclude: Boolean; const ATexts: TAtlasTestListTexts): Boolean;
var
  mValue: string;
  mState: Integer;
  mRule: TAtlasTestListRule;
begin
  mValue := Trim(AValue);
  if mValue = '' then
  begin
    Exit(False);
  end;
  case AKind of
    TAtlasTestListRuleKind.State:
      begin
        mState := StateIndex(mValue, ATexts);
        if mState < 0 then
        begin
          Exit(False);
        end;
        mRule := TAtlasTestListRule.OfState(TAtlasTestListState(mState), AExclude);
      end;
    TAtlasTestListRuleKind.Category:
      mRule := TAtlasTestListRule.Category(mValue, AExclude);
  else
    mRule := TAtlasTestListRule.Pattern(mValue, AExclude);
  end;
  AList.Rules := AList.Rules + [mRule];
  Result := True;
end;

class function TAtlasTestListText.RemoveRule(var AList: TAtlasTestList; AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(AList.Rules));
  if Result then
  begin
    Delete(AList.Rules, AIndex, 1);
  end;
end;

class function TAtlasTestListText.Values(AKind: TAtlasTestListRuleKind; const ATexts: TAtlasTestListTexts;
  const ACategories: TArray<string>): TArray<string>;
var
  mState: TAtlasTestListState;
begin
  Result := nil;
  case AKind of
    TAtlasTestListRuleKind.State:
      for mState := Low(TAtlasTestListState) to High(TAtlasTestListState) do
      begin
        Result := Result + [ATexts.States[mState]];
      end;
    TAtlasTestListRuleKind.Category:
      Result := Copy(ACategories);
    TAtlasTestListRuleKind.Pattern:
      // Muster gibt der Benutzer frei ein.
      Result := nil;
  end;
end;

class function TAtlasTestListText.ProblemText(AProblem: TAtlasTestListProblem; const AName: string): string;
const
  cProblems: array[TAtlasTestListProblem] of TAtlasTestsHostingTextId = (TAtlasTestsHostingTextId.ListDialogOk,
    TAtlasTestsHostingTextId.ListDialogNameMissing, TAtlasTestsHostingTextId.ListDialogNameTaken,
    TAtlasTestsHostingTextId.ListDialogNoRule);
begin
  Result := '';
  if AProblem <> TAtlasTestListProblem.None then
  begin
    Result := TAtlasTestsHostingTexts.Fmt(cProblems[AProblem], [AName]);
  end;
end;

end.
