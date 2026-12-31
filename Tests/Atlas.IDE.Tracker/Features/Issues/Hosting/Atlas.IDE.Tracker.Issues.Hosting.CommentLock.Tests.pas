/// <summary>Tests der Sperre des Kommentarfelds ohne Recht „Kommentieren“ (#2437), mit Fenster, aber ohne IDE.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Hosting.CommentLock.Tests;

interface

uses
  Vcl.Forms,
  Vcl.StdCtrls,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.CommentEditor,
  Atlas.IDE.Tracker.Issues.Hosting.CommentLock;

type
  /// <summary>Sperren, Freigeben und was dabei stehen bleibt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCommentLockTests = class
  strict private const
    /// <summary>Grund der Sperre.</summary>
    cReason = 'Kein Recht ‚Kommentieren‘ in ATL';
  strict private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: TAtlasLanguage;
    /// <summary>Fenster mit Beschriftung und Kommentarfeld.</summary>
    FForm: TForm;
    /// <summary>Beschriftung des Kommentarfelds.</summary>
    FLabel: TLabel;
    /// <summary>Kommentarfeld.</summary>
    FEditor: TAtlasCommentEditor;
    /// <summary>Die Sperre; gehört dem Fenster.</summary>
    FLock: TAtlasCommentLock;
  public
    /// <summary>Fenster mit Text im Kommentarfeld, Deutsch.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Fenster frei, Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gesperrt: nur lesen, Schloss und Grund an Beschriftung und Feld; der Text bleibt.</summary>
    [Test]
    procedure LockShowsReasonAndKeepsText;
    /// <summary>Freigeben stellt alles wieder her.</summary>
    [Test]
    procedure UnlockRestoresField;
    /// <summary>Ohne Grund gilt nur AOpen (gesendet wird oder schon geschrieben), ohne Schloss.</summary>
    [Test]
    procedure ClosedWithoutReasonIsReadOnlyOnly;
    /// <summary>Wechselt der Grund, steht der neue da, mit einem Schloss.</summary>
    [Test]
    procedure NewReasonReplacesOld;
    /// <summary>Das einfache Feld (issues.commentEditor aus) hat sonst keinen Hinweis; der Grund erscheint
    /// trotzdem.</summary>
    [Test]
    procedure PlainFieldShowsReasonToo;
    /// <summary>Vorschau und zurück, Hilfen an und aus: Der Hinweis nennt weiter den Grund.</summary>
    [Test]
    procedure ReasonSurvivesPreviewAndBinding;
    /// <summary>Die Sperre trifft beim Tippen ein: Die Vorschläge zum angefangenen Wort gehen zu.</summary>
    [Test]
    procedure LockClosesSuggestions;
    /// <summary>Strg+B, Strg+I und Strg+Umschalt+K ändern den gesperrten Text nicht, den freien wieder.</summary>
    [Test]
    procedure LockIgnoresStyleKeys;
  end;

implementation

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Tests.CommentDraftFake,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.CommentRules,
  Atlas.IDE.Tracker.Issues.Internals.CommentRules;

{ TAtlasCommentLockTests }

procedure TAtlasCommentLockTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FForm := TForm.CreateNew(nil);
  FLabel := TLabel.Create(FForm);
  FLabel.Parent := FForm;
  FLabel.Caption := 'Kommentar:';
  FEditor := TAtlasCommentEditor.Create(FForm);
  FEditor.Parent := FForm;
  FEditor.Memo.Text := 'Getippt';
  FLock := TAtlasCommentLock.CreateLock(FForm, FEditor, FLabel);
end;

procedure TAtlasCommentLockTests.TearDown;
begin
  FForm.Free;
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasCommentLockTests.LockShowsReasonAndKeepsText;
begin
  FLock.Apply(True, cReason);
  Assert.IsTrue(FEditor.Memo.ReadOnly);
  Assert.AreEqual('Getippt', FEditor.Memo.Text);
  Assert.AreEqual(cReason, FEditor.Memo.Hint);
  Assert.IsTrue(FEditor.Memo.ShowHint);
  Assert.AreEqual('🔒 Kommentar:', FLabel.Caption);
  Assert.AreEqual(cReason, FLabel.Hint);
  Assert.IsTrue(FLabel.ShowHint);
  Assert.IsFalse(FEditor.Parts.SnippetButton.Enabled, 'nichts einzufügen');
  Assert.IsFalse(seFont in FEditor.Memo.StyleElements, 'grau statt Farbe des Stils');
  Assert.AreEqual(Integer(TAtlasUiTheme.SystemColor(FEditor.Memo, clGrayText)), Integer(FEditor.Memo.Font.Color));
end;

procedure TAtlasCommentLockTests.UnlockRestoresField;
var
  mHint: string;
