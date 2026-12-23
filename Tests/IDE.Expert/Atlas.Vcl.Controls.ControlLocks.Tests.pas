/// <summary>Tests zu TAtlasControlLocks (#2437): Sperren mit Grund, Freigeben, Tooltip über gesperrten Knöpfen.
/// </summary>
unit Atlas.Vcl.Controls.ControlLocks.Tests;

interface

uses
  System.Types,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Controls.ControlLocks,
  DUnitX.TestFramework;

type
  /// <summary>Sperren von Steuerelementen auf einem Panel ohne Fenster.</summary>
  [TestFixture]
  TAtlasControlLocksTests = class
  private
    /// <summary>Elternfenster der Steuerelemente.</summary>
    FPanel: TPanel;
    /// <summary>Knopf unter Test.</summary>
    FButton: TButton;
    /// <summary>Prüfling.</summary>
    FLocks: TAtlasControlLocks;
    /// <summary>Fragt FPanel bei AX, AY nach einem Hinweis; True, wenn einer gezeigt würde.</summary>
    function AskHint(AX, AY: Integer; out AText: string; out ARect: TRect): Boolean;
  public
    /// <summary>Panel mit Knopf und Sperren anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Panel freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gesperrt: grau, Schloss, Tooltip.</summary>
    [Test]
    procedure LockDisablesWithReason;
    /// <summary>Freigeben holt Beschriftung und Hint zurück; ohne Grund gilt AEnabled.</summary>
    [Test]
    procedure UnlockRestores;
    /// <summary>Anderer Grund: nur ein Schloss, neuer Tooltip.</summary>
    [Test]
    procedure ReasonChanges;
    /// <summary>Während der Sperre neu beschriftet: Die neue Beschriftung bleibt.</summary>
    [Test]
    procedure OwnCaptionStays;
    /// <summary>Neue Beschriftung, gleicher Grund: Apply setzt das Schloss wieder davor.</summary>
    [Test]
    procedure OwnCaptionIsLockedAgain;
    /// <summary>Felder behalten ihren Inhalt.</summary>
    [Test]
    procedure FieldKeepsText;
    /// <summary>Das Elternfenster zeigt über dem gesperrten Knopf den Grund, daneben nichts.</summary>
    [Test]
    procedure ParentShowsReason;
    /// <summary>Freigegebene Steuerelemente und Elternfenster hinterlassen nichts.</summary>
    [Test]
    procedure FreedControlsAreForgotten;
    /// <summary>Sperren zuerst freigegeben: Das Elternfenster antwortet wie vorher.</summary>
    [Test]
    procedure FreedLocksUnhook;
    /// <summary>Beschriftung von Menüeinträgen.</summary>
    [Test]
    procedure MenuCaptions;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.SysUtils;

const
  /// <summary>Grund in den Tests.</summary>
  cReason = 'Kein Recht in ATL';

{ TAtlasControlLocksTests }

procedure TAtlasControlLocksTests.Setup;
begin
  FPanel := TPanel.Create(nil);
  FPanel.SetBounds(0, 0, 400, 100);
  FButton := TButton.Create(FPanel);
  FButton.Parent := FPanel;
  FButton.SetBounds(10, 20, 80, 25);
  FButton.Caption := 'Beginnen';
  FButton.Hint := 'Branch anlegen';
  FLocks := TAtlasControlLocks.Create(FPanel);
end;

procedure TAtlasControlLocksTests.TearDown;
begin
  FreeAndNil(FPanel);
end;

function TAtlasControlLocksTests.AskHint(AX, AY: Integer; out AText: string; out ARect: TRect): Boolean;
var
  mInfo: THintInfo;
begin
  mInfo := Default(THintInfo);
  mInfo.HintControl := FPanel;
  mInfo.CursorPos := Point(AX, AY);
  mInfo.CursorRect := FPanel.BoundsRect;
  mInfo.HintStr := FPanel.Hint;
  Result := FPanel.Perform(CM_HINTSHOW, 0, LPARAM(@mInfo)) = 0;
  AText := mInfo.HintStr;
  ARect := mInfo.CursorRect;
end;

procedure TAtlasControlLocksTests.LockDisablesWithReason;
begin
  FLocks.Apply(FButton, True, cReason);
  Assert.IsFalse(FButton.Enabled, 'trotz AEnabled gesperrt');
  Assert.AreEqual('🔒 Beginnen', FButton.Caption);
  Assert.AreEqual(cReason, FButton.Hint);
  Assert.AreEqual(cReason, FLocks.ReasonOf(FButton));
  FLocks.Apply(FButton, True, cReason);
  Assert.AreEqual('🔒 Beginnen', FButton.Caption, 'noch einmal: kein zweites Schloss');
end;

procedure TAtlasControlLocksTests.UnlockRestores;
begin
  FLocks.Apply(FButton, True, '');
  Assert.IsTrue(FButton.Enabled, 'nie gesperrt');
  FLocks.Apply(FButton, True, cReason);
  FLocks.Apply(FButton, False, '');
  Assert.IsFalse(FButton.Enabled, 'ohne Grund gilt AEnabled');
  Assert.AreEqual('Beginnen', FButton.Caption);
  Assert.AreEqual('Branch anlegen', FButton.Hint);
  Assert.AreEqual('', FLocks.ReasonOf(FButton));
  FLocks.Apply(FButton, True, '');
  Assert.IsTrue(FButton.Enabled);
