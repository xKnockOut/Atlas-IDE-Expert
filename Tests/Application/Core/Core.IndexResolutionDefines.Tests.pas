unit Core.IndexResolutionDefines.Tests;

// Tests der Defines-Schlüssel für die Auflösungsgüte: Lernen je Projekt-Unit, abweichende Defines in der uses-Hülle
// und der Abbruch beim Sammeln (#4354).

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TIndexResolutionDefinesTests = class
  private
    FDefines: TDictionary<string, string>;
    FUnits: TArray<TUnitIndex>;
    /// <summary>Unit AName mit den uses AUses und dem Defines-Schlüssel AKey.</summary>
    procedure AddUnit(const AName, AUses, AKey: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ein Schlüssel bleibt bekannt, wenn eine neuere Fassung der Unit keinen hat; Bibliotheks-Units zählen
    /// nicht.</summary>
    [Test]
    procedure LearnKeepsKnownKeys;
    /// <summary>Nur Units, die eine mit anderen Defines sehen, haben einen Eintrag.</summary>
    [Test]
    procedure HullNamesOtherDefines;
    /// <summary>Nach dem Abbruch kommt keine weitere Unit dazu: Das Beenden des Servers wartet nicht auf alle
    /// Hüllen.</summary>
    [Test]
    procedure CancelStopsCollecting;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Extractor,
  Core.IndexResolutionDefines;

procedure TIndexResolutionDefinesTests.AddUnit(const AName, AUses, AKey: string);
var
  mUnit: TUnitIndex;
  mUses: string;
begin
  mUses := '';
  if AUses <> '' then
  begin
    mUses := 'uses ' + AUses + ';'#10;
  end;
  mUnit := TIndexExtractor.ExtractText('unit ' + AName + ';'#10'interface'#10 + mUses + 'implementation'#10'end.',
    'C:\P\' + AName + '.pas', nil);
  mUnit.DefinesKey := AKey;
  FUnits := FUnits + [mUnit];
end;

procedure TIndexResolutionDefinesTests.Setup;
begin
  FDefines := TDictionary<string, string>.Create;
  FUnits := nil;
  AddUnit('Basis', '', 'DEBUG');
  AddUnit('Eins', 'Basis', 'RELEASE');
  AddUnit('Zwei', 'Basis', 'RELEASE');
  AddUnit('Drei', '', 'RELEASE');
end;

procedure TIndexResolutionDefinesTests.TearDown;
begin
  FUnits := nil;
  FDefines.Free;
end;

procedure TIndexResolutionDefinesTests.LearnKeepsKnownKeys;
begin
  FUnits[3].Library_ := True;
  TIndexResolutionDefines.Learn(FUnits, FDefines);
  FUnits[0].DefinesKey := '';
  TIndexResolutionDefines.Learn(FUnits, FDefines);
  Assert.AreEqual('DEBUG', TIndexResolutionDefines.Known(FDefines, 'C:\P\Basis.pas'));
  Assert.AreEqual('', TIndexResolutionDefines.Known(FDefines, 'C:\P\Drei.pas'));
end;

procedure TIndexResolutionDefinesTests.HullNamesOtherDefines;
var
  mHulls: TDictionary<string, string>;
begin
  TIndexResolutionDefines.Learn(FUnits, FDefines);
  mHulls := TIndexResolutionDefines.OfHulls(FUnits, nil, FDefines, nil);
  try
    Assert.AreEqual(2, Integer(mHulls.Count));
    Assert.AreEqual('DEBUG', Trim(TIndexResolutionDefines.Known(mHulls, 'C:\P\Eins.pas')));
    Assert.AreEqual('', TIndexResolutionDefines.Known(mHulls, 'C:\P\Drei.pas'));
  finally
    mHulls.Free;
  end;
end;

procedure TIndexResolutionDefinesTests.CancelStopsCollecting;
var
  mHulls: TDictionary<string, string>;
  mAsked: Integer;
begin
  TIndexResolutionDefines.Learn(FUnits, FDefines);
  mAsked := 0;
  mHulls := TIndexResolutionDefines.OfHulls(FUnits, nil, FDefines,
    function: Boolean
    begin
      Inc(mAsked);
      // Basis und Eins sind noch an der Reihe, vor Zwei endet der Lauf.
      Result := mAsked > 2;
    end);
  try
    Assert.AreEqual(3, mAsked);
    Assert.AreEqual(1, Integer(mHulls.Count));
  finally
    mHulls.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TIndexResolutionDefinesTests);

end.
