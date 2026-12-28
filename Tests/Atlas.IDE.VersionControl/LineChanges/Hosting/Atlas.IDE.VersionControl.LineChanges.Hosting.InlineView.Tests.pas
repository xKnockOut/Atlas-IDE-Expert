/// Tests für das Fenster des Inline-Diffs (#898): Atlas.IDE.VersionControl.LineChanges.Hosting.InlineView.
unit Atlas.IDE.VersionControl.LineChanges.Hosting.InlineView.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LineChanges.Hosting.InlineView;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasInlineDiffWindowTests = class
  private
    FWindow: TAtlasInlineDiffWindow;
    /// <summary>Füllt das Fenster mit ACount alten Zeilen und den Befehlen ACommands.</summary>
    procedure Load(ACount: Integer; const ACommands: TArray<string>);
    /// <summary>Zeigt ARows Zeilen auf einmal.</summary>
    procedure Show(ARows: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HeaderNeedsRoomForTheCommands;
    [Test]
    procedure ScrollingStopsAtBothEnds;
    [Test]
    procedure NewContentStartsAtTheTop;
    /// <summary>Kleine Schritte (Touchpad) sammeln sich, bis eine Zeile voll ist.</summary>
    [Test]
    procedure SmallWheelStepsAddUp;
    /// <summary>Windows-Einstellung „eine Bildschirmseite“.</summary>
    [Test]
    procedure WheelByPages;
    [Test]
    procedure NoPartWithoutHeader;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  Atlas.IDE.VersionControl.LineChanges.Hosting.InlinePlan;

const
  cWidth = 600;
  cRowHeight = 18;

{ TAtlasInlineDiffWindowTests }

procedure TAtlasInlineDiffWindowTests.Setup;
begin
  FWindow := TAtlasInlineDiffWindow.Create(nil);
end;

procedure TAtlasInlineDiffWindowTests.TearDown;
begin
  FreeAndNil(FWindow);
end;

procedure TAtlasInlineDiffWindowTests.Load(ACount: Integer; const ACommands: TArray<string>);
var
  mContent: TAtlasInlineContent;
  mIndex: Integer;
begin
  mContent := Default(TAtlasInlineContent);
  mContent.Title := 'Block 1 von 2';
  mContent.Base := 'Stand im Repository';
  mContent.Commands := ACommands;
  SetLength(mContent.Lines, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    mContent.Lines[mIndex].Text := '  Zeile := ' + IntToStr(mIndex) + ';';
  end;
  FWindow.Load(mContent);
end;

procedure TAtlasInlineDiffWindowTests.Show(ARows: Integer);
var
  mPlace: TAtlasInlinePlace;
begin
  mPlace.Rows := ARows;
  mPlace.Bounds := TRect.Create(0, 0, cWidth, FWindow.HeaderHeight + ARows * cRowHeight);
  FWindow.ShowPlaced(mPlace, cRowHeight, 0);
end;

procedure TAtlasInlineDiffWindowTests.HeaderNeedsRoomForTheCommands;
var
  mBare: Integer;
begin
  Load(1, nil);
  mBare := FWindow.HeaderWidth;
  Assert.IsTrue(mBare > 0);
  Load(1, TArray<string>.Create('Zurücksetzen', 'Schließen'));
  Assert.IsTrue(FWindow.HeaderWidth > mBare);
  Assert.IsTrue(FWindow.HeaderHeight > 0);
end;

procedure TAtlasInlineDiffWindowTests.ScrollingStopsAtBothEnds;
begin
  Load(10, nil);
  Show(4);
  Assert.AreEqual(0, FWindow.TopRow);
  FWindow.ScrollRows(-3);
  Assert.AreEqual(0, FWindow.TopRow);
  FWindow.ScrollRows(3);
  Assert.AreEqual(3, FWindow.TopRow);
  FWindow.ScrollRows(20);
  Assert.AreEqual(6, FWindow.TopRow);
  // Mehr Platz nach dem Verschieben: Es bleibt keine Lücke unter der letzten Zeile.
  Show(8);
  Assert.AreEqual(2, FWindow.TopRow);
end;

procedure TAtlasInlineDiffWindowTests.NewContentStartsAtTheTop;
begin
  Load(10, nil);
  Show(4);
  FWindow.ScrollRows(5);
  Load(10, nil);
  Assert.AreEqual(0, FWindow.TopRow);
end;

procedure TAtlasInlineDiffWindowTests.SmallWheelStepsAddUp;
var
  mStep: Integer;
begin
  Load(20, nil);
  Show(4);
  for mStep := 1 to 4 do
  begin
    FWindow.ScrollWheel(-WHEEL_DELTA div 4, 3);
  end;
  Assert.AreEqual(3, FWindow.TopRow);
  FWindow.ScrollWheel(WHEEL_DELTA, 3);
  Assert.AreEqual(0, FWindow.TopRow);
end;

procedure TAtlasInlineDiffWindowTests.WheelByPages;
begin
  Load(20, nil);
  Show(4);
  FWindow.ScrollWheel(-WHEEL_DELTA, -1);
  Assert.AreEqual(4, FWindow.TopRow);
end;

procedure TAtlasInlineDiffWindowTests.NoPartWithoutHeader;
begin
  Load(1, TArray<string>.Create('Schließen'));
  Assert.AreEqual(-1, FWindow.PartAt(20, 5), 'noch nicht gezeichnet');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInlineDiffWindowTests);

end.
