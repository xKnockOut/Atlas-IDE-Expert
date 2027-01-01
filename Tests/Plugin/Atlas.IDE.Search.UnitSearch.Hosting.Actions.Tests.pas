/// <summary>Anfragen von „Units suchen“ ohne IDE: Eine Antwort nach der Freigabe erreicht nichts mehr.</summary>
unit Atlas.IDE.Search.UnitSearch.Hosting.Actions.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Search.UnitSearch.Hosting.Actions;

type
  /// <summary>Aktionen mit einem Server, der seine Antwort zurückhält.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasUnitSearchActionsTests = class
  private
    FActions: TAtlasIdeUnitSearchActions;
    // Rückruf der ausstehenden Anfrage und was danach ankam.
    FPending: TProc<string>;
    FArrived: Integer;
    FUnits: Integer;
    /// <summary>Fragt die Units ab; die Antwort steht danach aus.</summary>
    procedure Ask;
  public
    /// <summary>Legt die Aktionen ohne Sitzung an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Aktionen und den Rückruf frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Antwort kommt als Einträge an.</summary>
    [Test]
    procedure AnswerArrives;
    /// <summary>Nach der Freigabe verfällt die ausstehende Antwort.</summary>
    [Test]
    procedure AnswerAfterFreeIsDropped;
    /// <summary>Ohne Sitzung gibt es keine Vorschau.</summary>
    [Test]
    procedure PreviewWithoutSessionIsEmpty;
  end;

implementation

uses
  Atlas.IDE.Search.UnitSearch.Contract,
  Atlas.IDE.Search.UnitSearch.Providers.Logic;

const
  cAnswer = '{"units":[{"name":"uMain","uri":"file:///C:/p/uMain.pas"}]}';

{ TAtlasUnitSearchActionsTests }

procedure TAtlasUnitSearchActionsTests.Setup;
var
  mServices: TAtlasUnitSearchServices;
begin
  FPending := nil;
  FArrived := 0;
  FUnits := 0;
  mServices := Default(TAtlasUnitSearchServices);
  mServices.Logic := TAtlasUnitSearchLogic.Create;
  mServices.RunAsync :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      FPending := ADone;
      Result := True;
    end;
  FActions := TAtlasIdeUnitSearchActions.Create(mServices);
end;

procedure TAtlasUnitSearchActionsTests.TearDown;
begin
  FreeAndNil(FActions);
  FPending := nil;
end;

procedure TAtlasUnitSearchActionsTests.Ask;
begin
  Assert.IsTrue(FActions.LoadEntries('',
    procedure(AEntries: TAtlasUnitEntries)
    begin
      Inc(FArrived);
      FUnits := Length(AEntries);
    end));
  Assert.IsTrue(Assigned(FPending), 'Anfrage gestellt');
end;

procedure TAtlasUnitSearchActionsTests.AnswerArrives;
begin
  Ask;
  FPending(cAnswer);
  Assert.AreEqual(1, FArrived);
  Assert.AreEqual(1, FUnits);
end;

procedure TAtlasUnitSearchActionsTests.AnswerAfterFreeIsDropped;
begin
  Ask;
  FreeAndNil(FActions);
  FPending(cAnswer);
  Assert.AreEqual(0, FArrived);
end;

procedure TAtlasUnitSearchActionsTests.PreviewWithoutSessionIsEmpty;
var
  mEntry: TAtlasUnitEntry;
begin
  mEntry := Default(TAtlasUnitEntry);
  mEntry.FileName := 'uMain.pas';
  Assert.AreEqual('uMain.pas', FActions.Preview(mEntry).FileName);
  Assert.AreEqual(-1, FActions.Preview(mEntry).UsedBy);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSearchActionsTests);

end.
