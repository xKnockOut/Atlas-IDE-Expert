unit Atlas.IDE.Base.Settings.Hosting.NodeFrame.Tests;

// Rahmen der Optionsknoten (#3502): Die Seite entsteht erst beim ersten Zeigen, genau einmal; der Aufbau läuft als
// Aktion „Options page: …“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSettingsNodeFrameTests = class
  public
    /// <summary>Angelegt, aber nie gezeigt (die IDE legt beim Öffnen jeden Knoten an): kein Aufbau.</summary>
    [Test]
    procedure HiddenFrameDoesNotBuild;
    /// <summary>Erstes Zeigen baut; erneutes Zeigen nach Verbergen baut nicht noch einmal.</summary>
    [Test]
    procedure FirstShowBuildsOnce;
    /// <summary>Schon sichtbar, wenn OnBuild gesetzt wird: sofort bauen.</summary>
    [Test]
    procedure ShownFrameBuildsWhenHandlerSet;
    /// <summary>Der Elternteil wird erst nach dem Rahmen sichtbar (VCL zeigt Kinder vor dem Elternteil): Die Seite
    /// ist nach dem ersten Zeigen sichtbar, nicht erst nach Verbergen und erneutem Zeigen.</summary>
    [Test]
    procedure ContentShowsOnFirstShowThroughHiddenParent;
    /// <summary>Attach füllt den Rahmen mit dem Inhalt.</summary>
    [Test]
    procedure AttachFillsFrame;
    /// <summary>Measure läuft unter der Aktion der Seite und meldet Erfolg.</summary>
    [Test]
    procedure MeasureRunsAsPageActivity;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.IDE.Base.Settings.Hosting.NodeFrame;

/// <summary>Holt die gepostete Nachricht zum Bauen ab.</summary>
procedure Settle;
begin
  Application.ProcessMessages;
end;

/// <summary>Formular mit einem Rahmen; AFrame zeigt darauf.</summary>
function NewHost(out AFrame: TAtlasSettingsNodeFrame): TForm;
begin
  Result := TForm.CreateNew(nil);
  Result.SetBounds(0, 0, Result.ScaleValue(600), Result.ScaleValue(500));
  AFrame := TAtlasSettingsNodeFrame.Create(Result);
  AFrame.Parent := Result;
end;

{ TAtlasSettingsNodeFrameTests }

procedure TAtlasSettingsNodeFrameTests.HiddenFrameDoesNotBuild;
var
  mHost: TForm;
  mFrame: TAtlasSettingsNodeFrame;
  mCount: Integer;
begin
  mCount := 0;
  mHost := NewHost(mFrame);
  try
    mFrame.OnBuild :=
      procedure(AFrame: TAtlasSettingsNodeFrame)
      begin
        Inc(mCount);
      end;
    Assert.AreEqual(0, mCount);
    Assert.IsFalse(mFrame.Built);
    Assert.IsNull(mFrame.Content);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSettingsNodeFrameTests.FirstShowBuildsOnce;
var
  mHost: TForm;
  mFrame: TAtlasSettingsNodeFrame;
  mCount: Integer;
begin
  mCount := 0;
  mHost := NewHost(mFrame);
  try
    mFrame.OnBuild :=
      procedure(AFrame: TAtlasSettingsNodeFrame)
      begin
        Inc(mCount);
      end;
    mHost.Show;
    Settle;
    Assert.AreEqual(1, mCount, 'erstes Zeigen');
    Assert.IsTrue(mFrame.Built);
    mFrame.Visible := False;
    mFrame.Visible := True;
    mHost.Hide;
    mHost.Show;
    Settle;
    Assert.AreEqual(1, mCount, 'nur einmal');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSettingsNodeFrameTests.ShownFrameBuildsWhenHandlerSet;
var
  mHost: TForm;
  mFrame: TAtlasSettingsNodeFrame;
  mCount: Integer;
begin
  mCount := 0;
  mHost := NewHost(mFrame);
  try
    mHost.Show;
    mFrame.OnBuild :=
      procedure(AFrame: TAtlasSettingsNodeFrame)
      begin
        Inc(mCount);
      end;
    Assert.AreEqual(1, mCount);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSettingsNodeFrameTests.ContentShowsOnFirstShowThroughHiddenParent;
var
  mHost: TForm;
  mArea: TPanel;
  mFrame: TAtlasSettingsNodeFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mHost.SetBounds(0, 0, mHost.ScaleValue(600), mHost.ScaleValue(500));
    mHost.Show;
    // Wie der Bereich der Seiten im Optionsdialog: verborgen, Rahmen darin, dann eingeblendet.
    mArea := TPanel.Create(mHost);
    mArea.Visible := False;
    mArea.Align := alClient;
    mArea.Parent := mHost;
    mFrame := TAtlasSettingsNodeFrame.Create(mHost);
    mFrame.Parent := mArea;
    mFrame.OnBuild :=
      procedure(AFrame: TAtlasSettingsNodeFrame)
      begin
        AFrame.Attach(TPanel.Create(AFrame));
      end;
    Assert.IsFalse(mFrame.Built, 'verborgen');
    mArea.Visible := True;
    Settle;
    Assert.IsTrue(mFrame.Built, 'gebaut');
    // TControl hat in Delphi kein Showing (nur TWinControl); die Seite ist ein TPanel.
    Assert.IsTrue((mFrame.Content as TWinControl).Showing, 'Seite sichtbar');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSettingsNodeFrameTests.AttachFillsFrame;
var
  mHost: TForm;
  mFrame: TAtlasSettingsNodeFrame;
begin
  mHost := NewHost(mFrame);
  try
    mFrame.OnBuild :=
      procedure(AFrame: TAtlasSettingsNodeFrame)
      begin
        AFrame.Attach(TPanel.Create(AFrame));
      end;
    mFrame.EnsureBuilt;
    Assert.IsNotNull(mFrame.Content);
    Assert.AreSame(TControl(mFrame), TControl(mFrame.Content.Parent));
    Assert.AreEqual(Ord(alClient), Ord(mFrame.Content.Align), 'alClient');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSettingsNodeFrameTests.MeasureRunsAsPageActivity;
var
  mSeen: string;
  mDone: Boolean;
begin
  mSeen := '';
  mDone := TAtlasSettingsNodeFrame.Measure('Base',
    procedure
    begin
      mSeen := TAtlasActivity.Current;
    end);
  Assert.IsTrue(mDone);
  Assert.AreEqual(TAtlasSettingsNodeFrame.cActivityPrefix + 'Base', mSeen);
  Assert.AreEqual('', TAtlasActivity.Current, 'danach keine Aktion mehr');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsNodeFrameTests);

end.
