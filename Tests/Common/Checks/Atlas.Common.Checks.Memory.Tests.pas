unit Atlas.Common.Checks.Memory.Tests;

// Gedächtnis der Prüfregeln (TCheckMemory): Ein Wert kommt mit demselben
// Fingerabdruck wieder, mit einem anderen nicht; ohne Fingerabdruck wird nichts
// gemerkt; über der Höchstzahl fällt der am längsten ungenutzte weg; Ablegen
// ersetzt einen vorhandenen Wert. Das Gedächtnis eines Laufs (TCheckRunMemory,
// #3957) hält je Schlüssel so viele Werte, wie abgelegt wurden, und sagt den
// Regeln, dass keine Datei wiederkommt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCheckMemoryKeepTests = class
  public
    [Test]
    procedure SameFingerprintGivesValueBack;
    [Test]
    procedure OtherFingerprintDropsValue;
    [Test]
    procedure EmptyFingerprintKeepsNothing;
    [Test]
    procedure OldestFallsAwayAboveMaximum;
    [Test]
    procedure KeepReplacesValue;
    [Test]
    procedure RunMemoryKeepsOneValuePerThread;
    [Test]
    procedure RunMemoryIgnoresOtherFingerprint;
    [Test]
    procedure OnlyRunMemoryChecksFilesOnce;
    /// <summary>P-07: Ein gemeinsamer Wert entsteht einmal und wird nicht verdrängt.</summary>
    [Test]
    procedure SharedValueIsCreatedOnceAndStays;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Checks.Memory;

/// <summary>Merkwert mit Text.</summary>
function Note(const AText: string): TStringList;
begin
  Result := TStringList.Create;
  Result.Add(AText);
end;

/// <summary>Text des Merkwerts AValue ('' für nil); gibt ihn frei.</summary>
function TextOf(AValue: TObject): string;
begin
  Result := '';
  if AValue <> nil then
  begin
    Result := (AValue as TStringList)[0];
    AValue.Free;
  end;
end;

{ TCheckMemoryKeepTests }

procedure TCheckMemoryKeepTests.SameFingerprintGivesValueBack;
var
  mMemory: ICheckMemory;
begin
  mMemory := TCheckMemory.Create;
  mMemory.Keep('rule:A.PAS', 'f1', Note('eins'));
  Assert.AreEqual('eins', TextOf(mMemory.Take('rule:A.PAS', 'f1')));
  // Herausgenommen: Ein zweites Take findet nichts, bis der Wert zurückgelegt ist.
  Assert.AreEqual('', TextOf(mMemory.Take('rule:A.PAS', 'f1')));
end;

procedure TCheckMemoryKeepTests.OtherFingerprintDropsValue;
var
  mMemory: ICheckMemory;
begin
  mMemory := TCheckMemory.Create;
  mMemory.Keep('rule:A.PAS', 'f1', Note('eins'));
  Assert.AreEqual('', TextOf(mMemory.Take('rule:A.PAS', 'f2')));
  // Verworfen, nicht nur übergangen.
  Assert.AreEqual('', TextOf(mMemory.Take('rule:A.PAS', 'f1')));
  Assert.AreEqual('', TextOf(mMemory.Take('rule:B.PAS', 'f1')));
end;

procedure TCheckMemoryKeepTests.EmptyFingerprintKeepsNothing;
var
  mMemory: TCheckMemory;
  mHold: ICheckMemory;
begin
  mMemory := TCheckMemory.Create;
  mHold := mMemory;
  mHold.Keep('rule:A.PAS', '', Note('eins'));
  Assert.AreEqual(0, Integer(mMemory.Count));
  Assert.AreEqual('', TextOf(mHold.Take('rule:A.PAS', '')));
end;

procedure TCheckMemoryKeepTests.OldestFallsAwayAboveMaximum;
var
  mMemory: TCheckMemory;
  mHold: ICheckMemory;
