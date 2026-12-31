unit Atlas.IDE.Base.Commands.Hosting.IdeCommandKeys.Tests;

// Zusätzliche Tasten auf den Aktionen der IDE (#3759), geprüft an einer eigenen
// Aktionsliste: eintragen, ersetzen, zurücknehmen, die eingebauten Tasten
// bleiben, neu geladene Aktionen bekommen ihre Taste wieder.

interface

uses
  DUnitX.TestFramework,
  Vcl.ActnList,
  Atlas.IDE.Base.Commands.Hosting.IdeCommandKeys;

type
  /// <summary>Tasten von Atlas auf Aktionen der IDE.</summary>
  [TestFixture]
  TAtlasIdeCommandKeysHostingTests = class
  private
    FList: TActionList;
    FKeys: TAtlasIdeCommandKeys;
    /// <summary>Neue Aktion AName mit der eingebauten Taste AKey in der Liste.</summary>
    function NewAction(const AName: string; AKey: Word): TAction;
    /// <summary>Weitere Tasten von AAction als „49235,16452“.</summary>
    class function Secondary(AAction: TAction): string; static;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Eine Taste kommt dazu, die eingebaute bleibt; eine neue Wahl ersetzt nur die von Atlas.</summary>
    [Test]
    procedure AddsAndReplacesAdditionalKey;
    /// <summary>Weitere Tasten der IDE nimmt Atlas nie zurück, auch wenn sie in der Liste stehen.</summary>
    [Test]
    procedure KeepsKeysOfTheIde;
    /// <summary>Ein zweiter Aufruf mit denselben Tasten trägt nichts doppelt ein.</summary>
    [Test]
    procedure ApplyTwiceAddsOnce;
    /// <summary>Wird die Taste von Atlas später eingebaut, bleibt sie als eigene bekannt und geht wieder weg.</summary>
    [Test]
    procedure KeyThatBecomesBuiltInIsTakenBack;
    /// <summary>Der Ziffernblock hat denselben Tastentext wie die Ziffernreihe: Es gilt die gewählte Taste.</summary>
    [Test]
    procedure NumericPadKeyStaysItself;
    /// <summary>Beim Freigeben sind alle Tasten von Atlas weg.</summary>
    [Test]
    procedure DestroyTakesKeysBack;
    /// <summary>Aktion mit ihrem Package entladen und neu geladen: Die Taste kommt wieder.</summary>
    [Test]
    procedure ReloadedActionGetsKeyAgain;
    /// <summary>Ohne Aktionsliste oder passende Aktion geschieht nichts.</summary>
    [Test]
    procedure MissingActionOrListIsIgnored;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Actions,
  Vcl.Menus,
  Atlas.Plugin.Commands.CustomKeys;

const
  cF9 = $78;
  cCtrlD = $4044;
  cCtrlAltS = $C053;
  cCtrlNumPad5 = $4065;
  cRun = 'RunRunCommand';
  cSave = 'SaveDesktopCommand';

/// <summary>Liefert immer AList; eigene Routine, damit die Methodenreferenz nur die Liste hält.</summary>
function ListOf(AList: TCustomActionList): TFunc<TCustomActionList>;
begin
  Result :=
    function: TCustomActionList
    begin
      Result := AList;
    end;
end;

{ TAtlasIdeCommandKeysHostingTests }

procedure TAtlasIdeCommandKeysHostingTests.Setup;
begin
  FList := TActionList.Create(nil);
  FKeys := TAtlasIdeCommandKeys.Create(ListOf(FList));
end;

procedure TAtlasIdeCommandKeysHostingTests.TearDown;
begin
  FreeAndNil(FKeys);
  FreeAndNil(FList);
end;

function TAtlasIdeCommandKeysHostingTests.NewAction(const AName: string; AKey: Word): TAction;
begin
  Result := TAction.Create(FList);
  Result.Name := AName;
  Result.ShortCut := TShortCut(AKey);
  Result.ActionList := FList;
end;

class function TAtlasIdeCommandKeysHostingTests.Secondary(AAction: TAction): string;
var
  mIndex: Integer;
  mTexts: TArray<string>;
begin
  SetLength(mTexts, AAction.SecondaryShortCuts.Count);
  for mIndex := 0 to High(mTexts) do
  begin
    mTexts[mIndex] := IntToStr(AAction.SecondaryShortCuts.ShortCuts[mIndex]);
  end;
  Result := string.Join(',', mTexts);
end;

procedure TAtlasIdeCommandKeysHostingTests.AddsAndReplacesAdditionalKey;
var
  mRun, mSave: TAction;
begin
  mRun := NewAction(cRun, cF9);
  mSave := NewAction(cSave, 0);
  FKeys.Apply(TAtlasCommandKeys.Parse(LowerCase(cRun) + '=49235;' + cSave + '=16452'));
  Assert.AreEqual(cF9, Integer(mRun.ShortCut), 'eingebaute Taste bleibt');
  Assert.AreEqual(IntToStr(cCtrlAltS), Secondary(mRun));
  Assert.AreEqual(0, Integer(mSave.ShortCut), 'nie als erste Taste');
  Assert.AreEqual(IntToStr(cCtrlD), Secondary(mSave));
  Assert.AreEqual(2, Integer(Length(FKeys.Applied)));
  FKeys.Apply(TAtlasCommandKeys.Parse(cRun + '=16452'));
  Assert.AreEqual(IntToStr(cCtrlD), Secondary(mRun), 'ersetzt');
  Assert.AreEqual('', Secondary(mSave), 'zurückgenommen');