end;

procedure TAtlasControlLocksTests.ReasonChanges;
begin
  FLocks.Apply(FButton, True, cReason);
  FLocks.Apply(FButton, True, 'Kein Recht in OPS');
  Assert.AreEqual('🔒 Beginnen', FButton.Caption);
  Assert.AreEqual('Kein Recht in OPS', FButton.Hint);
  Assert.AreEqual('Kein Recht in OPS', FLocks.ReasonOf(FButton));
  FLocks.Apply(FButton, True, '');
  Assert.AreEqual('Beginnen', FButton.Caption);
  Assert.AreEqual('Branch anlegen', FButton.Hint);
end;

procedure TAtlasControlLocksTests.OwnCaptionStays;
begin
  FLocks.Apply(FButton, True, cReason);
  FButton.Caption := 'Weiter';
  FLocks.Apply(FButton, True, '');
  Assert.AreEqual('Weiter', FButton.Caption);
end;

procedure TAtlasControlLocksTests.OwnCaptionIsLockedAgain;
begin
  FLocks.Apply(FButton, True, cReason);
  FButton.Caption := 'Weiter';
  FLocks.Apply(FButton, True, cReason);
  Assert.AreEqual('🔒 Weiter', FButton.Caption);
  FLocks.Apply(FButton, True, cReason);
  Assert.AreEqual('🔒 Weiter', FButton.Caption, 'ein Schloss');
  FLocks.Apply(FButton, True, '');
  Assert.AreEqual('Weiter', FButton.Caption);
  Assert.AreEqual('Branch anlegen', FButton.Hint);
end;

procedure TAtlasControlLocksTests.FieldKeepsText;
var
  mMemo: TMemo;
begin
  mMemo := TMemo.Create(FPanel);
  mMemo.Parent := FPanel;
  FLocks.Apply(mMemo, True, cReason);
  Assert.IsFalse(mMemo.Enabled);
  Assert.AreEqual(cReason, mMemo.Hint);
  Assert.AreEqual(cReason, FLocks.ReasonOf(mMemo));
end;

procedure TAtlasControlLocksTests.ParentShowsReason;
var
  mText: string;
  mRect: TRect;
begin
  Assert.IsTrue(AskHint(20, 30, mText, mRect), 'ohne Sperre entscheidet die VCL');
  FLocks.Apply(FButton, True, cReason);
  Assert.IsTrue(FPanel.ShowHint, 'sonst fragt die VCL das Panel nicht');
  Assert.IsTrue(AskHint(20, 30, mText, mRect), 'über dem Knopf');
  Assert.AreEqual(cReason, mText);
  Assert.AreEqual(FButton.Left, mRect.Left, 'gilt nur für die Fläche des Knopfs');
  Assert.AreEqual(FButton.Left + FButton.Width, mRect.Right);
  Assert.IsFalse(AskHint(200, 30, mText, mRect), 'daneben kein leerer Hinweis');
  FPanel.Hint := 'Leiste';
  Assert.IsTrue(AskHint(200, 30, mText, mRect), 'eigener Hinweis des Panels bleibt');
  Assert.AreEqual('Leiste', mText);
  FButton.Visible := False;
  Assert.IsTrue(AskHint(20, 30, mText, mRect), 'versteckter Knopf');
  Assert.AreEqual('Leiste', mText);
  FButton.Visible := True;
  FLocks.Apply(FButton, True, '');
  Assert.IsTrue(AskHint(20, 30, mText, mRect), 'wieder frei');
  Assert.AreEqual('Leiste', mText);
end;

procedure TAtlasControlLocksTests.FreedControlsAreForgotten;
var
  mText: string;
  mRect: TRect;
  mInner: TPanel;
  mOther: TButton;
begin
  // Ohne gemeinsamen Besitzer: Nur FreeNotification meldet die Freigabe.
  mInner := TPanel.Create(nil);
  mInner.Parent := FPanel;
  mOther := TButton.Create(nil);
  mOther.Parent := FPanel;
  mOther.SetBounds(200, 20, 80, 25);
  FLocks.Apply(mOther, True, cReason);
  FreeAndNil(mOther);
  Assert.IsFalse(AskHint(210, 30, mText, mRect), 'Knopf freigegeben');
  mOther := TButton.Create(nil);
  mOther.Parent := mInner;
  FLocks.Apply(mOther, True, cReason);
  mInner.Free;
  Assert.AreEqual('', FLocks.ReasonOf(mOther), 'mit dem Elternfenster freigegeben');
end;

procedure TAtlasControlLocksTests.FreedLocksUnhook;
var
  mText: string;
  mRect: TRect;
begin
  FLocks.Apply(FButton, True, cReason);
  FreeAndNil(FLocks);
  Assert.IsTrue(AskHint(200, 30, mText, mRect), 'Panel antwortet wieder selbst');
  Assert.AreEqual('', mText);
end;

procedure TAtlasControlLocksTests.MenuCaptions;
begin
  Assert.AreEqual('&Beginnen', TAtlasControlLocks.MenuCaption('&Beginnen', ''));
  Assert.AreEqual('🔒 &Beginnen – A && B', TAtlasControlLocks.MenuCaption('&Beginnen', 'A & B'));
end;

end.