begin
  mMemory := TCheckMemory.Create(2);
  mHold := mMemory;
  mHold.Keep('a', 'f', Note('a'));
  mHold.Keep('b', 'f', Note('b'));
  // a wird wieder benutzt: Danach ist b der älteste.
  mHold.Keep('a', 'f', mHold.Take('a', 'f'));
  mHold.Keep('c', 'f', Note('c'));
  Assert.AreEqual(2, Integer(mMemory.Count));
  Assert.AreEqual('', TextOf(mHold.Take('b', 'f')));
  Assert.AreEqual('a', TextOf(mHold.Take('a', 'f')));
  Assert.AreEqual('c', TextOf(mHold.Take('c', 'f')));
end;

procedure TCheckMemoryKeepTests.KeepReplacesValue;
var
  mMemory: TCheckMemory;
  mHold: ICheckMemory;
begin
  mMemory := TCheckMemory.Create;
  mHold := mMemory;
  mHold.Keep('a', 'f1', Note('alt'));
  mHold.Keep('a', 'f2', Note('neu'));
  Assert.AreEqual(1, Integer(mMemory.Count));
  Assert.AreEqual('neu', TextOf(mHold.Take('a', 'f2')));
end;

procedure TCheckMemoryKeepTests.RunMemoryKeepsOneValuePerThread;
var
  mMemory: ICheckMemory;
begin
  mMemory := TCheckRunMemory.Create;
  // Zwei Threads fanden nichts vor, bauten je einen Wert und legen ihn ab: Beide bleiben.
  mMemory.Keep('namen', 'f', Note('eins'));
  mMemory.Keep('namen', 'f', Note('zwei'));
  Assert.AreEqual('zwei', TextOf(mMemory.Take('namen', 'f')));
  Assert.AreEqual('eins', TextOf(mMemory.Take('namen', 'f')));
  Assert.AreEqual('', TextOf(mMemory.Take('namen', 'f')));
  // Nicht abgeholte Werte gibt das Gedächtnis frei.
  mMemory.Keep('namen', 'f', Note('drei'));
end;

procedure TCheckMemoryKeepTests.RunMemoryIgnoresOtherFingerprint;
var
  mMemory: ICheckMemory;
begin
  mMemory := TCheckRunMemory.Create;
  mMemory.Keep('namen', 'f1', Note('eins'));
  mMemory.Keep('namen', '', Note('ohne'));
  Assert.AreEqual('', TextOf(mMemory.Take('namen', 'f2')));
  Assert.AreEqual('', TextOf(mMemory.Take('namen', '')));
  Assert.AreEqual('eins', TextOf(mMemory.Take('namen', 'f1')));
end;

procedure TCheckMemoryKeepTests.OnlyRunMemoryChecksFilesOnce;
var
  mMemory: ICheckMemory;
begin
  mMemory := TCheckMemory.Create;
  Assert.IsTrue(mMemory.ChecksFilesAgain);
  mMemory := TCheckRunMemory.Create;
  Assert.IsFalse(mMemory.ChecksFilesAgain);
end;

procedure TCheckMemoryKeepTests.SharedValueIsCreatedOnceAndStays;
var
  mMemory: TCheckMemory;
  mHold: ICheckMemory;
  mCreated: Integer;
  mCreate: TFunc<TObject>;
  mFirst: TObject;
begin
  mCreated := 0;
  mMemory := TCheckMemory.Create(1);
  mHold := mMemory;
  mCreate :=
    function: TObject
    begin
      Inc(mCreated);
      Result := Note('gemeinsam');
    end;
  mFirst := mHold.Shared('namen', mCreate);
  mHold.Keep('a', 'f', Note('a'));
  mHold.Keep('b', 'f', Note('b'));
  Assert.AreSame(mFirst, mHold.Shared('namen', mCreate));
  Assert.AreEqual(1, mCreated);
  Assert.AreEqual(1, Integer(mMemory.Count), 'zählt nicht zu den verdrängbaren Werten');
  mHold := TCheckRunMemory.Create;
  Assert.AreSame(mHold.Shared('namen', mCreate), mHold.Shared('namen', mCreate), 'auch im Lauf über alle Dateien');
end;

initialization
  TDUnitX.RegisterTestFixture(TCheckMemoryKeepTests);

end.
