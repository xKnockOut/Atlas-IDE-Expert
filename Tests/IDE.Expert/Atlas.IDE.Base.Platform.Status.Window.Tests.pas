unit Atlas.IDE.Base.Platform.Status.Window.Tests;

// Fenster des Atlas-Statusfelds (#591): zeigt jede Zeile der Registry ohne
// eigene Kenntnis der Zeile, Farben nach Zustand, Knöpfe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasStatusWindowTests = class
  public
    [Test]
    procedure ShowsEveryRegisteredLine;
    [Test]
    procedure DotColorsFollowState;
    [Test]
    procedure ButtonsRunAfterClosing;
    /// <summary>Dialogschrift und IDE-Thema an den Steuerelementen über TAtlasPopupForm (ThemedControls); ein
    /// Themenwechsel holt die neuen Farben.</summary>
    [Test]
    procedure FollowsIdeTheme;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Style.Signal,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Registry,
  Vcl.Graphics,
  Atlas.Vcl.Theme.Service,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Platform.Status.Window,
  Atlas.Plugin.Status.Signal;

function Line(const AId: string; AOrder: Integer; AState: TAtlasStatusState; const AText: string): IAtlasStatusItem;
var
  mItem: TAtlasStatusLine;
begin
  mItem := TAtlasStatusLine.Create(nil, AId, AOrder);
  Result := mItem;
  mItem.Update(AText, AState);
end;

{ TAtlasStatusWindowTests }

procedure TAtlasStatusWindowTests.ShowsEveryRegisteredLine;
var
  mRegistry: IAtlasStatusRegistry;
  mWindow: TAtlasStatusWindow;
  mHeight2: Integer;
begin
  mRegistry := TAtlasStatusRegistry.Create;
  mRegistry.Add(Line('atlas.server', 0, TAtlasStatusState.Green, 'Server: läuft'));
  mRegistry.Add(Line('atlas.index', 10, TAtlasStatusState.Yellow, 'Index: wird aufgebaut'));
  mWindow := TAtlasStatusWindow.CreateStatus(nil, TAtlasColors.Light);
  try
    mWindow.SetItems(mRegistry.Items);
    Assert.AreEqual(2, Integer(Length(mWindow.Items)));
    mHeight2 := mWindow.ClientHeight;
    // Eine Testzeile eines anderen Issues erscheint ohne Änderung am Fenster.
    mRegistry.Add(Line('test.zeile', 5, TAtlasStatusState.Red, 'Testzeile mit einem recht langen Text, der das ' +
      'Fenster breiter machen muss als die Vorgabe'));
    mWindow.SetItems(mRegistry.Items);
    Assert.AreEqual(3, Integer(Length(mWindow.Items)));
    Assert.AreEqual('test.zeile', mWindow.Items[1].Id);
    Assert.IsTrue(mWindow.ClientHeight > mHeight2, 'eine Zeile höher');
    Assert.IsTrue(mWindow.ClientWidth > 280, 'breiter für den langen Text');
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasStatusWindowTests.DotColorsFollowState;
var
  mColors: TAtlasColors;
begin
  // Signalfarben (#1255) statt der Textfarben Add/Warn/Error/Muted.
  mColors := TAtlasColors.Dark;
  Assert.AreEqual(Int64(mColors.Signals.Get(TAtlasSignalKind.Ok).Fill),
    Int64(TAtlasStatusSignal.ForState(mColors.Signals, TAtlasStatusState.Green).Fill));
  Assert.AreEqual(Int64(mColors.Signals.Get(TAtlasSignalKind.Warn).Fill),
    Int64(TAtlasStatusSignal.ForState(mColors.Signals, TAtlasStatusState.Yellow).Fill));
  Assert.AreEqual(Int64(mColors.Signals.Get(TAtlasSignalKind.Error).Fill),
    Int64(TAtlasStatusSignal.ForState(mColors.Signals, TAtlasStatusState.Red).Fill));
  Assert.AreEqual(Int64(mColors.Signals.Get(TAtlasSignalKind.Idle).Fill),
    Int64(TAtlasStatusSignal.ForState(mColors.Signals, TAtlasStatusState.Neutral).Fill));
  Assert.AreNotEqual<TAtlasColor>(mColors.Add,
    TAtlasStatusSignal.ForState(mColors.Signals, TAtlasStatusState.Green).Fill);
end;

procedure TAtlasStatusWindowTests.ButtonsRunAfterClosing;
var
  mWindow: TAtlasStatusWindow;
  mRestarted, mLogged: Integer;
begin
  mRestarted := 0;
  mLogged := 0;
  mWindow := TAtlasStatusWindow.CreateStatus(nil, TAtlasColors.Light);
  try
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.StatusRestartServer), mWindow.RestartButton.Caption);
    mWindow.OnRestart :=
      procedure
      begin
        Inc(mRestarted);
      end;
    mWindow.OnOpenLog :=
      procedure
      begin
        Inc(mLogged);
      end;
    mWindow.RestartButton.Click;
    mWindow.LogButton.Click;
    // Aktionen laufen erst nach dem Schließen; nur die erste zählt.
    Application.ProcessMessages;
    CheckSynchronize;
    Assert.AreEqual(1, mRestarted);
    Assert.AreEqual(0, mLogged);
  finally
    Application.ProcessMessages;
  end;
end;

procedure TAtlasStatusWindowTests.FollowsIdeTheme;
var
  mWindow: TAtlasStatusWindow;
  mDark: TAtlasColors;
begin
  mDark := TAtlasColors.Dark;
  mWindow := TAtlasStatusWindow.CreateStatus(nil, TAtlasColors.Light);
  try
    Assert.AreEqual(TAtlasUiTheme.cFontName, string(mWindow.Font.Name));
    Assert.IsTrue(TAtlasUiTheme.Subscribed(mWindow), 'meldet sich beim Themendienst an');
    Assert.IsTrue(mWindow.ThemedControls, 'IDE-Thema an Knöpfen und Listen');
    TAtlasUiTheme.Install(
      function: TAtlasColors
      begin
        Result := TAtlasColors.Dark;
      end, nil, nil);
    try
      TAtlasUiTheme.Changed;
    finally
      TAtlasUiTheme.Uninstall;
    end;
    Assert.AreEqual(Integer(TColor(mDark.Surface)), Integer(mWindow.Color), 'Fläche im neuen Thema');
  finally
    mWindow.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStatusWindowTests);

end.
