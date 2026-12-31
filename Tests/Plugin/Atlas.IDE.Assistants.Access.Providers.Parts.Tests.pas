unit Atlas.IDE.Assistants.Access.Providers.Parts.Tests;

// Gemeinsamer Stand der Teile des Features Access (Pause, Protokoll, Randmarken) über den Vertrag, den die Shell hält.
// Die Eingänge selbst öffnen Ordner unter %LOCALAPPDATA% bzw. einen Port und laufen hier nicht.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Assistants.Access.Contract.Parts;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasAccessPartsTests = class
  private
    FParts: IAtlasAccessParts;
    FField: string;
    /// <summary>Anzeige, deren Statusfeld in FField landet.</summary>
    function NewBanner: IAtlasAccessBanner;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PauseIsOffAtFirst;
    [Test]
    procedure PauseReachesTheBanner;
    [Test]
    procedure DroppedBannerRemovesItsField;
    [Test]
    procedure LogIsOffAtFirst;
    [Test]
    procedure MarksNumberTheAssistants;
    [Test]
    procedure RightsTakeTheirSwitch;
  end;

implementation

uses
  Atlas.Plugin.Status.Contract,
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.IDE.Assistants.Access.Contract.EditMarks,
  Atlas.IDE.Assistants.Access.Contract.Log,
  Atlas.IDE.Assistants.Access.Contract.Services,
  Atlas.IDE.Assistants.Access.Providers.Parts;

const
  cFile = 'C:\Src\Run.pas';

{ TAtlasAccessPartsTests }

procedure TAtlasAccessPartsTests.Setup;
begin
  FParts := TAtlasAccessParts.Create(nil);
  FField := '';
end;

procedure TAtlasAccessPartsTests.TearDown;
begin
  FParts := nil;
  FField := '';
end;

function TAtlasAccessPartsTests.NewBanner: IAtlasAccessBanner;
begin
  Result := FParts.NewBanner(nil, nil,
    procedure(const AExtra: TAtlasStatusExtra)
    begin
      FField := AExtra.Text;
    end);
end;

procedure TAtlasAccessPartsTests.PauseIsOffAtFirst;
begin
  Assert.IsFalse(FParts.Paused);
end;

procedure TAtlasAccessPartsTests.PauseReachesTheBanner;
var
  mBanner: IAtlasAccessBanner;
begin
  mBanner := NewBanner;
  Assert.AreEqual('', FField, 'ohne Auftrag kein Feld');
  FParts.SetPaused(True);
  mBanner.Refresh;
  Assert.IsTrue(FParts.Paused);
  Assert.AreNotEqual('', FField, 'Pause steht im Statusfeld');
  FParts.SetPaused(False);
  mBanner.Refresh;
  Assert.AreEqual('', FField, 'Pause aufgehoben');
end;

procedure TAtlasAccessPartsTests.DroppedBannerRemovesItsField;
var
  mBanner: IAtlasAccessBanner;
begin
  FParts.SetPaused(True);
  mBanner := NewBanner;
  Assert.AreNotEqual('', FField);
  mBanner := nil;
  Assert.AreEqual('', FField, 'Regel 3: Base hält keinen Klick des Moduls mehr');
end;

procedure TAtlasAccessPartsTests.LogIsOffAtFirst;
var
  mLog: IAtlasAssistantsLogAccess;
  mVersion: Integer;
begin
  mLog := FParts.LogAccess(Default(TAtlasAccessServices), '', '');
  mVersion := mLog.Version;
  FParts.EnableLog(False);
  Assert.AreEqual(mVersion, mLog.Version, 'schon ausgeschaltet');
  FParts.EnableLog(True);
  FParts.LimitLog(100);
  Assert.AreEqual(0, Integer(Length(mLog.Entries)));
end;

procedure TAtlasAccessPartsTests.MarksNumberTheAssistants;
var
  mMark: TAtlasEditMark;
begin
  FParts.Marks.Edited(cFile, TAtlasAssistantOrigin.Make('Assistent A', '1'), 'a'#13#10, 'b'#13#10, False, 0);
  Assert.IsTrue(FParts.Marks.MarkAt(cFile, 0, 'b', True, mMark));
  Assert.AreEqual(0, mMark.Assistant);
  FParts.Marks.Edited(cFile, TAtlasAssistantOrigin.Make('Assistent B', '2'), 'b'#13#10, 'c'#13#10, False, 0);
  Assert.IsTrue(FParts.Marks.MarkAt(cFile, 0, 'c', True, mMark));
  Assert.AreEqual(1, mMark.Assistant);
end;

procedure TAtlasAccessPartsTests.RightsTakeTheirSwitch;
var
  mRights: TAtlasDebugRights;
begin
  mRights := TAtlasDebugRights.Make(True, False, True);
  Assert.IsTrue(mRights.SideEffects);
  Assert.IsFalse(mRights.Modify);
  Assert.IsTrue(mRights.Attach);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAccessPartsTests);

end.
