/// <summary>Tests zu den angemeldeten Abschnitten von atlas.json und ihren Werten in TServerSettings.</summary>
unit Atlas.Common.Configuration.Sections.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zu TConfigurationSections und TConfigurationPart.</summary>
  [TestFixture]
  TConfigurationSectionsTests = class
  public
    /// <summary>Ein abgelegter Wert kommt unverändert zurück; ohne Abschnitt gibt es die Leerwerte und False.</summary>
    [Test]
    procedure ReturnsStoredValue;
    /// <summary>Zwei Abschnitte stören sich nicht; der zweite Stand eines Abschnitts ersetzt den ersten.</summary>
    [Test]
    procedure KeepsSectionsApart;
    /// <summary>Kopien der Einstellungen sehen spätere Änderungen nicht.</summary>
    [Test]
    procedure CopiesAreIndependent;
    /// <summary>Ein Abschnitt mit anderem Typ ist ein Programmierfehler und fällt sofort auf.</summary>
    [Test]
    procedure RejectsForeignType;
    /// <summary>Denselben Schlüssel kann nur ein Feature anmelden.</summary>
    [Test]
    procedure RejectsSecondRegistration;
    /// <summary>Schlüssel aus dem Schema ohne angemeldeten Abschnitt meldet der Parser nicht, Tippfehler
    /// schon.</summary>
    [Test]
    procedure ReportsOnlyKeysOutsideTheSchema;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections;

type
  /// <summary>Werte eines erdachten Abschnitts.</summary>
  TSample = record
    Name: string;
    Items: TArray<string>;
  end;

  /// <summary>Zweiter Typ, der nicht zum Abschnitt passt.</summary>
  TOther = record
    Count: Integer;
  end;

/// <summary>TSample mit AName und einem Eintrag.</summary>
function Sample(const AName: string): TSample;
begin
  Result.Name := AName;
  Result.Items := TArray<string>.Create(AName);
end;

{ TConfigurationSectionsTests }

procedure TConfigurationSectionsTests.ReturnsStoredValue;
var
  mSettings: TServerSettings;
  mValue: TSample;
begin
  mSettings := TServerSettings.Default;
  Assert.IsFalse(TConfigurationPart<TSample>.TryGet(mSettings, 'probe', mValue));
  Assert.AreEqual('', mValue.Name);
  TConfigurationPart<TSample>.Put(mSettings, 'probe', Sample('a'));
  Assert.IsTrue(TConfigurationPart<TSample>.TryGet(mSettings, 'probe', mValue));
  Assert.AreEqual('a', mValue.Name);
  Assert.AreEqual(1, Integer(Length(mValue.Items)));
end;

procedure TConfigurationSectionsTests.KeepsSectionsApart;
var
  mSettings: TServerSettings;
  mValue: TSample;
begin
  mSettings := TServerSettings.Default;
  TConfigurationPart<TSample>.Put(mSettings, 'eins', Sample('a'));
  TConfigurationPart<TSample>.Put(mSettings, 'zwei', Sample('b'));
  TConfigurationPart<TSample>.Put(mSettings, 'eins', Sample('c'));
  Assert.AreEqual(2, Integer(Length(mSettings.Parts)));
  TConfigurationPart<TSample>.TryGet(mSettings, 'eins', mValue);
  Assert.AreEqual('c', mValue.Name);
  TConfigurationPart<TSample>.TryGet(mSettings, 'zwei', mValue);
  Assert.AreEqual('b', mValue.Name);
end;

procedure TConfigurationSectionsTests.CopiesAreIndependent;
var
  mSettings, mCopy: TServerSettings;
  mValue: TSample;
begin
  mSettings := TServerSettings.Default;
  TConfigurationPart<TSample>.Put(mSettings, 'probe', Sample('alt'));
  mCopy := mSettings;
  TConfigurationPart<TSample>.Put(mSettings, 'probe', Sample('neu'));
  TConfigurationPart<TSample>.TryGet(mCopy, 'probe', mValue);
  Assert.AreEqual('alt', mValue.Name);
end;

procedure TConfigurationSectionsTests.RejectsForeignType;
var
  mSettings: TServerSettings;
begin
  mSettings := TServerSettings.Default;
  TConfigurationPart<TSample>.Put(mSettings, 'probe', Sample('a'));
  Assert.WillRaise(
    procedure
    var
      mValue: TOther;
    begin
      TConfigurationPart<TOther>.TryGet(mSettings, 'probe', mValue);
    end, EInvalidCast);
end;

procedure TConfigurationSectionsTests.RejectsSecondRegistration;
var
  mSection: TConfigurationSection;
  mCount: Integer;
begin
  mCount := Length(TConfigurationSections.All);
  mSection := Default(TConfigurationSection);
  // Vom Feature Mcp angemeldet; fehlt es in einem Testlauf, meldet der Test den Abschnitt selbst an.
  mSection.Section := 'mcp';
  if mCount = 0 then
  begin
    TConfigurationSections.Add(mSection);
    mCount := 1;
  end;
  Assert.WillRaise(
    procedure
    begin
      TConfigurationSections.Add(mSection);
    end, EConfigurationSection);
  Assert.AreEqual(mCount, Integer(Length(TConfigurationSections.All)));
end;

procedure TConfigurationSectionsTests.ReportsOnlyKeysOutsideTheSchema;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  TConfigurationParser.Parse('{"mcp": {}, "mpc": {}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsFalse(mIssues[0].IsError);
  Assert.Contains(mIssues[0].Message, 'mpc');
end;

initialization
  TDUnitX.RegisterTestFixture(TConfigurationSectionsTests);

end.