end;

procedure TAtlasIdeCommandKeysHostingTests.KeepsKeysOfTheIde;
var
  mRun: TAction;
begin
  mRun := NewAction(cRun, cF9);
  mRun.SecondaryShortCuts.Add(ShortCutToText(TShortCut(cCtrlD)));
  FKeys.Apply(TAtlasCommandKeys.Parse(cRun + '=16452'));
  Assert.AreEqual(0, Integer(Length(FKeys.Applied)), 'hatte die Aktion schon');
  FKeys.Apply(TAtlasCommandKeys.Parse(cRun + '=120'));
  Assert.AreEqual(0, Integer(Length(FKeys.Applied)), 'F9 ist eingebaut');
  FKeys.Apply(nil);
  Assert.AreEqual(IntToStr(cCtrlD), Secondary(mRun), 'gehört der IDE');
  Assert.AreEqual(cF9, Integer(mRun.ShortCut));
end;

procedure TAtlasIdeCommandKeysHostingTests.ApplyTwiceAddsOnce;
var
  mRun: TAction;
begin
  mRun := NewAction(cRun, cF9);
  FKeys.Apply(TAtlasCommandKeys.Parse(cRun + '=49235'));
  FKeys.Apply(TAtlasCommandKeys.Parse(cRun + '=49235'));
  Assert.AreEqual(IntToStr(cCtrlAltS), Secondary(mRun));
  FKeys.Apply(nil);
  Assert.AreEqual('', Secondary(mRun), 'nach dem zweiten Aufruf noch als eigene bekannt');
end;

procedure TAtlasIdeCommandKeysHostingTests.KeyThatBecomesBuiltInIsTakenBack;
var
  mSave: TAction;
begin
  mSave := NewAction(cSave, 0);
  FKeys.Apply(TAtlasCommandKeys.Parse(cSave + '=49235'));
  mSave.ShortCut := TShortCut(cCtrlAltS);
  FKeys.Apply(TAtlasCommandKeys.Parse(cSave + '=49235'));
  FKeys.Apply(nil);
  Assert.AreEqual('', Secondary(mSave));
  Assert.AreEqual(cCtrlAltS, Integer(mSave.ShortCut), 'eingebaute Taste bleibt');
end;

procedure TAtlasIdeCommandKeysHostingTests.NumericPadKeyStaysItself;
var
  mSave: TAction;
begin
  mSave := NewAction(cSave, 0);
  FKeys.Apply(TAtlasCommandKeys.Parse(cSave + '=' + IntToStr(cCtrlNumPad5)));
  Assert.AreEqual(IntToStr(cCtrlNumPad5), Secondary(mSave));
  FKeys.Apply(nil);
  Assert.AreEqual('', Secondary(mSave));
end;

procedure TAtlasIdeCommandKeysHostingTests.DestroyTakesKeysBack;
var
  mRun: TAction;
begin
  mRun := NewAction(cRun, cF9);
  FKeys.Apply(TAtlasCommandKeys.Parse(cRun + '=49235'));
  FreeAndNil(FKeys);
  Assert.AreEqual('', Secondary(mRun));
  Assert.AreEqual(cF9, Integer(mRun.ShortCut));
end;

procedure TAtlasIdeCommandKeysHostingTests.ReloadedActionGetsKeyAgain;
var
  mWanted: TArray<TAtlasCommandKey>;
begin
  mWanted := TAtlasCommandKeys.Parse(cRun + '=49235');
  NewAction(cRun, cF9);
  FKeys.Apply(mWanted);
  TAtlasIdeCommandKeys.ActionNamed(FList, cRun).Free;
  FKeys.Apply(mWanted);
  Assert.AreEqual(0, Integer(Length(FKeys.Applied)), 'Package entladen');
  NewAction(cRun, cF9);
  FKeys.Apply(mWanted);
  Assert.AreEqual(1, Integer(Length(FKeys.Applied)), 'neu geladen');
end;

procedure TAtlasIdeCommandKeysHostingTests.MissingActionOrListIsIgnored;
var
  mKeys: TAtlasIdeCommandKeys;
begin
  FKeys.Apply(TAtlasCommandKeys.Parse('Fehlt=49235'));
  Assert.AreEqual(0, Integer(Length(FKeys.Applied)));
  Assert.IsNull(TAtlasIdeCommandKeys.ActionNamed(FList, 'Fehlt'));
  mKeys := TAtlasIdeCommandKeys.Create(ListOf(nil));
  try
    mKeys.Apply(TAtlasCommandKeys.Parse(cRun + '=49235'));
    Assert.AreEqual(0, Integer(Length(mKeys.Applied)), 'ohne Liste');
  finally
    mKeys.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeCommandKeysHostingTests);

end.
