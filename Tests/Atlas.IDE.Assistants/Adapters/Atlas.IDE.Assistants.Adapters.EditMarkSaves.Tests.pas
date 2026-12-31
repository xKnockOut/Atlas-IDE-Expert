unit Atlas.IDE.Assistants.Adapters.EditMarkSaves.Tests;

// Speichern einer Datei an die Randmarken weitergeben und den Editor nur bei verschwundenen Marken neu zeichnen.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Assistants.Access.Contract.EditMarks;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasEditMarkSavesTests = class
  private
    FNow: UInt64;
    FRedraws: Integer;
    FMarks: IAtlasEditMarks;
    FSaves: IAtlasFollowsSaves;
    /// <summary>Änderung an cFile markieren; ASaved: Der Eingang hat danach selbst gespeichert.</summary>
    procedure Edit(ASaved: Boolean);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SavedFileLosesItsMarks;
    [Test]
    procedure FileWithoutMarksDoesNotRedraw;
    [Test]
    procedure OwnSaveKeepsMarks;
  end;

implementation

uses
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.IDE.Assistants.Access.Internals.EditMarks,
  Atlas.IDE.Assistants.Adapters.EditMarkSaves;

const
  cFile = 'C:\Src\Run.pas';

{ TAtlasEditMarkSavesTests }

procedure TAtlasEditMarkSavesTests.Setup;
begin
  FNow := 100000;
  FRedraws := 0;
  FMarks := TAtlasEditMarks.Create(nil,
    function: UInt64
    begin
      Result := FNow;
    end);
  FSaves := TAtlasEditMarkSaves.Create(FMarks,
    procedure
    begin
      Inc(FRedraws);
    end);
end;

procedure TAtlasEditMarkSavesTests.TearDown;
begin
  FSaves := nil;
  FMarks := nil;
end;

procedure TAtlasEditMarkSavesTests.Edit(ASaved: Boolean);
begin
  FMarks.Edited(cFile, Default(TAtlasAssistantOrigin), 'a'#13#10, 'b'#13#10, ASaved, 0);
end;

procedure TAtlasEditMarkSavesTests.SavedFileLosesItsMarks;
begin
  Edit(False);
  FSaves.FileSaved(cFile);
  Assert.IsFalse(FMarks.HasMarks(cFile));
  Assert.AreEqual(1, FRedraws);
end;

procedure TAtlasEditMarkSavesTests.FileWithoutMarksDoesNotRedraw;
begin
  FSaves.FileSaved(cFile);
  Assert.AreEqual(0, FRedraws);
end;

procedure TAtlasEditMarkSavesTests.OwnSaveKeepsMarks;
begin
  Edit(True);
  FSaves.FileSaved(cFile);
  Assert.IsTrue(FMarks.HasMarks(cFile));
  Assert.AreEqual(0, FRedraws);
end;

end.
