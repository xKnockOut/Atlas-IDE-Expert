unit Atlas.IDE.VersionControl.Shelf.Hosting.Frame.Tests;

// Inhalt des Fensters „Atlas-Beiseitegelegt“ (#898): Zeilen, Einzelheiten, Suche, Statuszeile und die Befehle mit ihren
// Tasten.

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  Atlas.Tests.FrameHost,
  Atlas.IDE.VersionControl.Shelf.Contract,
  Atlas.IDE.VersionControl.Shelf.Hosting.Frame;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasShelfFrameTests = class
  private
    FHost: TAtlasFrameHost;
    FFrame: TAtlasShelfFrame;
    FLog: string;
    /// <summary>Schreibt Befehl und Kennung des Blocks ins Protokoll.</summary>
    procedure DoAction(ASender: TObject; AAction: TAtlasShelfAction; const AEntry: TAtlasShelfEntry);
    /// <summary>Zeigt zwei Blöcke.</summary>
    procedure ShowSample(ACanUndo: Boolean);
    procedure Press(AKey: Word; AShift: TShiftState);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EmptyShelfExplainsItself;
    [Test]
    procedure ListsOneRowPerBlock;
    [Test]
    procedure SelectionShowsTheLines;
    [Test]
    procedure SearchNarrowsTheList;
    [Test]
    procedure CommandsNeedASelection;
    [Test]
    procedure KeysRunTheCommands;
    [Test]
    procedure StatusLineCarriesTheNotice;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Atlas.IDE.VersionControl.Shelf.Hosting.Texts;

function Entry(const AId, AMethod: string): TAtlasShelfEntry;
begin
  Result := Default(TAtlasShelfEntry);
  Result.Id := AId;
  Result.Method := AMethod;
  Result.FileName := 'C:\Kasse\Kasse.pas';
  Result.Hunk.OldLines := ['alt'];
  Result.Hunk.NewLines := ['neu'];
end;

{ TAtlasShelfFrameTests }

procedure TAtlasShelfFrameTests.DoAction(ASender: TObject; AAction: TAtlasShelfAction;
  const AEntry: TAtlasShelfEntry);
begin
  FLog := FLog + Format('%d%s ', [Ord(AAction), AEntry.Id]);
end;

procedure TAtlasShelfFrameTests.SetUp;
begin
  FHost := TAtlasFrameHost.Create(TAtlasShelfFrame);
  FFrame := TAtlasShelfFrame(FHost.Frame);
  FFrame.OnAction := DoAction;
  FLog := '';
end;

procedure TAtlasShelfFrameTests.TearDown;
begin
  FreeAndNil(FHost);
  FFrame := nil;
  FLog := '';
end;

procedure TAtlasShelfFrameTests.ShowSample(ACanUndo: Boolean);
var
  mContent: TAtlasShelfContent;
begin
  mContent.Group := 'C:\Kasse\Kasse.groupproj';
  mContent.Entries := [Entry('a', 'TKasse.Buchen'), Entry('b', 'TKasse.Storno')];
  mContent.CanUndo := ACanUndo;
  mContent.BaseText :=
    function(ABase: string): string
    begin
      Result := 'HEAD';
    end;
  FFrame.SetContent(mContent);
end;

procedure TAtlasShelfFrameTests.Press(AKey: Word; AShift: TShiftState);
begin
  TAtlasFrameHost.Press(FFrame.List, AKey, AShift);
end;

procedure TAtlasShelfFrameTests.EmptyShelfExplainsItself;
begin
  Assert.IsTrue(FFrame.Empty.Visible);
  Assert.AreEqual(TAtlasShelfTexts.Text(TAtlasShelfTextId.Empty), string(FFrame.Empty.Caption));
  Assert.AreEqual('', string(FFrame.Status.Caption));
end;

procedure TAtlasShelfFrameTests.ListsOneRowPerBlock;
begin
  ShowSample(False);
  Assert.AreEqual('Beiseitegelegte Blöcke: Kasse.groupproj', string(FFrame.Heading.Caption));
  Assert.AreEqual(2, Integer(FFrame.List.Items.Count));
  Assert.AreEqual('TKasse.Buchen', FFrame.List.Items[0].Caption);
  Assert.AreEqual('Kasse.pas:1', FFrame.List.Items[0].SubItems[0]);
  Assert.AreEqual('2 Blöcke', string(FFrame.Status.Caption));
end;

procedure TAtlasShelfFrameTests.SelectionShowsTheLines;
begin
  ShowSample(False);
  FFrame.List.ItemIndex := 1;
  Assert.Contains(FFrame.Details.Text, 'Alter Stand: HEAD');
  Assert.Contains(FFrame.Details.Text, '-alt');
  Assert.Contains(FFrame.Details.Text, '+neu');
end;

procedure TAtlasShelfFrameTests.SearchNarrowsTheList;
begin
  ShowSample(False);
  FFrame.Search.Edit.Text := 'storno';
  FFrame.Search.FilterNow;
  Assert.AreEqual(1, Integer(FFrame.List.Items.Count));
  FFrame.Search.Edit.Text := 'fehlt';
  FFrame.Search.FilterNow;
  Assert.AreEqual('Kein Block passt zur Suche.', string(FFrame.Empty.Caption));
end;

procedure TAtlasShelfFrameTests.CommandsNeedASelection;
begin
  ShowSample(False);
  Assert.IsFalse(FFrame.Buttons[TAtlasShelfAction.Apply].Enabled);
  Assert.IsFalse(FFrame.Buttons[TAtlasShelfAction.Undo].Enabled);
  Assert.IsTrue(FFrame.Buttons[TAtlasShelfAction.Refresh].Enabled);
  ShowSample(True);
  FFrame.List.ItemIndex := 0;
  Assert.IsTrue(FFrame.Buttons[TAtlasShelfAction.Apply].Enabled);
  Assert.IsTrue(FFrame.Buttons[TAtlasShelfAction.Discard].Enabled);
  Assert.IsTrue(FFrame.Buttons[TAtlasShelfAction.Undo].Enabled);
end;

procedure TAtlasShelfFrameTests.KeysRunTheCommands;
begin
  ShowSample(True);
  Press(VK_DELETE, []);
  Assert.AreEqual('', FLog);
  FFrame.List.ItemIndex := 1;
  Press(VK_RETURN, []);
  Press(Ord('O'), [ssCtrl]);
  Press(VK_F2, []);
  Press(VK_DELETE, []);
  Press(Ord('Z'), [ssCtrl]);
  Press(VK_F5, []);
  Assert.AreEqual('0b 1b 2b 3b 4b 5b ', FLog);
end;

procedure TAtlasShelfFrameTests.StatusLineCarriesTheNotice;
begin
  ShowSample(False);
  FFrame.ShowNotice('Hinweis.');
  Assert.AreEqual('2 Blöcke · Hinweis.', string(FFrame.Status.Caption));
  ShowSample(False);
  Assert.AreEqual('2 Blöcke', string(FFrame.Status.Caption));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasShelfFrameTests);

end.