begin
  mHint := FEditor.Memo.Hint;
  FLock.Apply(True, cReason);
  FLock.Apply(True, '');
  Assert.IsFalse(FEditor.Memo.ReadOnly);
  Assert.AreEqual('Getippt', FEditor.Memo.Text);
  Assert.AreEqual(mHint, FEditor.Memo.Hint);
  Assert.IsTrue(FEditor.Memo.ShowHint);
  Assert.AreEqual('Kommentar:', FLabel.Caption);
  Assert.AreEqual('', FLabel.Hint);
  Assert.IsTrue(FEditor.Parts.SnippetButton.Enabled);
  Assert.IsTrue(seFont in FEditor.Memo.StyleElements, 'wieder Farbe des Stils');
end;

procedure TAtlasCommentLockTests.ClosedWithoutReasonIsReadOnlyOnly;
begin
  FLock.Apply(False, '');
  Assert.IsTrue(FEditor.Memo.ReadOnly);
  Assert.AreEqual('Kommentar:', FLabel.Caption);
  Assert.IsTrue(FEditor.Parts.SnippetButton.Enabled);
  FLock.Apply(True, '');
  Assert.IsFalse(FEditor.Memo.ReadOnly);
end;

procedure TAtlasCommentLockTests.NewReasonReplacesOld;
begin
  FLock.Apply(True, cReason);
  FLock.Apply(True, 'Kein Recht');
  Assert.AreEqual('🔒 Kommentar:', FLabel.Caption);
  Assert.AreEqual('Kein Recht', FLabel.Hint);
  Assert.AreEqual('Kein Recht', FEditor.Memo.Hint);
end;

procedure TAtlasCommentLockTests.PlainFieldShowsReasonToo;
begin
  FLock.Apply(True, cReason);
  // Der Gastgeber bindet das Feld erst nach dem Öffnen und sperrt danach neu.
  FEditor.Enhanced := False;
  FLock.Apply(True, cReason);
  Assert.IsTrue(FEditor.Memo.ShowHint);
  Assert.AreEqual(cReason, FEditor.Memo.Hint);
  FLock.Apply(True, '');
  Assert.IsFalse(FEditor.Memo.ShowHint, 'wie vorher ohne Hinweis');
end;

procedure TAtlasCommentLockTests.ReasonSurvivesPreviewAndBinding;
begin
  FEditor.Rules := TAtlasCommentRules.Create;
  FLock.Apply(True, cReason);
  FEditor.Enhanced := True;
  Assert.AreEqual(cReason, FEditor.Memo.Hint, 'Hilfen an');
  FEditor.Previewing := True;
  Assert.AreEqual(cReason, FEditor.Memo.Hint, 'Vorschau');
  FEditor.Previewing := False;
  Assert.AreEqual(cReason, FEditor.Memo.Hint, 'zurück');
  Assert.IsFalse(FEditor.Parts.SnippetButton.Enabled);
  Assert.IsTrue(FEditor.Memo.ReadOnly);
end;

procedure TAtlasCommentLockTests.LockClosesSuggestions;
var
  mAssist: IAtlasCommentAssist;
begin
  mAssist := TAtlasCommentDraftFake.Create;
  FEditor.Rules := TAtlasCommentRules.Create;
  FEditor.Bind(mAssist);
  FEditor.Memo.Text := 'Danke @an';
  FEditor.Memo.SelStart := Length('Danke @an');
  FEditor.Suggest.Check;
  Assert.AreEqual<TAtlasCommentTriggerKind>(TAtlasCommentTriggerKind.Mention, FEditor.Suggest.Trigger.Kind);
  FLock.Apply(True, cReason);
  Assert.AreEqual<TAtlasCommentTriggerKind>(TAtlasCommentTriggerKind.None, FEditor.Suggest.Trigger.Kind);
end;

procedure TAtlasCommentLockTests.LockIgnoresStyleKeys;

  /// <summary>Drückt AKey mit AShift im Kommentarfeld.</summary>
  procedure Press(AKey: Word; AShift: TShiftState);
  begin
    FEditor.Memo.OnKeyDown(FEditor.Memo, AKey, AShift);
  end;

begin
  FEditor.Rules := TAtlasCommentRules.Create;
  FEditor.Memo.SelectAll;
  FLock.Apply(True, cReason);
  Press(Ord('B'), [ssCtrl]);
  Press(Ord('I'), [ssCtrl]);
  Press(Ord('K'), [ssCtrl, ssShift]);
  Assert.AreEqual('Getippt', FEditor.Memo.Text);
  FLock.Apply(True, '');
  Press(Ord('B'), [ssCtrl]);
  Assert.AreEqual('**Getippt**', FEditor.Memo.Text, 'wieder frei');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommentLockTests);

end.
