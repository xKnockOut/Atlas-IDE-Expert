/// <summary>Testlisten: Datentypen einer Liste und ihrer Regeln, die Ablauf und Fenster teilen.</summary>
/// <remarks>
/// Testlisten (#1641): Datentypen einer Liste und ihrer Regeln, die Ablauf und Fenster teilen.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Lists;

interface

{$SCOPEDENUMS ON}

type
  TAtlasTestListRuleKind = (Category, Pattern, State);

  TAtlasTestListState = (Failed, NotRun, Stale);

  /// <summary>Ablage einer Liste: in atlas.json des Projekts (für das Team) oder nur für diesen Benutzer.</summary>
  TAtlasTestListStore = (Project, Personal);

  TAtlasTestListRule = record
    Kind: TAtlasTestListRuleKind;
    /// <summary>Kategorie bzw. Muster; bei State leer.</summary>
    Value: string;
    State: TAtlasTestListState;
    /// <summary>„ist nicht“ bzw. „passt nicht“.</summary>
    Exclude: Boolean;
    /// <summary>Regel für die Kategorie AName; AExclude = Tests der Kategorie ausschließen.</summary>
    class function Category(const AName: string; AExclude: Boolean): TAtlasTestListRule; static;
    /// <summary>Regel für das Namensmuster APattern; AExclude = passende Tests ausschließen.</summary>
    class function Pattern(const APattern: string; AExclude: Boolean): TAtlasTestListRule; static;
    /// <summary>Regel für den Zustand AState; AExclude = Tests in diesem Zustand ausschließen.</summary>
    class function OfState(AState: TAtlasTestListState; AExclude: Boolean): TAtlasTestListRule; static;
  end;

  TAtlasTestList = record
    Name: string;
    Store: TAtlasTestListStore;
    /// <summary>Regeln einer dynamischen Liste; leer bei einer festen.</summary>
    Rules: TArray<TAtlasTestListRule>;
    /// <summary>Namen einer festen Liste: Unit, Unit.Fixture, Unit.Fixture.Methode oder voller Name eines Falls.
    /// </summary>
    Tests: TArray<string>;
    /// <summary>Ist die Liste dynamisch (durch Regeln bestimmt statt fester Namen)?</summary>
    function IsDynamic: Boolean;
  end;

  TAtlasTestLists = TArray<TAtlasTestList>;

implementation

{ Methoden }

class function TAtlasTestListRule.Category(const AName: string; AExclude: Boolean): TAtlasTestListRule;
begin
  Result := Default(TAtlasTestListRule);
  Result.Kind := TAtlasTestListRuleKind.Category;
  Result.Value := AName;
  Result.Exclude := AExclude;
end;

class function TAtlasTestListRule.Pattern(const APattern: string; AExclude: Boolean): TAtlasTestListRule;
begin
  Result := Default(TAtlasTestListRule);
  Result.Kind := TAtlasTestListRuleKind.Pattern;
  Result.Value := APattern;
  Result.Exclude := AExclude;
end;

class function TAtlasTestListRule.OfState(AState: TAtlasTestListState; AExclude: Boolean): TAtlasTestListRule;
begin
  Result := Default(TAtlasTestListRule);
  Result.Kind := TAtlasTestListRuleKind.State;
  Result.State := AState;
  Result.Exclude := AExclude;
end;

function TAtlasTestList.IsDynamic: Boolean;
begin
  Result := Length(Rules) > 0;
end;

end.
