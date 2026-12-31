/// <summary>Abschnitt „Tests“ des Reiters „Atlas“ als IAtlasUnitProfileSection: Stand je Methode und Lauf der
/// Unit.</summary>
/// <remarks>
/// Abschnitt „Tests“ des Reiters „Atlas“ (#2654) als IAtlasUnitProfileSection: fragt atlas/coveredBy über Ask (die
/// Shell reicht den Text des Editors und TAtlasTestsHost.RunRequestAsync mit dem Scope des Moduls herein: Antwort im
/// Hauptthread, nach dem Abmelden keine mehr), zählt den Stand je Methode über TallyOf und führt mit dem Knopf alle
/// Tests der zuletzt gezeigten Unit über Run aus. Ohne Server antwortet der Abschnitt sofort mit Hinweis.</remarks>
unit Atlas.IDE.Tests.Testing.Adapters.Profile;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Tests.Testing.Internals.CoveredBy;

type
  /// <summary>atlas/coveredBy für AFileName; ADone mit der Antwort ('' ohne). False, wenn die Anfrage nicht abging.
  /// </summary>
  TAtlasTestsProfileAsk = reference to function(const AFileName: string; const ADone: TProc<string>): Boolean;
  /// <summary>Tests ANames (Namen für --run) aus der Testunit AFileName ausführen.</summary>
  TAtlasTestsProfileRun = reference to procedure(const AFileName: string; const ANames: TArray<string>);

  TAtlasTestsProfileParts = record
    Ask: TAtlasTestsProfileAsk;
    /// <summary>URI des Servers → Pfad.</summary>
    UriToPath: TFunc<string, string>;
    TallyOf: TAtlasCoveredTallyFunc;
    Run: TAtlasTestsProfileRun;
  end;

  TAtlasTestsProfileSection = class(TInterfacedObject, IAtlasUnitProfileSection)
  private
    FParts: TAtlasTestsProfileParts;
    FShownFile: string;
    FShown: TAtlasCoveredUnit;
    /// <summary>Antwort AJson von atlas/coveredBy für AFileName lesen und den Block an ADone geben; ohne Antwort ein
    /// leerer.</summary>
    procedure Answered(const AFileName, AJson: string; const ADone: TAtlasUnitProfileDone);
  public
    /// <summary>Abschnitt mit den Teilen AParts der Shell anlegen.</summary>
    constructor Create(const AParts: TAtlasTestsProfileParts);
    /// <inheritdoc/>
    function Info: TAtlasUnitProfileSectionInfo;
    /// <inheritdoc/>
    procedure Load(const AFileName: string; const ADone: TAtlasUnitProfileDone);
    /// <inheritdoc/>
    procedure Act(const AFileName: string);
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Profile;

{ TAtlasTestsProfileSection }

constructor TAtlasTestsProfileSection.Create(const AParts: TAtlasTestsProfileParts);
begin
  inherited Create;
  FParts := AParts;
end;

function TAtlasTestsProfileSection.Info: TAtlasUnitProfileSectionInfo;
begin
  Result := TAtlasUnitProfileSectionInfo.Create(TAtlasTestsProfile.cSectionId, TAtlasTestsProfile.cOrder);
end;

procedure TAtlasTestsProfileSection.Answered(const AFileName, AJson: string; const ADone: TAtlasUnitProfileDone);
var
  mUnit: TAtlasCoveredUnit;
  mTallies: TArray<TAtlasTestTally>;
  mIndex: Integer;
begin
  if (AJson = '') or not Assigned(FParts.UriToPath) or
    not TAtlasCoveredBy.FromJson(AJson, FParts.UriToPath, mUnit) then
  begin
    ADone(TAtlasTestsProfile.Block(Default(TAtlasCoveredUnit), nil, False));
    Exit;
  end;
  FShownFile := AFileName;
  FShown := mUnit;
  mTallies := nil;
  SetLength(mTallies, Length(mUnit.Methods));
  for mIndex := 0 to High(mUnit.Methods) do
  begin
    mTallies[mIndex] := Default(TAtlasTestTally);
    if Assigned(FParts.TallyOf) then
    begin
      mTallies[mIndex] := TAtlasCoveredBy.TallyOf(mUnit.Methods[mIndex].Tests, FParts.TallyOf);
    end;
  end;
  ADone(TAtlasTestsProfile.Block(mUnit, mTallies, True));
end;

procedure TAtlasTestsProfileSection.Load(const AFileName: string; const ADone: TAtlasUnitProfileDone);
var
  mSelf: TAtlasTestsProfileSection;
  mRef: IAtlasUnitProfileSection;
  mFileName: string;
begin
  mSelf := Self;
  // Die Antwort hält den Abschnitt fest, bis sie kam.
  mRef := Self;
  mFileName := AFileName;
  if not Assigned(FParts.Ask) or not FParts.Ask(AFileName,
    procedure(AJson: string)
    begin
      if mRef <> nil then
      begin
        mSelf.Answered(mFileName, AJson, ADone);
      end;
    end) then
  begin
    ADone(TAtlasTestsProfile.Block(Default(TAtlasCoveredUnit), nil, False));
  end;
end;

procedure TAtlasTestsProfileSection.Act(const AFileName: string);
var
  mTests: TArray<TAtlasCoveredTest>;
begin
  if not TPathKeys.Same(AFileName, FShownFile) or not Assigned(FParts.Run) then
  begin
    Exit;
  end;
  mTests := FShown.AllTests;
  if mTests <> nil then
  begin
    FParts.Run(mTests[0].FileName, TAtlasCoveredBy.RunNames(mTests));
  end;
end;

end.
