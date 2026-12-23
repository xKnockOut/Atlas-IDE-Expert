unit Atlas.IDE.Base.Core.Modules.FeatureParts.Tests;

// Tests zu TAtlasFeaturePart (#1455).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFeaturePartTests = class
  public
    [Test]
    procedure AtLevelFollowsMinLevel;
    [Test]
    procedure WhenCallsTheReferences;
    /// <summary>Rückwärts, und nur, was läuft und nicht mehr gewünscht ist.</summary>
    [Test]
    procedure StopUnwantedStopsOnlyWhatIsSwitchedOff;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.FeatureParts;

function Inactive: TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := False;
    end;
end;

type
  /// <summary>Teil, das Schalter und Lauf in Feldern hält und jedes Anhalten in ein gemeinsames Protokoll schreibt.
  /// </summary>
  TSwitchedPart = class(TInterfacedObject, IAtlasFeaturePart)
  private
    FName: string;
    FLog: TStrings;
    FWanted: Boolean;
    FActive: Boolean;
  public
    constructor Create(const AName: string; ALog: TStrings; AWanted, AActive: Boolean);
    function Name: string;
    function Wanted(ALevel: TAtlasSafeLevel): Boolean;
    function IsActive: Boolean;
    procedure Start;
    procedure Stop;
  end;

constructor TSwitchedPart.Create(const AName: string; ALog: TStrings; AWanted, AActive: Boolean);
begin
  inherited Create;
  FName := AName;
  FLog := ALog;
  FWanted := AWanted;
  FActive := AActive;
end;

function TSwitchedPart.Name: string;
begin
  Result := FName;
end;

function TSwitchedPart.Wanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := FWanted and (ALevel = TAtlasSafeLevel.Normal);
end;

function TSwitchedPart.IsActive: Boolean;
begin
  Result := FActive;
end;

procedure TSwitchedPart.Start;
begin
  FActive := True;
end;

procedure TSwitchedPart.Stop;
begin
  FActive := False;
  FLog.Add(FName);
end;

{ TFeaturePartTests }

procedure TFeaturePartTests.AtLevelFollowsMinLevel;
var
  mPart: IAtlasFeaturePart;
begin
  mPart := TAtlasFeaturePart.AtLevel('A', TAtlasSafeLevel.Safe, Inactive(), nil, nil);
  Assert.AreEqual('A', mPart.Name);
  Assert.IsTrue(mPart.Wanted(TAtlasSafeLevel.Normal));
  Assert.IsTrue(mPart.Wanted(TAtlasSafeLevel.Safe));
  Assert.IsFalse(mPart.Wanted(TAtlasSafeLevel.Minimal));
  Assert.IsFalse(mPart.IsActive);
  mPart.Start;
  mPart.Stop;
end;

procedure TFeaturePartTests.WhenCallsTheReferences;
var
  mPart: IAtlasFeaturePart;
  mLog: string;
  mOn: Boolean;
begin
  mLog := '';
  mOn := False;
  mPart := TAtlasFeaturePart.When('B',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := mOn and (ALevel = TAtlasSafeLevel.Normal);
    end,
    function: Boolean
    begin
      Result := mLog = 'start';
    end,
    procedure
    begin
      mLog := 'start';
    end,
    procedure
    begin
      mLog := 'stop';
    end);
  Assert.IsFalse(mPart.Wanted(TAtlasSafeLevel.Normal));
  mOn := True;
  Assert.IsTrue(mPart.Wanted(TAtlasSafeLevel.Normal));
  mPart.Start;
  Assert.IsTrue(mPart.IsActive);
  mPart.Stop;
  Assert.AreEqual('stop', mLog);
  mPart := nil;
end;

procedure TFeaturePartTests.StopUnwantedStopsOnlyWhatIsSwitchedOff;
var
  mLog: TStringList;
  mParts: TArray<IAtlasFeaturePart>;
begin
  mLog := TStringList.Create;
  try
    SetLength(mParts, 4);
    mParts[0] := TSwitchedPart.Create('aus', mLog, False, True);
    mParts[1] := TSwitchedPart.Create('an', mLog, True, True);
    mParts[2] := TSwitchedPart.Create('steht', mLog, False, False);
    mParts[3] := TSwitchedPart.Create('auch aus', mLog, False, True);
    TAtlasFeaturePart.StopUnwanted(mParts, TAtlasSafeLevel.Normal);
    Assert.AreEqual('"auch aus",aus', mLog.CommaText);
    Assert.IsTrue(mParts[1].IsActive);
    TAtlasFeaturePart.StopUnwanted(mParts, TAtlasSafeLevel.Minimal);
    Assert.AreEqual('"auch aus",aus,an', mLog.CommaText);
  finally
    mParts := nil;
    mLog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TFeaturePartTests);

end.
