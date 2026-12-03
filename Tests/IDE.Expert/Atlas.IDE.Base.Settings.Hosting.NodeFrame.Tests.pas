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

/// <summary>Formular mit einem Rahmen; AFrame zeigt darauf.</summary>
function NewHost(out AFrame: TAtlasSettingsNodeFrame): TForm;
begin
  Result := TForm.CreateNew(nil);
  Result.SetBounds(0, 0, 600, 500);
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
    Assert.AreEqual(1, mCount, 'erstes Zeigen');
    Assert.IsTrue(mFrame.Built);
    mFrame.Visible := False;
    mFrame.Visible := True;
    mHost.Hide;
    mHost.Show;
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
    Assert.IsTrue(mFrame.Content.Align = alClient, 'alClient');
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
