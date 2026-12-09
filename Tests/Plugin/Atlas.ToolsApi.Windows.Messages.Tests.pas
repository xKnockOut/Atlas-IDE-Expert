unit Atlas.ToolsApi.Windows.Messages.Tests;

// Zeilen der Meldungsansicht (Atlas.ToolsApi.Windows.Messages, #3536): Ohne IDE (BorlandIDEServices = nil) gibt es
// keine Meldungsansicht; Zeilen und Öffnen sind dann folgenlos, und die Methodenreferenz Sink ruft Add.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIdeMessagesTests = class
  public
    [Test]
    procedure GroupIsNamedAtlas;
    [Test]
    procedure AddWithoutIdeIsHarmless;
    [Test]
    procedure ShowWithoutIdeIsHarmless;
    [Test]
    procedure SinkIsAssignedAndHarmlessWithoutIde;
    [Test]
    procedure SinkCanBeCalledSeveralTimes;
  end;

implementation

uses
  System.SysUtils,
  Atlas.ToolsApi.Windows.Messages;

{ TIdeMessagesTests }

procedure TIdeMessagesTests.GroupIsNamedAtlas;
begin
  Assert.AreEqual('Atlas', TAtlasIdeMessages.cGroup);
end;

procedure TIdeMessagesTests.AddWithoutIdeIsHarmless;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeMessages.Add('Zeile');
      TAtlasIdeMessages.Add('');
    end);
end;

procedure TIdeMessagesTests.ShowWithoutIdeIsHarmless;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeMessages.Show;
    end);
end;

procedure TIdeMessagesTests.SinkIsAssignedAndHarmlessWithoutIde;
var
  mSink: TProc<string>;
begin
  mSink := TAtlasIdeMessages.Sink();
  Assert.IsTrue(Assigned(mSink));
  Assert.WillNotRaise(
    procedure
    begin
      mSink('Zeile');
    end);
end;

procedure TIdeMessagesTests.SinkCanBeCalledSeveralTimes;
var
  mSink: TProc<string>;
begin
  mSink := TAtlasIdeMessages.Sink();
  Assert.WillNotRaise(
    procedure
    var
      mIndex: Integer;
    begin
      for mIndex := 1 to 3 do
      begin
        mSink(IntToStr(mIndex));
      end;
    end);
end;

end.
