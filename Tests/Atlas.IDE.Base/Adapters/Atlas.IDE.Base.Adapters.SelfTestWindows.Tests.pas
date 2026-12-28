unit Atlas.IDE.Base.Adapters.SelfTestWindows.Tests;

// Prüfpunkt window.rows (Atlas.IDE.Base.Adapters.SelfTestWindows, #4381): Zahl der Zeilen als Text, „nicht bereit“ ohne
// Kennung und solange das Fenster nicht zu sehen ist.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.SelfTest;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasSelfTestWindowsTests = class
  private
    /// <summary>Liest window.rows; das Fenster „Shown“ ist zu sehen und hat ARows Zeilen.</summary>
    function ReadRows(const AWindow: string; ARows: Integer): TAtlasSelfTestValue;
  public
    /// <summary>Ein sichtbares Fenster nennt seine Zeilen, auch null.</summary>
    [Test]
    procedure ShownWindowTellsItsRows;
    /// <summary>Ein Fenster, das nicht zu sehen ist, und eine leere Kennung sind nicht bereit.</summary>
    [Test]
    procedure HiddenWindowIsNotReady;
    /// <summary>Ohne Zählfunktion ist der Wert nicht bereit.</summary>
    [Test]
    procedure WithoutCounterNotReady;
  end;

implementation

uses
  Atlas.IDE.Base.Adapters.SelfTestWindows;

/// <summary>Zählfunktion: Nur „Shown“ ist zu sehen und hat ARows Zeilen.</summary>
function CounterOf(ARows: Integer): TAtlasSelfTestCountRows;
begin
  Result :=
    function(const AWindow: string; out AFound: Integer): Boolean
    begin
      AFound := ARows;
      Result := AWindow = 'Shown';
    end;
end;

{ TAtlasSelfTestWindowsTests }

function TAtlasSelfTestWindowsTests.ReadRows(const AWindow: string; ARows: Integer): TAtlasSelfTestValue;
var
  mSource: IAtlasSelfTestSource;
  mProbes: TArray<TAtlasSelfTestProbe>;
begin
  mSource := TAtlasSelfTestWindows.Create(CounterOf(ARows));
  mProbes := mSource.Probes;
  Assert.AreEqual(1, Integer(Length(mProbes)));
  Assert.AreEqual('window.rows', mProbes[0].Id);
  Result := mProbes[0].Read(AWindow);
end;

procedure TAtlasSelfTestWindowsTests.ShownWindowTellsItsRows;
var
  mValue: TAtlasSelfTestValue;
begin
  mValue := ReadRows('Shown', 1700);
  Assert.IsTrue(mValue.Ready);
  Assert.IsFalse(mValue.IsList);
  Assert.AreEqual('1700', mValue.Text);
  mValue := ReadRows('Shown', 0);
  Assert.IsTrue(mValue.Ready);
  Assert.AreEqual('0', mValue.Text);
end;

procedure TAtlasSelfTestWindowsTests.HiddenWindowIsNotReady;
var
  mValue: TAtlasSelfTestValue;
begin
  mValue := ReadRows('Hidden', 5);
  Assert.IsFalse(mValue.Ready);
  Assert.AreEqual('', mValue.Text);
  mValue := ReadRows('', 5);
  Assert.IsFalse(mValue.Ready);
end;

procedure TAtlasSelfTestWindowsTests.WithoutCounterNotReady;
var
  mSource: IAtlasSelfTestSource;
  mValue: TAtlasSelfTestValue;
begin
  mSource := TAtlasSelfTestWindows.Create(nil);
  mValue := mSource.Probes[0].Read('Shown');
  Assert.IsFalse(mValue.Ready);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelfTestWindowsTests);

end.
